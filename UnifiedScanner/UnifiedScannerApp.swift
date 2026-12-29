import SwiftUI

@main
struct UnifiedScannerApp: App {
    let launchMode: LaunchMode
    let appEnvironment: AppEnvironment
    let portScanService: PortScanService
    let httpFingerprintService: HTTPFingerprintService
    let sshHostKeyService: SSHHostKeyService

    @State var snapshotStore: SnapshotService
    @State var scanProgress = ScanProgress()
    @State var appSettings: AppSettings
    @State var networkInfo: NetworkInfoService
    @State var discoveryCoordinator: DiscoveryCoordinator?
    @State var coordinatorStarted = false
    @State var isBonjourRunning = false
    @State var isScanRunning = false
    @State var scanMonitorTask: Task<Void, Never>?
    @State var portScannerStarted = false
    @State var sshHostKeyStarted = false
    @State var httpFingerprintStarted = false
    @State var showSettingsFromMenu = false

    let defaultPingConfig = PingConfig(host: "placeholder", count: 2, interval: 1.0, timeoutPerPing: 1.0)
    let defaultMaxHosts = 254

    init() {
        let mode = LaunchMode.from()
        launchMode = mode
        let settings = AppSettings()
        let environment = AppEnvironment()
        appEnvironment = environment
        portScanService = environment.makePortScanService(
            ports: settings.activeScanPorts,
            timeout: settings.portScanTimeout
        )
        httpFingerprintService = environment.makeHTTPFingerprintService()
        sshHostKeyService = environment.makeSSHHostKeyService()
        _appSettings = State(initialValue: settings)

        let offlineInterval: TimeInterval = mode.disablesNetworkDiscovery ? 0 : 60
        let persistence: DevicePersistence? = mode.disablesNetworkDiscovery ? NoOpDevicePersistence() : nil
        let store = environment.makeSnapshotService(
            persistence: persistence,
            offlineCheckInterval: offlineInterval,
            allowDocumentationRanges: mode == .demoFixtures
        )
        if mode == .demoFixtures {
            store.replaceDevicesForDemo(DemoFixtures.devices())
        } else if mode == .emptyState || mode == .offlineError {
            store.replaceDevicesForDemo([])
        }
        _snapshotStore = State(initialValue: store)

        let netInfo = switch mode {
        case .demoFixtures, .emptyState, .disabledDiscovery:
            NetworkInfoService(demoInterface: .demo(), demoWiFi: "Studio-Demo")
        case .offlineError:
            NetworkInfoService(forcesOffline: true)
        case .live:
            NetworkInfoService()
        }
        _networkInfo = State(initialValue: netInfo)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(
                store: snapshotStore,
                progress: scanProgress,
                settings: appSettings,
                networkInfo: networkInfo,
                isBonjourRunning: $isBonjourRunning,
                isScanRunning: $isScanRunning,
                startBonjour: { startBonjour() },
                stopBonjour: { stopBonjour() },
                startScan: { startScan() },
                stopScan: { stopScan() },
                onPortsChanged: { syncPortScannerConfig() },
                showSettingsFromMenu: $showSettingsFromMenu
            )
            .preferredColorScheme(resolvedColorScheme)
            .onAppear {
                #if os(macOS)
                    if
                        let snapshotDir = ProcessInfo.processInfo.environment["UNIFIEDSCANNER_SNAPSHOT_DIR"],
                        !snapshotDir.isEmpty
                    {
                        MacSnapshotExporter.runIfRequested()
                        return
                    }
                #endif
                startDiscoveryIfNeeded()
            }
            .environment(appEnvironment)
            #if os(macOS)
                .frame(minWidth: 780, minHeight: 520)
            #endif
        }
        #if os(macOS)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Settings…") { showSettingsFromMenu = true }
                    .keyboardShortcut(",", modifiers: .command)
            }
        }
        #endif
    }

    private var resolvedColorScheme: ColorScheme? {
        switch ProcessInfo.processInfo.environment["UNIFIEDSCANNER_APPEARANCE"]?.lowercased() {
        case "light": .light
        case "dark": .dark
        default: appSettings.appearance.colorScheme
        }
    }
}

private struct NoOpDevicePersistence: DevicePersistence {
    func load(key: String) -> [Device] { [] }
    func save(_ devices: [Device], key: String) {}
}
