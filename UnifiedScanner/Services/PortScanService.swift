import Foundation
import Network

protocol PortProbing: Sendable {
    func probe(host: String, port: UInt16, timeout: TimeInterval) async -> PortProbeResult
}

enum PortProbeResult: Sendable {
    case open
    case closed
    case timeout
}

final class NWPortProber: PortProbing {
    func probe(host: String, port: UInt16, timeout: TimeInterval) async -> PortProbeResult {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else { return .closed }
        return await withCheckedContinuation { continuation in
            let queue = DispatchQueue(label: "PortProber.\(host).\(port)")
            let connection = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: .tcp)
            let state = AtomicFlag()

            let finish: @Sendable (PortProbeResult) -> Void = { result in
                guard state.trySet() else { return }
                connection.cancel()
                continuation.resume(returning: result)
            }

            connection.stateUpdateHandler = { connState in
                switch connState {
                case .ready:
                    finish(.open)
                case .failed, .cancelled:
                    finish(.closed)
                default:
                    break
                }
            }

            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + timeout) {
                finish(.timeout)
            }
        }
    }
}

private final class AtomicFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var isSet = false

    func trySet() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if isSet { return false }
        isSet = true
        return true
    }
}

actor PortScanService {
    private struct HostScanKey: Hashable {
        let id: String
        let host: String
    }

    private let mutationBus: DeviceMutationBus
    private var ports: [UInt16]
    private var timeout: TimeInterval
    private let rescanInterval: TimeInterval
    private let prober: PortProbing

    private var inFlight: Set<HostScanKey> = []
    private var scanTasks: [HostScanKey: Task<Void, Never>] = [:]
    private var lastScan: [HostScanKey: Date] = [:]
    private var listenTask: Task<Void, Never>?

    init(
        mutationBus: DeviceMutationBus,
        ports: [UInt16] = [22, 80, 443],
        timeout: TimeInterval = 1.5,
        rescanInterval: TimeInterval = 300,
        prober: PortProbing? = nil
    ) {
        self.mutationBus = mutationBus
        self.ports = Array(Set(ports)).sorted()
        self.timeout = max(0.01, timeout)
        self.rescanInterval = rescanInterval
        self.prober = prober ?? NWPortProber()
    }

    func updateConfiguration(ports: [UInt16], timeout: TimeInterval) {
        self.ports = Array(Set(ports)).sorted()
        self.timeout = max(0.1, timeout)
    }

    func start() {
        guard listenTask == nil else { return }
        listenTask = Task { await listenForDevices() }
    }

    func stop() {
        listenTask?.cancel()
        listenTask = nil
        for task in scanTasks.values {
            task.cancel()
        }
        scanTasks.removeAll()
        inFlight.removeAll()
    }

    func rescan(devices: [Device]) async {
        for device in devices {
            for host in hostsToScan(from: device) {
                await enqueueScan(for: host, device: device, force: true)
            }
        }
    }

    private func listenForDevices() async {
        let stream = await MainActor.run { mutationBus.mutationStream(includeBuffered: false) }
        for await mutation in stream {
            if Task.isCancelled { break }
            guard case let .change(change) = mutation, shouldScan(change: change) else { continue }
            for host in hostsToScan(from: change.after) {
                await enqueueScan(for: host, device: change.after)
            }
        }
    }

    private func shouldScan(change: DeviceChange) -> Bool {
        if change.source == .portScan || ports.isEmpty { return false }
        if change.before == nil { return true }
        return change.changed.contains(.primaryIP) || change.changed.contains(.ips)
    }

    private func hostsToScan(from device: Device) -> [String] {
        var candidates: [String] = []
        if let primary = device.primaryIP, isScannable(host: primary) {
            candidates.append(primary)
        }
        for ip in device.ips where isScannable(host: ip) && !candidates.contains(ip) {
            candidates.append(ip)
        }
        return candidates
    }

    private func isScannable(host: String) -> Bool {
        guard !host.isEmpty else { return false }
        if host.contains(":") || host.hasPrefix("127.") || host.hasPrefix("169.254.") {
            return false
        }
        return true
    }

    private func enqueueScan(for host: String, device: Device, force: Bool = false) async {
        let key = HostScanKey(id: device.id, host: host)
        if inFlight.contains(key) { return }
        let now = Date()
        if !force, let last = lastScan[key], now.timeIntervalSince(last) < rescanInterval { return }
        inFlight.insert(key)
        lastScan[key] = now
        let portsSnapshot = ports
        let timeoutSnapshot = timeout
        let task = Task<Void, Never> { [weak self] in
            await self?.performScan(for: key, device: device, ports: portsSnapshot, timeout: timeoutSnapshot)
        }
        scanTasks[key] = task
    }

    private func performScan(for key: HostScanKey, device: Device, ports: [UInt16], timeout: TimeInterval) async {
        var openPorts: [UInt16] = []
        for port in ports {
            if Task.isCancelled { break }
            let result = await prober.probe(host: key.host, port: port, timeout: timeout)
            if case .open = result {
                openPorts.append(port)
            }
        }
        if !Task.isCancelled, !openPorts.isEmpty {
            await emitMutation(for: device, host: key.host, openPorts: openPorts)
        }
        cleanup(key: key)
    }

    private func cleanup(key: HostScanKey) {
        inFlight.remove(key)
        scanTasks.removeValue(forKey: key)
    }

    private func emitMutation(for device: Device, host: String, openPorts: [UInt16]) async {
        let now = Date()
        let portModels: [Port] = openPorts.map { number in
            let mapping = ServiceDeriver.wellKnownPorts[Int(number)]
            return Port(
                number: Int(number),
                transport: "tcp",
                serviceName: mapping?.1 ?? "Port \(number)",
                description: mapping?.1 ?? "Open TCP port \(number)",
                status: .open,
                lastSeenOpen: now
            )
        }
        let services: [NetworkService] = openPorts.compactMap { port in
            guard let mapping = ServiceDeriver.wellKnownPorts[Int(port)] else { return nil }
            return NetworkService(
                name: mapping.1,
                type: mapping.0,
                rawType: nil,
                port: Int(port),
                isStandardPort: true
            )
        }
        var ips = device.ips
        ips.insert(host)
        let update = Device(
            id: device.id,
            primaryIP: device.primaryIP ?? host,
            ips: ips.isEmpty ? [host] : ips,
            hostname: device.hostname,
            macAddress: device.macAddress,
            vendor: device.vendor,
            modelHint: device.modelHint,
            classification: device.classification,
            discoverySources: device.discoverySources.union([.portScan]),
            rttMillis: nil,
            services: services,
            openPorts: portModels,
            fingerprints: nil,
            firstSeen: device.firstSeen,
            lastSeen: now,
            isOnlineOverride: device.isOnline ? device.isOnlineOverride : true
        )
        let changed: Set<DeviceField> = [.openPorts, .services, .discoverySources, .lastSeen, .isOnlineOverride]
        let change = DeviceChange(before: nil, after: update, changed: changed, source: .portScan)
        await MainActor.run {
            mutationBus.emit(.change(change))
        }
    }
}
