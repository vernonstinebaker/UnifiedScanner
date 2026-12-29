#if os(macOS)
    import AppKit
    import SwiftUI

    @MainActor
    enum MacSnapshotExporter {
        private static var hasRun = false

        static func runIfRequested() {
            guard
                !hasRun,
                let dirPath = ProcessInfo.processInfo.environment["UNIFIEDSCANNER_SNAPSHOT_DIR"],
                !dirPath.isEmpty else { return }
            hasRun = true

            Task { @MainActor in
                let outputURL = URL(fileURLWithPath: dirPath, isDirectory: true)
                try? FileManager.default.createDirectory(at: outputURL, withIntermediateDirectories: true)
                renderSuite(into: outputURL)
                NSApp.terminate(nil)
            }
        }

        private static func renderSuite(into outputURL: URL) {
            let defaultsSuite = "UnifiedScanner.Snapshot.\(UUID().uuidString)"
            let defaults = UserDefaults(suiteName: defaultsSuite) ?? .standard
            defer { defaults.removePersistentDomain(forName: defaultsSuite) }

            let settings = AppSettings(defaults: defaults)
            let demoStore = makeStore(devices: DemoFixtures.devices())
            let emptyStore = makeStore(devices: [])

            renderMainSuite(outputURL: outputURL, settings: settings, demoStore: demoStore, emptyStore: emptyStore)
            renderSettingsSuite(outputURL: outputURL, settings: settings, demoStore: demoStore)
        }

        private static func renderMainSuite(
            outputURL: URL,
            settings: AppSettings,
            demoStore: SnapshotService,
            emptyStore: SnapshotService
        ) {
            let demoNet = NetworkInfoService(demoInterface: .demo(), demoWiFi: "Studio-Demo")
            let offlineNet = NetworkInfoService(forcesOffline: true)

            render(
                makeContentView(store: demoStore, settings: settings, net: demoNet),
                size: CGSize(width: 1180, height: 760),
                appearance: .dark,
                to: outputURL.appendingPathComponent("mac-main-dark.png")
            )
            render(
                makeContentView(store: demoStore, settings: settings, net: demoNet),
                size: CGSize(width: 1180, height: 760),
                appearance: .light,
                to: outputURL.appendingPathComponent("mac-main-light.png")
            )
            render(
                makeContentView(store: demoStore, settings: settings, net: demoNet),
                size: CGSize(width: 780, height: 540),
                appearance: .light,
                to: outputURL.appendingPathComponent("mac-compact-light.png")
            )
            render(
                makeContentView(store: emptyStore, settings: settings, net: offlineNet),
                size: CGSize(width: 1120, height: 700),
                appearance: .dark,
                to: outputURL.appendingPathComponent("mac-offline-dark.png")
            )
            render(
                makeContentView(store: emptyStore, settings: settings, net: demoNet),
                size: CGSize(width: 1120, height: 700),
                appearance: .light,
                to: outputURL.appendingPathComponent("mac-empty-light.png")
            )
        }

        private static func renderSettingsSuite(
            outputURL: URL,
            settings: AppSettings,
            demoStore: SnapshotService
        ) {
            let settingsSize = CGSize(width: 880, height: 620)
            let specs: [SettingsSnapshotSpec] = [
                .init(section: .general, appearance: .dark, filename: "mac-settings-general-dark.png"),
                .init(section: .discovery, appearance: .light, filename: "mac-settings-discovery-light.png"),
                .init(section: .logging, appearance: .dark, filename: "mac-settings-logging-dark.png"),
                .init(section: .snapshot, appearance: .light, filename: "mac-settings-snapshot-light.png"),
                .init(section: .about, appearance: .dark, filename: "mac-settings-about-dark.png")
            ]
            for spec in specs {
                render(
                    SettingsView(
                        settings: settings,
                        store: demoStore,
                        initialSection: spec.section,
                        onPortsChanged: {},
                        onExportSnapshot: {}
                    ),
                    size: settingsSize,
                    appearance: spec.appearance,
                    to: outputURL.appendingPathComponent(spec.filename)
                )
            }
            render(
                PortTierEditorSheet(
                    existingTier: PortScanTier(name: "Tier 0 · Core", ports: [22, 80, 443, 548], isEnabled: true),
                    onSave: { _ in }
                ),
                size: CGSize(width: 440, height: 320),
                appearance: .dark,
                to: outputURL.appendingPathComponent("mac-port-tier-editor-dark.png")
            )
        }

        private static func makeStore(devices: [Device]) -> SnapshotService {
            let store = SnapshotService(
                persistence: SnapshotNoOpPersistence(),
                offlineCheckInterval: 0,
                allowDocumentationRanges: true
            )
            store.replaceDevicesForDemo(devices)
            return store
        }

        private static func makeContentView(
            store: SnapshotService,
            settings: AppSettings,
            net: NetworkInfoService
        ) -> some View {
            ContentView(
                store: store,
                progress: ScanProgress(),
                settings: settings,
                networkInfo: net,
                isBonjourRunning: .constant(true),
                isScanRunning: .constant(false),
                startBonjour: {},
                stopBonjour: {},
                startScan: {},
                stopScan: {},
                onPortsChanged: {},
                showSettingsFromMenu: .constant(false)
            )
        }

        private static func render(
            _ view: some View,
            size: CGSize,
            appearance: SnapshotAppearance,
            to url: URL
        ) {
            let nsAppearance = NSAppearance(named: appearance.nsName)
            let previousAppearance = NSApp.appearance
            NSApp.appearance = nsAppearance
            defer { NSApp.appearance = previousAppearance }

            let wrapped = view
                .preferredColorScheme(appearance.colorScheme)
                .environment(\.colorScheme, appearance.colorScheme)
                .tint(Color.accentColor)
                .frame(width: size.width, height: size.height)

            let hosting = NSHostingView(rootView: wrapped)
            hosting.frame = CGRect(origin: .zero, size: size)
            hosting.appearance = nsAppearance

            let window = NSWindow(
                contentRect: CGRect(origin: .zero, size: size),
                styleMask: [.titled, .closable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.appearance = nsAppearance
            window.contentView = hosting
            hosting.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.35))
            hosting.layoutSubtreeIfNeeded()

            let scale = 2
            guard
                let rep = NSBitmapImageRep(
                    bitmapDataPlanes: nil,
                    pixelsWide: Int(size.width) * scale,
                    pixelsHigh: Int(size.height) * scale,
                    bitsPerSample: 8,
                    samplesPerPixel: 4,
                    hasAlpha: true,
                    isPlanar: false,
                    colorSpaceName: .deviceRGB,
                    bytesPerRow: 0,
                    bitsPerPixel: 0
                ) else { return }
            rep.size = size
            if let nsAppearance {
                nsAppearance.performAsCurrentDrawingAppearance {
                    hosting.cacheDisplay(in: hosting.bounds, to: rep)
                }
            } else {
                hosting.cacheDisplay(in: hosting.bounds, to: rep)
            }
            if let data = rep.representation(using: .png, properties: [:]) {
                try? data.write(to: url, options: .atomic)
            }
            window.orderOut(nil)
        }
    }

    private struct SettingsSnapshotSpec {
        let section: SettingsSection
        let appearance: SnapshotAppearance
        let filename: String
    }

    private enum SnapshotAppearance {
        case light
        case dark

        var nsName: NSAppearance.Name {
            switch self {
            case .dark: .darkAqua
            case .light: .aqua
            }
        }

        var colorScheme: ColorScheme {
            switch self {
            case .dark: .dark
            case .light: .light
            }
        }
    }

    private struct SnapshotNoOpPersistence: DevicePersistence {
        func load(key: String) -> [Device] { [] }
        func save(_ devices: [Device], key: String) {}
    }
#endif
