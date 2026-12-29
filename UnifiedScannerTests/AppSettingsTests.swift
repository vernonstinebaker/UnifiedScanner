import Foundation
import Testing
@testable import UnifiedScanner

@Suite("AppSettings")
@MainActor
struct AppSettingsTests {
    private let suiteName: String
    private let defaults: UserDefaults

    init() {
        suiteName = "UnifiedScanner.AppSettingsTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName) ?? .standard
        defaults.removePersistentDomain(forName: suiteName)
    }

    @Test func `Uses default values when no stored settings exist`() {
        let settings = AppSettings(defaults: defaults)
        #expect(settings.loggingLevel == .info)
        #expect(settings.showFingerprints)
        #expect(!settings.showInterface)
        #expect(settings.autoScanOnLaunch)
        #expect(settings.appearance == .system)
        #expect(settings.portScanTimeout == 1.5)
        #expect(settings.activeScanPorts == [22, 80, 443])
        #expect(settings.enabledLogCategories == Set(LoggingService.Category.allCases))
        defaults.removePersistentDomain(forName: suiteName)
    }

    @Test func `Loads persisted logging level, categories, appearance, and flags`() {
        defaults.set("debug", forKey: "unifiedscanner:settings:loggingLevel")
        defaults.set(["ping", "arp"], forKey: "unifiedscanner:settings:loggingCategories")
        defaults.set(false, forKey: "unifiedscanner:settings:showFingerprints")
        defaults.set(true, forKey: "unifiedscanner:settings:showInterface")
        defaults.set(false, forKey: "unifiedscanner:settings:autoScanOnLaunch")
        defaults.set("dark", forKey: "unifiedscanner:settings:appearance")
        defaults.set(9.0, forKey: "unifiedscanner:settings:portScanTimeout")

        let settings = AppSettings(defaults: defaults)
        #expect(settings.loggingLevel == .debug)
        #expect(settings.enabledLogCategories == Set([.ping, .arp]))
        #expect(!settings.showFingerprints)
        #expect(settings.showInterface)
        #expect(!settings.autoScanOnLaunch)
        #expect(settings.appearance == .dark)
        #expect(settings.portScanTimeout == 5.0)
        defaults.removePersistentDomain(forName: suiteName)
    }

    @Test func `Persists mutations and clamps timeout bounds`() {
        let settings = AppSettings(defaults: defaults)
        settings.loggingLevel = .error
        settings.enabledLogCategories = [.general, .ping]
        settings.showFingerprints = false
        settings.portScanTimeout = 0.1
        settings.appearance = .light

        #expect(defaults.string(forKey: "unifiedscanner:settings:loggingLevel") == "error")
        let storedCategories = Set(
            defaults
                .array(forKey: "unifiedscanner:settings:loggingCategories") as? [String] ?? []
        )
        #expect(storedCategories == Set(["general", "ping"]))
        #expect(!defaults.bool(forKey: "unifiedscanner:settings:showFingerprints"))
        #expect(settings.portScanTimeout == 0.5)
        #expect(settings.appearance == .light)
        defaults.removePersistentDomain(forName: suiteName)
    }

    @Test func `Prevents empty logging categories by restoring general`() {
        let settings = AppSettings(defaults: defaults)
        settings.enabledLogCategories = []
        #expect(settings.enabledLogCategories == [.general])
        defaults.removePersistentDomain(forName: suiteName)
    }

    @Test func `Supports adding, editing, deleting, and resetting port tiers`() {
        let settings = AppSettings(defaults: defaults)
        let custom = PortScanTier(name: "Tier 2 · Databases", ports: [5432, 6379, 5432], isEnabled: true)
        settings.saveTier(custom)
        #expect(settings.activeScanPorts.contains(5432))
        #expect(settings.activeScanPorts.contains(6379))

        var edited = custom
        edited.ports = [3306]
        settings.saveTier(edited)
        #expect(settings.activeScanPorts.contains(3306))
        #expect(!settings.activeScanPorts.contains(5432))

        settings.deleteTier(id: custom.id)
        #expect(!settings.activeScanPorts.contains(3306))

        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded.portTiers.count == 2)

        settings.showFingerprints = false
        settings.resetToDefaults()
        #expect(settings.showFingerprints)
        #expect(settings.activeScanPorts == [22, 80, 443])
        defaults.removePersistentDomain(forName: suiteName)
    }

    @Test func `Parses valid TCP ports and ignores invalid tokens`() {
        let parsed = PortScanTier.parsePorts(from: "443, 0, abc, 70000; 22 80 443")
        #expect(parsed == [22, 80, 443])
    }

    @Test(arguments: AppSettings.LoggingLevel.allCases)
    func `Logging level maps display name and logger level`(level: AppSettings.LoggingLevel) {
        #expect(!level.displayName.isEmpty)
        #expect(level.id == level.rawValue)
    }
}

@Suite("StatusDashboardViewModel")
@MainActor
struct StatusDashboardViewModelTests {
    private final class MockNetworkStatusProvider: NetworkStatusProviding {
        var networkDescription = "192.0.2.0"
        var ipDescription = "192.0.2.10"
        var wifiDisplay = "Test Wi-Fi"
        var interface: NetworkInterfaceDetails? = .demo()
        private(set) var refreshCount = 0

        func refresh() {
            refreshCount += 1
        }
    }

    @Test func `Computes determinate progress and interface visibility directly`() {
        let suite = "UnifiedScanner.StatusVMTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defer { defaults.removePersistentDomain(forName: suite) }

        let progress = ScanProgress()
        let settings = AppSettings(defaults: defaults)
        settings.showInterface = false
        let network = MockNetworkStatusProvider()
        let viewModel = StatusDashboardViewModel(progress: progress, networkProvider: network, settings: settings)

        progress.totalHosts = 20
        progress.completedHosts = 10
        progress.successHosts = 6
        progress.started = true
        progress.finished = false
        progress.phase = .pinging

        #expect(viewModel.statusItems.count == 3)
        #expect(viewModel.interfaceLine == nil)
        #expect(!viewModel.showInterfaceLine)
        #expect(!viewModel.isOffline)
        #expect(viewModel.progressState == .determinate(
            current: 10,
            total: 20,
            caption: "Pinging 10/20 hosts",
            responsiveSummary: "6 responsive"
        ))

        settings.showInterface = true
        #expect(viewModel.interfaceLine == "Interface: en0")
    }

    @Test func `Reports offline state when no interface is present`() {
        let suite = "UnifiedScanner.StatusVMOffline.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defer { defaults.removePersistentDomain(forName: suite) }

        let progress = ScanProgress()
        let settings = AppSettings(defaults: defaults)
        let network = MockNetworkStatusProvider()
        network.interface = nil
        let viewModel = StatusDashboardViewModel(progress: progress, networkProvider: network, settings: settings)

        #expect(viewModel.isOffline)
        #expect(viewModel.statusItems.last?.icon == "wifi.slash")
    }

    @Test func `Refresh triggers network provider`() {
        let suite = "UnifiedScanner.StatusVMRefresh.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defer { defaults.removePersistentDomain(forName: suite) }

        let network = MockNetworkStatusProvider()
        let viewModel = StatusDashboardViewModel(
            progress: ScanProgress(),
            networkProvider: network,
            settings: AppSettings(defaults: defaults)
        )
        #expect(network.refreshCount == 0)
        viewModel.refreshNetwork()
        #expect(network.refreshCount == 1)
    }

    @Test func `Computes indeterminate state for enumerating phase`() {
        let suite = "UnifiedScanner.StatusVMIndeterminate.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defer { defaults.removePersistentDomain(forName: suite) }

        let progress = ScanProgress()
        let viewModel = StatusDashboardViewModel(
            progress: progress,
            networkProvider: MockNetworkStatusProvider(),
            settings: AppSettings(defaults: defaults)
        )

        progress.phase = .enumerating
        progress.started = true
        progress.finished = false
        progress.totalHosts = 0

        #expect(viewModel.progressState == .indeterminate(label: "Enumerating subnet…"))
    }
}
