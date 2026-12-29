import SwiftUI

struct ContentView: View {
    let store: SnapshotService
    let progress: ScanProgress
    @Bindable var settings: AppSettings

    @Binding var isBonjourRunning: Bool
    @Binding var isScanRunning: Bool
    let startBonjour: () -> Void
    let stopBonjour: () -> Void
    let startScan: () -> Void
    let stopScan: () -> Void
    let onPortsChanged: () -> Void
    @Binding var showSettingsFromMenu: Bool

    @State var selectedDeviceID: String?
    @State var sheetDeviceSnapshot: Device?
    @State var searchText = ""
    @State var selectedFilter: DeviceFilter = .all
    @State var sortOrder: DeviceSortOrder = .ipAddress
    @State var statusViewModel: StatusDashboardViewModel
    @State var showExportAlert = false
    @State var exportAlertMessage = ""

    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @Environment(\.scenePhase) private var scenePhase

    init(
        store: SnapshotService,
        progress: ScanProgress,
        settings: AppSettings,
        networkInfo: NetworkInfoService,
        isBonjourRunning: Binding<Bool>,
        isScanRunning: Binding<Bool>,
        startBonjour: @escaping () -> Void,
        stopBonjour: @escaping () -> Void,
        startScan: @escaping () -> Void,
        stopScan: @escaping () -> Void,
        onPortsChanged: @escaping () -> Void,
        showSettingsFromMenu: Binding<Bool>
    ) {
        self.store = store
        self.progress = progress
        self.settings = settings
        _isBonjourRunning = isBonjourRunning
        _isScanRunning = isScanRunning
        self.startBonjour = startBonjour
        self.stopBonjour = stopBonjour
        self.startScan = startScan
        self.stopScan = stopScan
        self.onPortsChanged = onPortsChanged
        _showSettingsFromMenu = showSettingsFromMenu
        _statusViewModel = State(
            initialValue: StatusDashboardViewModel(
                progress: progress,
                networkProvider: networkInfo,
                settings: settings
            )
        )
    }

    var isCompact: Bool {
        #if os(iOS)
            horizontalSizeClass == .compact
        #else
            false
        #endif
    }

    var filteredDevices: [Device] {
        DeviceQuery.filter(store.devices, searchText: searchText, filter: selectedFilter, sort: sortOrder)
    }

    var deviceCount: Int { store.devices.count }
    var onlineCount: Int { store.devices.filter(\.isOnline).count }
    var serviceCount: Int { store.devices.reduce(0) { $0 + $1.displayServices.count } }

    var body: some View {
        Group {
            if isCompact { compactLayout } else { regularLayout }
        }
        .background(Theme.color(.bgRoot))
        .onAppear { handleAppear() }
        .onChange(of: store.devices.count) { _, _ in selectFirstDeviceIfNeeded() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { statusViewModel.refreshNetwork() } }
        .onChange(of: isScanRunning) { _, _ in statusViewModel.refreshNetwork() }
        .onChange(of: isBonjourRunning) { _, _ in statusViewModel.refreshNetwork() }
        .sheet(isPresented: $showSettingsFromMenu) {
            SettingsView(
                settings: settings,
                store: store,
                onPortsChanged: onPortsChanged,
                onExportSnapshot: exportSnapshot
            )
        }
        .alert("Snapshot Export", isPresented: $showExportAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(exportAlertMessage)
        }
    }
}
