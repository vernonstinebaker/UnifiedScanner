import SwiftUI

struct ConfidenceLevelView: View {
    let confidence: ClassificationConfidence

    private var fillFraction: CGFloat {
        switch confidence {
        case .high: 1.0
        case .medium: 2.0 / 3.0
        case .low: 1.0 / 3.0
        case .unknown: 0.0
        }
    }

    private var fillColor: Color {
        switch confidence {
        case .high: Theme.color(.statusOnline)
        case .medium: Theme.color(.accentWarn)
        case .low: Theme.color(.accentDanger)
        case .unknown: Theme.color(.accentMuted)
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.color(.bgElevated))
                GeometryReader { proxy in
                    Capsule().fill(fillColor).frame(width: proxy.size.width * fillFraction)
                }
            }
            .frame(width: 56, height: 6)
            Text("\(confidence.rawValue.capitalized) confidence")
                .font(Theme.Typography.tag)
                .foregroundStyle(Theme.color(.textSecondary))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Classification confidence \(confidence.rawValue.capitalized)")
    }
}

struct RenameDeviceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    let onSave: (String?) -> Void

    init(currentName: String, onSave: @escaping (String?) -> Void) {
        _name = State(initialValue: currentName)
        self.onSave = onSave
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Rename Device").font(.system(size: 18, weight: .semibold, design: .rounded))
            StyledSettingsTextField(text: $name, placeholder: "Leave empty to use auto-detected name")
            HStack {
                Button("Reset Name") { onSave(nil)
                    dismiss()
                }.buttonStyle(SettingsButtonStyle())
                Spacer()
                Button("Cancel") { dismiss() }.buttonStyle(SettingsButtonStyle()).keyboardShortcut(.cancelAction)
                Button("Save") { onSave(name)
                    dismiss()
                }
                .buttonStyle(SettingsButtonStyle(isPrimary: true))
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        #if os(macOS)
            .frame(width: 380)
        #endif
            .background(Theme.windowBackground)
            .tint(Color.accentColor)
    }
}
