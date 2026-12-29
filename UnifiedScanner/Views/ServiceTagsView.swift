import SwiftUI
#if canImport(UIKit)
    import UIKit
#elseif canImport(AppKit)
    import AppKit
#endif

struct PillFlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            usedWidth = max(usedWidth, x + size.width)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth.isFinite ? maxWidth : usedWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

struct DiscoveryPillsView: View {
    let sources: [DiscoverySource]

    var body: some View {
        PillFlowLayout(spacing: Theme.space(.xs)) {
            ForEach(sources, id: \.self) { source in
                let style = Theme.discoveryStyle(for: source)
                Text(style.title)
                    .font(Theme.Typography.tag)
                    .padding(.horizontal, Theme.space(.sm))
                    .padding(.vertical, Theme.space(.xs))
                    .background(style.color.opacity(0.15), in: Capsule())
                    .foregroundStyle(style.color)
            }
        }
    }
}

struct ServiceTagsView: View {
    let services: [NetworkService]
    let device: Device
    var maxVisible: Int?
    var onCopyFeedback: ((String) -> Void)?

    @Environment(\.openURL) private var openURL

    var body: some View {
        let compilation = ServicePillCompiler.compile(services: services, maxVisible: maxVisible)
        PillFlowLayout(spacing: 6) {
            ForEach(compilation.pills) { pill in
                pillView(for: pill)
            }
        }
    }

    @ViewBuilder
    private func pillView(for pill: ServicePill) -> some View {
        if pill.isOverflow {
            Text(pill.label)
                .font(Theme.Typography.tag)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, Theme.space(.sm))
                .padding(.vertical, Theme.space(.xs))
                .background(Theme.color(.bgElevated), in: Capsule())
                .foregroundStyle(Theme.color(.textSecondary))
                .accessibilityLabel("\(pill.label) more services")
        } else if let type = pill.type {
            let style = Theme.style(for: type)
            let labelView = Text(pill.label)
                .font(Theme.Typography.tag)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, Theme.space(.sm))
                .padding(.vertical, Theme.space(.xs))
                .background(style.color.opacity(0.14), in: Capsule())
                .foregroundStyle(style.color)

            if let action = action(for: pill) {
                Button(action: action) {
                    labelView
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(pill.label) service")
                .accessibilityHint(type == .ssh ? "Copies SSH command" : "Opens service URL")
            } else {
                labelView
                    .accessibilityLabel("\(pill.label) service")
            }
        } else {
            Text(pill.label)
                .font(Theme.Typography.tag)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, Theme.space(.sm))
                .padding(.vertical, Theme.space(.xs))
                .background(Theme.color(.bgElevated), in: Capsule())
                .foregroundStyle(Theme.color(.textSecondary))
        }
    }

    private func action(for pill: ServicePill) -> (() -> Void)? {
        guard let type = pill.type, let host = hostForAction() else { return nil }
        let port = effectivePort(for: pill)
        switch type {
        case .http:
            return { openURLIfPossible(scheme: "http", host: host, port: port) }
        case .https:
            return { openURLIfPossible(scheme: "https", host: host, port: port) }
        case .ftp:
            return { openURLIfPossible(scheme: "ftp", host: host, port: port) }
        case .ssh:
            let command = port.map { $0 == 22 ? "ssh \(host)" : "ssh -p \($0) \(host)" } ?? "ssh \(host)"
            return {
                PlatformClipboard.copy(command)
                onCopyFeedback?("Copied \(command)")
            }
        default:
            return nil
        }
    }

    private func effectivePort(for pill: ServicePill) -> Int? {
        if let port = pill.port { return port }
        if let id = pill.serviceID, let match = services.first(where: { $0.id == id }) {
            return match.port
        }
        guard let type = pill.type else { return nil }
        return services.first { $0.type == type }?.port
    }

    private func hostForAction() -> String? {
        if let hostname = device.hostname, !hostname.isEmpty { return hostname }
        return device.bestDisplayIP ?? device.primaryIP
    }

    private func openURLIfPossible(scheme: String, host: String, port: Int?) {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        if let port, shouldSpecifyPort(for: scheme, port: port) {
            components.port = port
        }
        guard let url = components.url else { return }
        openURL(url)
    }

    private func shouldSpecifyPort(for scheme: String, port: Int) -> Bool {
        switch scheme {
        case "http": port != 80
        case "https": port != 443
        case "ftp": port != 21
        default: true
        }
    }
}

enum PlatformClipboard {
    static func copy(_ string: String) {
        #if canImport(UIKit)
            UIPasteboard.general.string = string
        #elseif canImport(AppKit)
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setString(string, forType: .string)
        #endif
    }
}
