import Foundation

private struct FingerprintKey: Hashable, Sendable {
    let deviceID: String
    let host: String
    let scheme: String
    let port: Int
}

@MainActor
final class HTTPFingerprintService {
    private let mutationBus: DeviceMutationBus
    private var listenerTask: Task<Void, Never>?
    private var pending: Set<FingerprintKey> = []
    private var lastRun: [FingerprintKey: Date] = [:]
    private let cooldown: TimeInterval
    private let requestTimeout: TimeInterval

    init(mutationBus: DeviceMutationBus, cooldown: TimeInterval = 1800, requestTimeout: TimeInterval = 4.0) {
        self.mutationBus = mutationBus
        self.cooldown = cooldown
        self.requestTimeout = requestTimeout
    }

    func start() {
        guard listenerTask == nil else { return }
        listenerTask = Task { [weak self] in
            guard let self else { return }
            for await mutation in mutationBus.mutationStream(includeBuffered: false) {
                if Task.isCancelled { break }
                await handle(mutation: mutation)
            }
        }
    }

    func stop() {
        listenerTask?.cancel()
        listenerTask = nil
        pending.removeAll()
    }

    func rescan(devices: [Device], force: Bool = false) {
        for device in devices {
            guard let host = host(for: device) else { continue }
            process(device: device, host: host, force: force)
        }
    }

    private func handle(mutation: DeviceMutation) async {
        guard case let .change(change) = mutation, let host = host(for: change.after) else { return }
        process(device: change.after, host: host, force: false)
    }

    private func process(device: Device, host: String, force: Bool) {
        for target in fingerprintTargets(for: device, host: host) {
            let key = FingerprintKey(
                deviceID: target.device.id,
                host: target.host,
                scheme: target.scheme,
                port: target.port
            )
            if pending.contains(key) { continue }
            if !force, let last = lastRun[key], Date().timeIntervalSince(last) < cooldown { continue }
            pending.insert(key)
            let timeout = requestTimeout
            Task.detached(priority: .background) { [weak self] in
                let entries = await HTTPFingerprinter(timeout: timeout).fingerprint(target: target)
                await self?.handleFingerprintResult(entries: entries, for: target, key: key)
            }
        }
    }

    private func handleFingerprintResult(
        entries: [String: String],
        for target: FingerprintTarget,
        key: FingerprintKey
    ) {
        pending.remove(key)
        lastRun[key] = Date()
        guard !entries.isEmpty else { return }

        let existing = target.device.fingerprints ?? [:]
        let delta = entries.filter { existing[$0.key] != $0.value }
        guard !delta.isEmpty else { return }

        var sources = target.device.discoverySources
        sources.insert(.httpProbe)
        let update = Device(
            id: target.device.id,
            primaryIP: target.device.primaryIP,
            ips: target.device.ips,
            hostname: target.device.hostname,
            macAddress: target.device.macAddress,
            vendor: target.device.vendor,
            modelHint: target.device.modelHint,
            classification: target.device.classification,
            discoverySources: sources,
            fingerprints: delta,
            firstSeen: target.device.firstSeen,
            lastSeen: Date(),
            isOnlineOverride: target.device.isOnline ? target.device.isOnlineOverride : true
        )
        mutationBus.emit(.change(DeviceChange(
            before: nil,
            after: update,
            changed: [.fingerprints, .discoverySources, .lastSeen],
            source: .httpFingerprint
        )))
    }

    private func fingerprintTargets(for device: Device, host: String) -> [FingerprintTarget] {
        var results: [FingerprintTarget] = []
        for port in device.openPorts where port.status == .open {
            guard let scheme = scheme(for: port, services: device.services) else { continue }
            results.append(FingerprintTarget(device: device, host: host, scheme: scheme, port: port.number))
        }
        for service in device.services where service.type == .http || service.type == .https {
            guard let port = service.port else { continue }
            let scheme = service.type == .https ? "https" : "http"
            if !results.contains(where: { $0.port == port && $0.scheme == scheme }) {
                results.append(FingerprintTarget(device: device, host: host, scheme: scheme, port: port))
            }
        }
        return results
    }

    private func scheme(for port: Port, services: [NetworkService]) -> String? {
        let number = port.number
        let lowerName = port.serviceName.lowercased()
        if number == 443 || number == 8443 || lowerName.contains("https") { return "https" }
        if [80, 8080, 8008, 8000].contains(number) || lowerName.contains("http") { return "http" }
        return services.first { $0.port == number && ($0.type == .http || $0.type == .https) }
            .map { $0.type == .https ? "https" : "http" }
    }

    private func host(for device: Device) -> String? {
        if let hostname = device.hostname, !hostname.isEmpty { return hostname }
        return device.bestDisplayIP ?? device.primaryIP
    }
}
