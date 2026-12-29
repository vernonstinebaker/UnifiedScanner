import SwiftUI

extension UnifiedScannerApp {
    func startDiscoveryIfNeeded() {
        guard !launchMode.disablesNetworkDiscovery else { return }
        guard !coordinatorStarted else {
            Task { await updateCoordinatorState() }
            startScanMonitor()
            return
        }
        coordinatorStarted = true

        let orchestrator = PingOrchestrator(
            pingService: SimplePingKitService(),
            mutationBus: appEnvironment.deviceMutationBus,
            maxConcurrent: 32,
            progress: scanProgress
        )
        let coordinator = DiscoveryCoordinator(
            store: snapshotStore,
            pingOrchestrator: orchestrator,
            mutationBus: appEnvironment.deviceMutationBus,
            providers: [BonjourDiscoveryProvider()],
            arpService: ARPService()
        )
        discoveryCoordinator = coordinator

        guard appSettings.autoScanOnLaunch else { return }
        startEnrichmentServices()

        let maxHosts = defaultMaxHosts
        Task {
            await coordinator.startBonjour()
            #if os(macOS)
                await coordinator.startARPOnly(maxAutoEnumeratedHosts: maxHosts)
            #else
                await coordinator.startScan(
                    pingHosts: [],
                    pingConfig: defaultPingConfig,
                    mdnsWarmupSeconds: 1.0,
                    autoEnumerateIfEmpty: true,
                    maxAutoEnumeratedHosts: maxHosts
                )
            #endif
            await updateCoordinatorState()
            startScanMonitor()
            await rescanEnrichmentServices()
        }
    }

    func startEnrichmentServices() {
        if !portScannerStarted {
            portScannerStarted = true
            Task { await portScanService.start() }
        }
        if !sshHostKeyStarted {
            sshHostKeyStarted = true
            sshHostKeyService.start()
        }
        if !httpFingerprintStarted {
            httpFingerprintStarted = true
            httpFingerprintService.start()
            httpFingerprintService.rescan(devices: snapshotStore.devices, force: false)
        }
    }

    func rescanEnrichmentServices() async {
        let devices = snapshotStore.devices
        await portScanService.rescan(devices: devices)
        httpFingerprintService.rescan(devices: devices, force: true)
        sshHostKeyService.rescan(devices: devices, force: true)
    }

    func syncPortScannerConfig() {
        let ports = appSettings.activeScanPorts
        let timeout = appSettings.portScanTimeout
        Task { await portScanService.updateConfiguration(ports: ports, timeout: timeout) }
    }

    func startBonjour() {
        guard !launchMode.disablesNetworkDiscovery, let coordinator = discoveryCoordinator else { return }
        Task {
            await coordinator.startBonjour()
            await updateCoordinatorState()
        }
    }

    func stopBonjour() {
        guard let coordinator = discoveryCoordinator else { return }
        Task {
            await coordinator.stopBonjour()
            await updateCoordinatorState()
        }
    }

    func startScan() {
        guard !launchMode.disablesNetworkDiscovery, let coordinator = discoveryCoordinator else { return }
        startEnrichmentServices()
        Task {
            await coordinator.stopScan()
            await coordinator.stopBonjour()
            #if os(macOS)
                await coordinator.startDiscoveryPipeline(maxAutoEnumeratedHosts: defaultMaxHosts)
            #else
                await coordinator.startBonjour()
                await coordinator.startDiscoveryPipeline(
                    pingHosts: [],
                    pingConfig: defaultPingConfig,
                    mdnsWarmupSeconds: 0.5,
                    autoEnumerateIfEmpty: true,
                    maxAutoEnumeratedHosts: defaultMaxHosts
                )
            #endif
            await rescanEnrichmentServices()
            await updateCoordinatorState()
            startScanMonitor()
        }
    }

    func stopScan() {
        guard let coordinator = discoveryCoordinator else { return }
        Task {
            await coordinator.stopScan()
            await updateCoordinatorState()
            cancelScanMonitor()
        }
    }

    func updateCoordinatorState() async {
        guard let coordinator = discoveryCoordinator else {
            isBonjourRunning = false
            isScanRunning = false
            return
        }
        let state = await coordinator.currentState()
        isBonjourRunning = state.bonjour
        isScanRunning = state.scanning
    }

    func startScanMonitor() {
        cancelScanMonitor()
        guard let coordinator = discoveryCoordinator else { return }
        scanMonitorTask = Task { [weak coordinator] in
            guard let coordinator else { return }
            while !Task.isCancelled {
                let state = await coordinator.currentState()
                await MainActor.run {
                    isBonjourRunning = state.bonjour
                    isScanRunning = state.scanning
                }
                if !state.scanning { break }
                try? await Task.sleep(nanoseconds: 300_000_000)
            }
            await MainActor.run { scanMonitorTask = nil }
        }
    }

    func cancelScanMonitor() {
        scanMonitorTask?.cancel()
        scanMonitorTask = nil
    }
}
