import SwiftUI
#if canImport(AppKit)
    import AppKit
    import UniformTypeIdentifiers
#endif

extension ContentView {
    var compactLayout: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Theme.space(.sm)) {
                StatusSectionView(viewModel: statusViewModel) {
                    statusViewModel.refreshNetwork()
                    startScan()
                }
                .padding(.horizontal, Theme.space(.lg))
                .padding(.top, Theme.space(.sm))

                DeviceListView(
                    devices: filteredDevices,
                    totalDeviceCount: deviceCount,
                    isOffline: statusViewModel.isOffline,
                    selectedDeviceID: $selectedDeviceID,
                    sheetDeviceSnapshot: $sheetDeviceSnapshot,
                    searchText: $searchText,
                    selectedFilter: $selectedFilter,
                    sortOrder: $sortOrder,
                    mode: .compact,
                    onRunScan: startScan,
                    onClearFilters: clearFilters
                )
            }
            .safeAreaInset(edge: .bottom) {
                SummaryFooterView(deviceCount: deviceCount, onlineCount: onlineCount, serviceCount: serviceCount)
                    .padding(.horizontal, Theme.space(.lg))
                    .padding(.bottom, Theme.space(.sm))
                    .padding(.top, 4)
            }
            .background(Theme.color(.bgRoot))
            .navigationTitle("Devices")
            .toolbar { toolbarContent }
            .sheet(item: $sheetDeviceSnapshot) { snapshot in
                DeviceDetailSheet(device: snapshot, settings: settings) { newName in
                    store.renameDevice(id: snapshot.id, name: newName)
                    if let updated = store.devices.first(where: { $0.id == snapshot.id }) {
                        sheetDeviceSnapshot = updated
                    }
                }
            }
        }
    }

    var regularLayout: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: Theme.space(.sm)) {
                StatusSectionView(viewModel: statusViewModel) {
                    statusViewModel.refreshNetwork()
                    startScan()
                }
                .padding(.horizontal, Theme.space(.md))
                .padding(.top, Theme.space(.sm))

                DeviceListView(
                    devices: filteredDevices,
                    totalDeviceCount: deviceCount,
                    isOffline: statusViewModel.isOffline,
                    selectedDeviceID: $selectedDeviceID,
                    sheetDeviceSnapshot: .constant(nil),
                    searchText: $searchText,
                    selectedFilter: $selectedFilter,
                    sortOrder: $sortOrder,
                    mode: .sidebar,
                    onRunScan: startScan,
                    onClearFilters: clearFilters
                )
            }
            .safeAreaInset(edge: .bottom) {
                SummaryFooterView(deviceCount: deviceCount, onlineCount: onlineCount, serviceCount: serviceCount)
                    .padding(.horizontal, Theme.space(.md))
                    .padding(.bottom, Theme.space(.sm))
                    .padding(.top, 4)
            }
            .background(Theme.color(.bgRoot))
            .navigationTitle("Devices")
            .navigationSplitViewColumnWidth(min: 330, ideal: 390, max: 520)
            .toolbar { toolbarContent }
        } detail: {
            detailView
        }
    }

    var detailView: some View {
        Group {
            if let id = selectedDeviceID, let device = store.devices.first(where: { $0.id == id }) {
                UnifiedDeviceDetail(device: device, settings: settings) { newName in
                    store.renameDevice(id: device.id, name: newName)
                }
            } else if selectedDeviceID != nil {
                ContentUnavailableView("Device Not Found", systemImage: "questionmark.circle")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.color(.bgRoot))
            } else {
                ContentUnavailableView(
                    "Select a Device",
                    systemImage: "desktopcomputer.and.iphone",
                    description: Text(
                        "Choose a device from the list to inspect addresses, services, ports, and fingerprints."
                    )
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.color(.bgRoot))
            }
        }
    }

    @ToolbarContentBuilder
    var toolbarContent: some ToolbarContent {
        ToolbarView.toolbarContent(
            isBonjourRunning: $isBonjourRunning,
            isScanRunning: $isScanRunning,
            showSettings: $showSettingsFromMenu,
            actions: ToolbarActions(
                startBonjour: startBonjour,
                stopBonjour: stopBonjour,
                startScan: startScan,
                stopScan: stopScan,
                exportSnapshot: exportSnapshot
            )
        )
    }

    func handleAppear() {
        statusViewModel.refreshNetwork()
        selectFirstDeviceIfNeeded()
        if ProcessInfo.processInfo.environment["UNIFIEDSCANNER_OPEN_SETTINGS"] == "1" {
            showSettingsFromMenu = true
        }
    }

    func selectFirstDeviceIfNeeded() {
        if selectedDeviceID == nil, !isCompact, let first = store.devices.first {
            selectedDeviceID = first.id
        }
    }

    func clearFilters() {
        searchText = ""
        selectedFilter = .all
    }

    func exportSnapshot() {
        do {
            let data = try DeviceSnapshotExporter.encodeJSON(devices: store.devices)
            #if os(macOS)
                let panel = NSSavePanel()
                panel.allowedContentTypes = [.json]
                panel.nameFieldStringValue = "unifiedscanner-snapshot.json"
                panel.title = "Export Device Snapshot"
                if panel.runModal() == .OK, let url = panel.url {
                    try data.write(to: url, options: .atomic)
                    exportAlertMessage = "Saved \(store.devices.count) devices to \(url.lastPathComponent)."
                    showExportAlert = true
                }
            #else
                let tempURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent("unifiedscanner-snapshot.json")
                try data.write(to: tempURL, options: .atomic)
                exportAlertMessage = "Snapshot prepared (\(store.devices.count) devices). Open Settings → Snapshot to share."
                showExportAlert = true
            #endif
        } catch {
            exportAlertMessage = "Export failed: \(error.localizedDescription)"
            showExportAlert = true
        }
    }
}
