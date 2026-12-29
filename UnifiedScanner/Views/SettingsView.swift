import SwiftUI

enum SettingsSection: String, CaseIterable, Identifiable {
    case general
    case discovery
    case logging
    case snapshot
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .discovery: "Discovery"
        case .logging: "Logging"
        case .snapshot: "Snapshot"
        case .about: "About"
        }
    }

    var subtitle: String {
        switch self {
        case .general: "Appearance and device detail display preferences."
        case .discovery: "Scan startup behavior, timeouts, and TCP port tiers."
        case .logging: "Runtime log verbosity and per-subsystem categories."
        case .snapshot: "Inventory stats, JSON export, and stored history."
        case .about: "Build version, platform capabilities, and privacy notes."
        }
    }

    var systemImage: String {
        switch self {
        case .general: "slider.horizontal.3"
        case .discovery: "dot.radiowaves.left.and.right"
        case .logging: "doc.text.magnifyingglass"
        case .snapshot: "externaldrive"
        case .about: "info.circle"
        }
    }
}

struct SettingsView: View {
    @Bindable var settings: AppSettings
    let store: SnapshotService
    let onPortsChanged: () -> Void
    let onExportSnapshot: () -> Void

    @Environment(\.dismiss) var dismiss
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State var selection: SettingsSection
    @State var editingTier: PortScanTier?
    @State var isPresentingAddTier = false
    @State var confirmClearDevices = false
    @Namespace private var sidebarSelection

    init(
        settings: AppSettings,
        store: SnapshotService,
        initialSection: SettingsSection = .general,
        onPortsChanged: @escaping () -> Void,
        onExportSnapshot: @escaping () -> Void
    ) {
        self.settings = settings
        self.store = store
        self.onPortsChanged = onPortsChanged
        self.onExportSnapshot = onExportSnapshot
        _selection = State(initialValue: initialSection)
    }

    var body: some View {
        #if os(macOS)
            macSettingsShell
        #else
            iosSettingsShell
        #endif
    }

    #if os(macOS)
        private var macSettingsShell: some View {
            HStack(spacing: 0) {
                macSidebar
                Rectangle().fill(Color.primary.opacity(0.08)).frame(width: 1)
                VStack(alignment: .leading, spacing: 0) {
                    SettingsHeader(title: selection.title, description: selection.subtitle) {
                        Button("Done") { dismiss() }
                            .buttonStyle(SettingsButtonStyle())
                            .keyboardShortcut(.escape, modifiers: [])
                    }
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            sectionContent(for: selection)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 24)
                        .padding(.top, 20)
                        .padding(.bottom, 24)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Theme.windowBackground)
            }
            .frame(minWidth: 820, minHeight: 580)
            .background(Theme.windowBackground)
            .tint(Color.accentColor)
            .sheet(isPresented: $isPresentingAddTier) {
                PortTierEditorSheet(existingTier: nil) { tier in
                    settings.saveTier(tier)
                    onPortsChanged()
                }
            }
            .sheet(item: $editingTier) { tier in
                PortTierEditorSheet(existingTier: tier) { updated in
                    settings.saveTier(updated)
                    onPortsChanged()
                }
            }
            .confirmationDialog("Clear Stored Devices?", isPresented: $confirmClearDevices, titleVisibility: .visible) {
                Button("Clear Devices", role: .destructive) { store.clearAllData() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes all saved devices from local storage and iCloud Key-Value Store.")
            }
        }

        private var macSidebar: some View {
            VStack(alignment: .leading, spacing: 0) {
                Text("Settings")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 14)

                VStack(spacing: 3) {
                    ForEach(SettingsSection.allCases) { section in
                        macSidebarItem(section)
                    }
                }
                Spacer(minLength: 0)
                Text(AppVersionInfo.current.shortVersion)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 12)
            }
            .padding(.top, 20)
            .padding(.bottom, 16)
            .padding(.horizontal, 12)
            .frame(width: 210)
            .background(Theme.windowBackground)
        }

        private func macSidebarItem(_ section: SettingsSection) -> some View {
            let isSelected = selection == section
            return Button {
                if reduceMotion {
                    selection = section
                } else {
                    withAnimation(.easeOut(duration: 0.18)) { selection = section }
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: section.systemImage)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                        .frame(width: 24)
                    Text(section.title)
                        .font(.system(size: 13, weight: isSelected ? .semibold : .regular, design: .rounded))
                        .foregroundStyle(isSelected ? .primary : .secondary)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.accentColor.opacity(0.14))
                            .matchedGeometryEffect(id: "settings_nav", in: sidebarSelection)
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.section.\(section.rawValue)")
        }
    #endif

    func tierBinding(for tier: PortScanTier) -> Binding<Bool> {
        Binding(
            get: { settings.portTiers.first { $0.id == tier.id }?.isEnabled ?? tier.isEnabled },
            set: { enabled in
                var updated = tier
                updated.isEnabled = enabled
                settings.saveTier(updated)
                onPortsChanged()
            }
        )
    }

    func exportJSONString() -> String? {
        guard let data = try? DeviceSnapshotExporter.encodeJSON(devices: store.devices) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
