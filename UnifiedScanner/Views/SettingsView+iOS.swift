import SwiftUI

#if !os(macOS)
    extension SettingsView {
        var iosSettingsShell: some View {
            NavigationStack {
                Form {
                    Section("General") {
                        Picker("Appearance", selection: $settings.appearance) {
                            ForEach(AppSettings.AppearanceMode.allCases) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }
                        Toggle("Show Fingerprints", isOn: $settings.showFingerprints)
                        Toggle("Show Interface", isOn: $settings.showInterface)
                    }

                    Section("Discovery") {
                        Toggle("Auto-scan on launch", isOn: $settings.autoScanOnLaunch)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Port Probe Timeout")
                                Spacer()
                                Text("\(settings.portScanTimeout, format: .number.precision(.fractionLength(1))) s")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            Slider(value: $settings.portScanTimeout, in: 0.5 ... 5.0, step: 0.5)
                                .onChange(of: settings.portScanTimeout) { _, _ in onPortsChanged() }
                        }
                        ForEach(settings.portTiers) { tier in
                            HStack {
                                Toggle(isOn: tierBinding(for: tier)) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tier.name).font(.subheadline.weight(.medium))
                                        Text(tier.formattedPorts).font(.caption.monospaced())
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Button { editingTier = tier } label: { Image(systemName: "pencil") }
                                    .buttonStyle(.borderless)
                                    .accessibilityLabel("Edit \(tier.name)")
                                Button(role: .destructive) {
                                    settings.deleteTier(id: tier.id)
                                    onPortsChanged()
                                } label: { Image(systemName: "trash") }
                                    .buttonStyle(.borderless)
                                    .accessibilityLabel("Delete \(tier.name)")
                            }
                        }
                        Button { isPresentingAddTier = true } label: { Label("Add Port Tier", systemImage: "plus") }
                    }

                    Section("Logging") {
                        Picker("Level", selection: $settings.loggingLevel) {
                            ForEach(AppSettings.LoggingLevel.allCases) { level in
                                Text(level.displayName).tag(level)
                            }
                        }
                        ForEach(LoggingService.Category.allCases) { category in
                            Toggle(category.displayName, isOn: settings.binding(for: category))
                        }
                    }

                    Section("Snapshot") {
                        LabeledContent("Devices") {
                            Text("\(store.devices.count)").monospacedDigit()
                        }
                        LabeledContent("Online") {
                            Text("\(store.devices.filter(\.isOnline).count)").monospacedDigit()
                        }
                        if let exportText = exportJSONString() {
                            ShareLink(item: exportText, preview: SharePreview("UnifiedScanner Snapshot")) {
                                Label("Export JSON Snapshot", systemImage: "square.and.arrow.up")
                            }
                        }
                        Button(role: .destructive) { confirmClearDevices = true } label: {
                            Label("Clear Stored Devices", systemImage: "trash")
                        }
                    }

                    Section("About") {
                        LabeledContent("Version") {
                            Text(AppVersionInfo.current.displayString)
                                .font(.footnote.monospaced())
                                .monospacedDigit()
                        }
                        LabeledContent("License", value: "MIT")
                        Text("Discovery runs locally on your device. No analytics or telemetry are transmitted.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .navigationTitle("Settings")
                .tint(Color.accentColor)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                }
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
                .confirmationDialog(
                    "Clear Stored Devices?",
                    isPresented: $confirmClearDevices,
                    titleVisibility: .visible
                ) {
                    Button("Clear Devices", role: .destructive) { store.clearAllData() }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("This removes all saved devices from local storage and iCloud Key-Value Store.")
                }
            }
        }
    }
#endif
