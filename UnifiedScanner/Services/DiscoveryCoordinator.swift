import Foundation

actor DiscoveryCoordinator {
    private var autoBonjourStarted = false
    private let store: SnapshotService
    private let pingOrchestrator: PingOrchestrator
    private let mutationBus: DeviceMutationBus
    private let providers: [DiscoveryProvider]
    private let hostEnumerator: HostEnumerator
    private let arpService: ARPService
    private var bonjourTasks: [Task<Void, Never>] = []
    private var scanTask: Task<Void, Never>?
    private var providersRunning = false
    private var scanRunning = false

    init(
        store: SnapshotService,
        pingOrchestrator: PingOrchestrator,
        mutationBus: DeviceMutationBus,
        providers: [DiscoveryProvider],
        hostEnumerator: HostEnumerator = LocalSubnetEnumerator(),
        arpService: ARPService = ARPService()
    ) {
        self.store = store
        self.pingOrchestrator = pingOrchestrator
        self.mutationBus = mutationBus
        self.providers = providers
        self.hostEnumerator = hostEnumerator
        self.arpService = arpService
    }

    func startBonjour() async {
        guard !providersRunning else { return }
        providersRunning = true
        bonjourTasks.removeAll()

        for provider in providers {
            Task { await pingOrchestrator.currentProgress()?.setPhase(.mdnsWarmup) }
            let mutationStream = provider.start(mutationBus: mutationBus)
            let task = Task { [weak self] in
                guard let self else { return }
                for await mutation in mutationStream {
                    if Task.isCancelled { break }
                    await mutationBus.emit(mutation)
                }
                await cleanupFinishedBonjourTasks()
            }
            bonjourTasks.append(task)
        }
    }

    func stopBonjour() async {
        guard providersRunning else { return }
        providersRunning = false
        bonjourTasks.forEach { $0.cancel() }
        bonjourTasks.removeAll()
        providers.forEach { $0.stop() }
    }

    func startScan(
        pingHosts: [String],
        pingConfig: PingConfig,
        mdnsWarmupSeconds: Double = 1.0,
        autoEnumerateIfEmpty: Bool = true,
        maxAutoEnumeratedHosts: Int = 256
    ) async {
        guard scanTask == nil else { return }
        scanRunning = true
        scanTask = Task { [weak self] in
            guard let self else { return }
            do {
                await pingOrchestrator.currentProgress()?.reset()
                if mdnsWarmupSeconds > 0 {
                    try await Task.sleep(nanoseconds: UInt64(mdnsWarmupSeconds * 1_000_000_000))
                }
                try Task.checkCancellation()
                await runEnumerationAndPing(
                    pingHosts: pingHosts,
                    pingConfig: pingConfig,
                    autoEnumerateIfEmpty: autoEnumerateIfEmpty,
                    maxAutoEnumeratedHosts: maxAutoEnumeratedHosts
                )
            } catch is CancellationError {
                await pingOrchestrator.currentProgress()?.reset()
            } catch {
                LoggingService.warn("scan task error: \(error)", category: .discovery)
                let message = error.localizedDescription
                if let progress = await pingOrchestrator.currentProgress() {
                    await MainActor.run { progress.lastErrorMessage = message }
                }
            }
            await finishScan()
        }
    }

    #if os(macOS)
        func startDiscoveryPipeline(maxAutoEnumeratedHosts: Int) async {
            await startBonjour()
            await startARPOnly(maxAutoEnumeratedHosts: maxAutoEnumeratedHosts)
        }

        func startARPOnly(maxAutoEnumeratedHosts: Int) async {
            guard scanTask == nil else { return }
            scanRunning = true
            scanTask = Task { [weak self] in
                guard let self else { return }
                do {
                    await pingOrchestrator.currentProgress()?.reset()
                    try Task.checkCancellation()
                    await runEnumerationAndPing(
                        pingHosts: [],
                        pingConfig: PingConfig(host: "arp-only", count: 1, interval: 1.0, timeoutPerPing: 1.0),
                        autoEnumerateIfEmpty: false,
                        maxAutoEnumeratedHosts: maxAutoEnumeratedHosts
                    )
                } catch is CancellationError {
                    await pingOrchestrator.currentProgress()?.reset()
                } catch {
                    LoggingService.warn("arp-only task error: \(error)", category: .arp)
                }
                await finishScan()
            }
        }
    #else
        func startDiscoveryPipeline(
            pingHosts: [String],
            pingConfig: PingConfig,
            mdnsWarmupSeconds: Double,
            autoEnumerateIfEmpty: Bool,
            maxAutoEnumeratedHosts: Int
        ) async {
            await startScan(
                pingHosts: pingHosts,
                pingConfig: pingConfig,
                mdnsWarmupSeconds: mdnsWarmupSeconds,
                autoEnumerateIfEmpty: autoEnumerateIfEmpty,
                maxAutoEnumeratedHosts: maxAutoEnumeratedHosts
            )
        }
    #endif

    func stopScan() async {
        guard let task = scanTask else { return }
        scanRunning = false
        task.cancel()
        scanTask = nil
        await pingOrchestrator.currentProgress()?.reset()
    }

    func currentState() -> (bonjour: Bool, scanning: Bool) {
        (providersRunning, scanRunning)
    }
}

private extension DiscoveryCoordinator {
    func runEnumerationAndPing(
        pingHosts: [String],
        pingConfig: PingConfig,
        autoEnumerateIfEmpty: Bool,
        maxAutoEnumeratedHosts: Int
    ) async {
        guard !Task.isCancelled else { return }
        await pingOrchestrator.currentProgress()?.setPhase(.arpPriming)
        #if os(macOS)
            if !providersRunning, !autoBonjourStarted {
                autoBonjourStarted = true
                await startBonjour()
            }
            await emitARPEntries(for: [])
        #endif

        let hosts = await resolveHosts(
            pingHosts: pingHosts,
            autoEnumerateIfEmpty: autoEnumerateIfEmpty,
            maxAutoEnumeratedHosts: maxAutoEnumeratedHosts
        )
        guard !Task.isCancelled else { return }
        if let progress = await pingOrchestrator.currentProgress() {
            await progress.begin(total: hosts.count)
        }

        if hosts.isEmpty {
            await handleEmptyHostList()
            return
        }

        #if os(macOS)
            await pingOrchestrator.currentProgress()?.setPhase(.arpPriming)
            await mergeARPIntoExisting(for: Set(hosts), delaySeconds: 0.0)
        #endif

        await pingOrchestrator.currentProgress()?.setPhase(.pinging)
        await pingOrchestrator.enqueue(hosts: hosts, config: pingConfig)
        await waitForPingCompletion()
        guard !Task.isCancelled else { return }

        #if os(macOS)
            await pingOrchestrator.currentProgress()?.setPhase(.arpRefresh)
            await arpService.populateCache(for: hosts)
        #endif

        let ipToMac = await arpService.getMACAddresses(for: Set(hosts), delaySeconds: 0.2)
        await applyARPResults(ipToMac, for: hosts)
    }

    func resolveHosts(pingHosts: [String], autoEnumerateIfEmpty: Bool, maxAutoEnumeratedHosts: Int) async -> [String] {
        guard pingHosts.isEmpty, autoEnumerateIfEmpty else { return pingHosts }
        await pingOrchestrator.currentProgress()?.setPhase(.enumerating)
        let enumerated = hostEnumerator.enumerate(maxHosts: maxAutoEnumeratedHosts)
        LoggingService.info("auto-enumerated hosts count=\(enumerated.count)", category: .discovery)
        return enumerated
    }

    func handleEmptyHostList() async {
        await pingOrchestrator.currentProgress()?.setPhase(.arpPriming)
        LoggingService.info("no hosts enumerated; attempting ARP-only population", category: .arp)
        #if os(macOS)
            await emitARPEntries(for: [])
        #endif
        if let progress = await pingOrchestrator.currentProgress() {
            await MainActor.run { progress.finished = true }
        }
    }

    func waitForPingCompletion() async {
        guard let progress = await pingOrchestrator.currentProgress() else { return }
        var current = await progress.getCurrentProgress()
        while !current.finished {
            if Task.isCancelled { return }
            try? await Task.sleep(nanoseconds: 500_000_000)
            current = await progress.getCurrentProgress()
        }
    }

    #if os(macOS)
        func emitARPEntries(for ips: Set<String>) async {
            let arpMap = await arpService.getMACAddresses(for: ips)
            for (ip, mac) in arpMap {
                let device = Device(
                    primaryIP: ip,
                    ips: [ip],
                    macAddress: mac,
                    discoverySources: [.arp],
                    firstSeen: Date(),
                    lastSeen: Date()
                )
                let change = DeviceChange(before: nil, after: device, changed: Set(DeviceField.allCases), source: .arp)
                await mutationBus.emit(.change(change))
            }
            LoggingService.info("ARP-only population count=\(arpMap.count)", category: .arp)
        }

        func mergeARPIntoExisting(for ips: Set<String>, delaySeconds: Double) async {
            let map = await arpService.getMACAddresses(for: ips, delaySeconds: delaySeconds)
            for (ip, mac) in map {
                guard let existing = await MainActor.run(body: {
                    store.devices.first { $0.primaryIP == ip || $0.ips.contains(ip) }
                }) else { continue }
                var updated = existing
                if (updated.macAddress ?? "").isEmpty { updated.macAddress = mac }
                updated.discoverySources.insert(.arp)
                let change = DeviceChange(
                    before: existing,
                    after: updated,
                    changed: [.macAddress, .discoverySources],
                    source: .arp
                )
                await mutationBus.emit(.change(change))
            }
        }
    #endif

    func applyARPResults(_ ipToMac: [String: String], for hosts: [String]) async {
        for (ip, mac) in ipToMac {
            if let existing = await MainActor.run(body: {
                store.devices.first { $0.primaryIP == ip || $0.ips.contains(ip) }
            }) {
                var updated = existing
                if (updated.macAddress ?? "").isEmpty { updated.macAddress = mac }
                updated.discoverySources.insert(.arp)
                let change = DeviceChange(
                    before: existing,
                    after: updated,
                    changed: [.macAddress, .discoverySources],
                    source: .arp
                )
                await mutationBus.emit(.change(change))
            }
        }
        for host in hosts {
            guard let mac = ipToMac[host] else { continue }
            let exists = await MainActor.run {
                store.devices.contains { $0.primaryIP == host || $0.ips.contains(host) }
            }
            guard !exists else { continue }
            let device = Device(
                primaryIP: host,
                ips: [host],
                macAddress: mac,
                discoverySources: [.arp],
                firstSeen: Date(),
                lastSeen: Date()
            )
            let change = DeviceChange(before: nil, after: device, changed: Set(DeviceField.allCases), source: .arp)
            await mutationBus.emit(.change(change))
        }
    }

    func cleanupFinishedBonjourTasks() async {
        bonjourTasks.removeAll { $0.isCancelled }
    }

    func finishScan() async {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(macCatalyst)
            if !providersRunning, !autoBonjourStarted {
                autoBonjourStarted = true
                await startBonjour()
            }
        #endif
        scanRunning = false
        scanTask = nil
    }
}
