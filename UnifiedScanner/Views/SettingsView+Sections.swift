import SwiftUI
#if canImport(AppKit)
    import AppKit
#endif

extension SettingsView {
    @ViewBuilder
    func sectionContent(for section: SettingsSection) -> some View {
        switch section {
        case .general: generalSection
        case .discovery: discoverySection
        case .logging: loggingSection
        case .snapshot: snapshotSection
        case .about: aboutSection
        }
    }

    private var generalSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            SettingsSubsection(label: "Appearance") {
                HStack(spacing: 12) {
                    Text("Theme").font(.system(size: 13, weight: .medium))
                    Spacer()
                    Picker("Appearance", selection: $settings.appearance) {
                        ForEach(AppSettings.AppearanceMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 240)
                }
                .padding(14)
                .background { InputSurface(cornerRadius: 12) }
            }

            SettingsSubsection(label: "Display") {
                VStack(spacing: 10) {
                    toggleCard(
                        title: "Show Fingerprints",
                        subtitle: "Display HTTP headers, TLS certificate CN, and SSH host key hashes.",
                        isOn: $settings.showFingerprints
                    )
                    toggleCard(
                        title: "Show Network Interface",
                        subtitle: "Include the active interface identifier (for example, en0) in status.",
                        isOn: $settings.showInterface
                    )
                }
            }
        }
    }

    private var discoverySection: some View {
        VStack(alignment: .leading, spacing: 20) {
            SettingsSubsection(label: "Scanning Behavior") {
                VStack(spacing: 10) {
                    toggleCard(
                        title: "Auto-Scan on Launch",
                        subtitle: "Begin Bonjour and platform discovery automatically when opening the app.",
                        isOn: $settings.autoScanOnLaunch
                    )
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Port Probe Timeout").font(.system(size: 13, weight: .medium))
                            Spacer()
                            Text("\(settings.portScanTimeout, format: .number.precision(.fractionLength(1))) s")
                                .font(.system(size: 13, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $settings.portScanTimeout, in: 0.5 ... 5.0, step: 0.5)
                            .onChange(of: settings.portScanTimeout) { _, _ in onPortsChanged() }
                    }
                    .padding(14)
                    .background { InputSurface(cornerRadius: 12) }
                }
            }

            SettingsSubsection(label: "Configured Port Tiers") {
                VStack(alignment: .leading, spacing: 10) {
                    if settings.portTiers.isEmpty {
                        SettingsEmptyState(
                            title: "No Port Tiers",
                            subtitle: "Add a TCP port tier to probe services on discovered hosts.",
                            systemImage: "network"
                        )
                    } else {
                        ForEach(settings.portTiers) { tier in portTierRow(tier) }
                    }
                    HStack {
                        Button { isPresentingAddTier = true } label: { Label("Add Tier", systemImage: "plus") }
                            .buttonStyle(SettingsButtonStyle(isPrimary: true))
                            .accessibilityIdentifier("settings.addPortTier")
                        Spacer()
                        Text("\(settings.activeScanPorts.count) active ports")
                            .font(.system(size: 12))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 4)
                }
            }
        }
    }

    private func portTierRow(_ tier: PortScanTier) -> some View {
        HStack(spacing: 12) {
            Toggle("", isOn: tierBinding(for: tier))
                .toggleStyle(.switch)
                .labelsHidden()
                .accessibilityLabel("Enable \(tier.name)")
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(tier.name).font(.system(size: 13, weight: .semibold, design: .rounded))
                    TagBadge(
                        text: tier.isEnabled ? "Active" : "Paused",
                        tint: tier.isEnabled ? Theme.color(.accentPrimary) : .secondary
                    )
                }
                Text(tier.formattedPorts)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            Spacer(minLength: 0)
            CircularIconButton(systemImage: "pencil", accessibilityLabel: "Edit \(tier.name)") { editingTier = tier }
            CircularIconButton(
                systemImage: "trash",
                accessibilityLabel: "Delete \(tier.name)",
                tint: Theme.color(.accentDanger)
            ) {
                settings.deleteTier(id: tier.id)
                onPortsChanged()
            }
        }
        .padding(12)
        .background { InputSurface(cornerRadius: 12) }
    }

    private var loggingSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            SettingsSubsection(label: "Minimum Level") {
                HStack {
                    Text("Log Verbosity").font(.system(size: 13, weight: .medium))
                    Spacer()
                    Picker("Level", selection: $settings.loggingLevel) {
                        ForEach(AppSettings.LoggingLevel.allCases) { level in Text(level.displayName).tag(level) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 320)
                }
                .padding(14)
                .background { InputSurface(cornerRadius: 12) }
            }

            SettingsSubsection(label: "Categories") {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                    spacing: 10
                ) {
                    ForEach(LoggingService.Category.allCases) { category in
                        HStack {
                            Text(category.displayName).font(.system(size: 13))
                            Spacer()
                            Toggle("", isOn: settings.binding(for: category))
                                .toggleStyle(.switch)
                                .labelsHidden()
                                .accessibilityLabel("Toggle \(category.displayName) logging")
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background { InputSurface(cornerRadius: 12) }
                    }
                }
            }
        }
    }

    private var snapshotSection: some View {
        let onlineCount = store.devices.filter(\.isOnline).count
        let serviceCount = store.devices.reduce(0) { $0 + $1.displayServices.count }
        return VStack(alignment: .leading, spacing: 20) {
            SettingsSubsection(label: "Overview") {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    InsightStatCard(value: "\(store.devices.count)", label: "Devices", detail: "Persisted locally")
                    InsightStatCard(value: "\(onlineCount)", label: "Online", detail: "Recently reachable")
                    InsightStatCard(value: "\(serviceCount)", label: "Services", detail: "Deduplicated total")
                }
            }
            SettingsSubsection(label: "Actions") {
                HStack(spacing: 12) {
                    Button(action: onExportSnapshot) {
                        Label("Export JSON Snapshot", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(SettingsButtonStyle(isPrimary: true))
                    Button { store.saveSnapshotNow() } label: {
                        Label("Save Snapshot Now", systemImage: "externaldrive")
                    }
                    .buttonStyle(SettingsButtonStyle())
                    Spacer()
                    Button { confirmClearDevices = true } label: { Label("Clear Stored Devices", systemImage: "trash") }
                        .buttonStyle(SettingsButtonStyle(isDestructive: true))
                }
            }
        }
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            SettingsSubsection(label: "Application") {
                HStack(spacing: 16) {
                    #if os(macOS)
                        Image(nsImage: NSApp.applicationIconImage)
                            .resizable()
                            .frame(width: 64, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    #endif
                    VStack(alignment: .leading, spacing: 4) {
                        Text("UnifiedScanner").font(.system(size: 18, weight: .semibold, design: .rounded))
                        Text(AppVersionInfo.current.displayString)
                            .font(.system(size: 12, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                        Text("MIT License · Local-first network discovery")
                            .font(.system(size: 12))
                            .foregroundStyle(.tertiary)
                    }
                    Spacer()
                }
                .padding(16)
                .background { InputSurface(cornerRadius: 14) }
            }
            SettingsSubsection(label: "Platform Capabilities") {
                VStack(alignment: .leading, spacing: 8) {
                    capabilityRow(
                        title: "Bonjour / mDNS",
                        detail: "Browse and resolve local services with TXT records."
                    )
                    capabilityRow(title: "ARP Table (macOS)", detail: "Sandbox-safe route dump for IP-to-MAC mapping.")
                    capabilityRow(title: "ICMP Ping (iOS/iPadOS)", detail: "Concurrent reachability via SimplePingKit.")
                    capabilityRow(
                        title: "Port & HTTP/SSH Probes",
                        detail: "Configurable TCP tiers, headers, certs, and host keys."
                    )
                }
                .padding(14)
                .background { InputSurface(cornerRadius: 12) }
            }
            SettingsSubsection(label: "Privacy") {
                Text(
                    "All scanning, OUI lookups, classification, and snapshots stay on your device or your own "
                        + "iCloud Key-Value Store. UnifiedScanner includes no analytics or telemetry."
                )
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { InputSurface(cornerRadius: 12) }
            }
        }
    }

    private func capabilityRow(title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Circle().fill(Theme.color(.accentPrimary)).frame(width: 6, height: 6).padding(.top, 6)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold, design: .rounded))
                Text(detail).font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
    }

    private func toggleCard(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13, weight: .medium))
                Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Toggle("", isOn: isOn)
                .toggleStyle(.switch)
                .labelsHidden()
                .accessibilityLabel(title)
        }
        .padding(14)
        .background { InputSurface(cornerRadius: 12) }
    }
}
