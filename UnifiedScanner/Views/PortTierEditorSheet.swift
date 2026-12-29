import SwiftUI

struct PortTierEditorSheet: View {
    let existingTier: PortScanTier?
    let onSave: (PortScanTier) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var portsText: String
    @State private var isEnabled: Bool
    @State private var validationError: String?

    init(existingTier: PortScanTier? = nil, onSave: @escaping (PortScanTier) -> Void) {
        self.existingTier = existingTier
        self.onSave = onSave
        _name = State(initialValue: existingTier?.name ?? "")
        _portsText = State(initialValue: existingTier?.formattedPorts ?? "")
        _isEnabled = State(initialValue: existingTier?.isEnabled ?? true)
    }

    private var isEditing: Bool { existingTier != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text(isEditing ? "Edit Port Tier" : "Add Port Tier")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                Text("Label and comma-separated TCP ports (1–65535).")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Tier Name")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                StyledSettingsTextField(text: $name, placeholder: "e.g. Tier 2 · Databases")
                    .accessibilityIdentifier("portTier.name")
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("TCP Ports")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                StyledSettingsTextField(text: $portsText, placeholder: "e.g. 5432, 6379, 8080")
                    .font(.system(size: 13, design: .monospaced))
                    .accessibilityIdentifier("portTier.ports")
            }

            Toggle("Enable this tier during scans", isOn: $isEnabled)
                .toggleStyle(.switch)
                .tint(Color.accentColor)

            if let validationError {
                Label(validationError, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.color(.accentDanger))
            }

            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .buttonStyle(SettingsButtonStyle())
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button(isEditing ? "Save Changes" : "Add Tier") {
                    save()
                }
                .buttonStyle(SettingsButtonStyle(isPrimary: true))
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("portTier.save")
            }
        }
        .padding(22)
        #if os(macOS)
            .frame(width: 420)
        #endif
            .background(Theme.windowBackground)
            .tint(Color.accentColor)
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            validationError = "Enter a name for this port tier."
            return
        }
        let parsedPorts = PortScanTier.parsePorts(from: portsText)
        guard !parsedPorts.isEmpty else {
            validationError = "Enter at least one valid TCP port between 1 and 65535."
            return
        }
        let tier = PortScanTier(
            id: existingTier?.id ?? UUID(),
            name: trimmedName,
            ports: parsedPorts,
            isEnabled: isEnabled
        )
        onSave(tier)
        dismiss()
    }
}
