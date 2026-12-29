import SwiftUI

struct DeviceListView: View {
    let devices: [Device]
    let totalDeviceCount: Int
    let isOffline: Bool
    @Binding var selectedDeviceID: String?
    @Binding var sheetDeviceSnapshot: Device?
    @Binding var searchText: String
    @Binding var selectedFilter: DeviceFilter
    @Binding var sortOrder: DeviceSortOrder
    let mode: LayoutMode
    let onRunScan: () -> Void
    let onClearFilters: () -> Void

    enum LayoutMode {
        case compact
        case sidebar
    }

    var body: some View {
        VStack(spacing: Theme.space(.sm)) {
            if totalDeviceCount > 0 {
                controlsBar
            }
            contentView
        }
    }

    private var controlsBar: some View {
        VStack(spacing: Theme.space(.xs)) {
            HStack(spacing: Theme.space(.xs)) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(Theme.color(.textTertiary))
                    TextField("Search name, IP, MAC, service…", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(Theme.Typography.caption)
                        .accessibilityIdentifier("search.field")
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(Theme.color(.textTertiary))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Clear search")
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(
                    Theme.color(.bgCard),
                    in: RoundedRectangle(cornerRadius: Theme.radius(.md), style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.radius(.md), style: .continuous)
                        .strokeBorder(Theme.color(.separator), lineWidth: 1)
                }

                Menu {
                    Picker("Sort by", selection: $sortOrder) {
                        ForEach(DeviceSortOrder.allCases) { order in
                            Text(order.displayName).tag(order)
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.color(.textSecondary))
                        .frame(width: 32, height: 30)
                        .background(
                            Theme.color(.bgCard),
                            in: RoundedRectangle(cornerRadius: Theme.radius(.md), style: .continuous)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: Theme.radius(.md), style: .continuous)
                                .strokeBorder(Theme.color(.separator), lineWidth: 1)
                        }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .accessibilityLabel("Sort devices (\(sortOrder.displayName))")
                .help("Sort by \(sortOrder.displayName)")
            }
            .padding(.horizontal, Theme.space(.lg))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(DeviceFilter.allCases) { filter in
                        filterChip(filter)
                    }
                }
            }
            .contentMargins(.horizontal, Theme.space(.lg), for: .scrollContent)
        }
    }

    private func filterChip(_ filter: DeviceFilter) -> some View {
        let isActive = selectedFilter == filter
        return Button {
            selectedFilter = filter
        } label: {
            Text(filter.displayName)
                .font(Theme.Typography.tag)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    isActive ? Color.accentColor : Theme.color(.bgCard),
                    in: Capsule()
                )
                .foregroundStyle(isActive ? Color.white : Theme.color(.textSecondary))
                .overlay {
                    Capsule()
                        .strokeBorder(isActive ? Color.clear : Theme.color(.separator), lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
    }

    @ViewBuilder
    private var contentView: some View {
        if totalDeviceCount == 0 {
            DeviceListEmptyState(
                systemImage: isOffline ? "wifi.slash" : "dot.radiowaves.left.and.right",
                title: isOffline ? "No Active Network" : "No Devices Discovered",
                description: isOffline
                    ? "Connect to Wi-Fi or Ethernet, then retry to scan your local subnet."
                    : "Run a scan or enable Bonjour to discover devices and services on your local network.",
                actionTitle: isOffline ? "Retry Scan" : "Run Scan",
                isProminent: true,
                action: onRunScan
            )
        } else if devices.isEmpty {
            DeviceListEmptyState(
                systemImage: "line.3.horizontal.decrease.circle",
                title: "No Matching Devices",
                description: "Try adjusting your search query or filter category.",
                actionTitle: "Clear Filters",
                isProminent: false,
                action: onClearFilters
            )
        } else {
            switch mode {
            case .compact:
                compactList
            case .sidebar:
                sidebarList
            }
        }
    }

    private var compactList: some View {
        List {
            ForEach(devices) { device in
                Button {
                    selectedDeviceID = device.id
                    sheetDeviceSnapshot = device
                } label: {
                    DeviceRowView(device: device, isSelected: false)
                }
                .buttonStyle(.plain)
                .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
        }
        .scrollContentBackground(.hidden)
        .listStyle(.plain)
    }

    private var sidebarList: some View {
        #if os(macOS)
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(devices) { device in
                        let isSelected = selectedDeviceID == device.id
                        Button {
                            selectedDeviceID = device.id
                        } label: {
                            DeviceRowView(device: device, isSelected: isSelected)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            }
        #else
            List(selection: $selectedDeviceID) {
                ForEach(devices) { device in
                    DeviceRowView(device: device, isSelected: selectedDeviceID == device.id)
                        .tag(device.id)
                        .listRowInsets(EdgeInsets(top: 5, leading: 12, bottom: 5, trailing: 12))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
            .listStyle(.plain)
        #endif
    }
}

private struct DeviceListEmptyState: View {
    let systemImage: String
    let title: String
    let description: String
    let actionTitle: String
    let isProminent: Bool
    let action: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(Theme.color(.textTertiary))
                .accessibilityHidden(true)
            Text(title)
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .foregroundStyle(Theme.color(.textPrimary))
            Text(description)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.color(.textSecondary))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
            if isProminent {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
                    .tint(Color.accentColor)
                    .padding(.top, 2)
            } else {
                Button(actionTitle, action: action)
                    .buttonStyle(.bordered)
                    .tint(Color.accentColor)
            }
        }
        .padding(Theme.space(.xl))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
