import SwiftUI

@MainActor
@Observable
final class StatusDashboardViewModel {
    struct StatusItem: Identifiable, Equatable {
        let id: String
        let icon: String
        let value: String
        let usesMono: Bool
    }

    enum ProgressState: Equatable {
        case idle
        case indeterminate(label: String)
        case determinate(current: Int, total: Int, caption: String, responsiveSummary: String)
        case completed(message: String)
    }

    private let progress: ScanProgress
    private let networkProvider: any NetworkStatusProviding
    private let settings: AppSettings

    init(
        progress: ScanProgress,
        networkProvider: any NetworkStatusProviding,
        settings: AppSettings
    ) {
        self.progress = progress
        self.networkProvider = networkProvider
        self.settings = settings
    }

    var isOffline: Bool {
        networkProvider.interface == nil
    }

    var errorMessage: String? {
        progress.lastErrorMessage
    }

    var statusItems: [StatusItem] {
        if isOffline {
            return [
                StatusItem(id: "wifi", icon: "wifi.slash", value: "Offline — No active network", usesMono: false)
            ]
        }
        #if os(macOS)
            let hostIcon = "laptopcomputer"
        #else
            let hostIcon = "iphone"
        #endif
        return [
            StatusItem(id: "network", icon: "network", value: networkProvider.networkDescription, usesMono: true),
            StatusItem(id: "ip", icon: hostIcon, value: networkProvider.ipDescription, usesMono: true),
            StatusItem(id: "wifi", icon: "wifi", value: networkProvider.wifiDisplay, usesMono: false)
        ]
    }

    var interfaceLine: String? {
        guard settings.showInterface, let interface = networkProvider.interface else { return nil }
        return "Interface: \(interface.name)"
    }

    var showInterfaceLine: Bool {
        interfaceLine != nil
    }

    var progressState: ProgressState {
        if progress.finished {
            return .completed(message: "Scan complete: \(progress.successHosts) responsive hosts")
        }
        if progress.started, !progress.finished, progress.totalHosts > 0 {
            return determinateState()
        }
        switch progress.phase {
        case .idle:
            return .idle
        case .arpPriming:
            return .indeterminate(label: "Priming ARP table…")
        case .enumerating:
            return .indeterminate(label: "Enumerating subnet…")
        case .arpRefresh:
            return .indeterminate(label: "Refreshing ARP entries…")
        case .mdnsWarmup:
            return .indeterminate(label: "Warming up mDNS…")
        case .pinging:
            return progress.totalHosts > 0 ? determinateState() : .indeterminate(label: "Pinging hosts…")
        case .complete:
            return .completed(message: "Scan complete: \(progress.successHosts) responsive hosts")
        }
    }

    func refreshNetwork() {
        networkProvider.refresh()
    }

    private func determinateState() -> ProgressState {
        let caption = switch progress.phase {
        case .pinging:
            "Pinging \(progress.completedHosts)/\(progress.totalHosts) hosts"
        case .mdnsWarmup:
            "Warming up mDNS…"
        default:
            "Scanning \(progress.completedHosts)/\(progress.totalHosts) hosts"
        }
        return .determinate(
            current: progress.completedHosts,
            total: progress.totalHosts,
            caption: caption,
            responsiveSummary: "\(progress.successHosts) responsive"
        )
    }
}

struct StatusSectionView: View {
    let viewModel: StatusDashboardViewModel
    var showOfflineBanner = true
    var onRetry: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.space(.sm)) {
            networkStatusHeader
            if let errorMessage = viewModel.errorMessage {
                banner(icon: "exclamationmark.triangle.fill", text: errorMessage, tint: Theme.color(.accentDanger))
            } else if showOfflineBanner, viewModel.isOffline {
                banner(
                    icon: "wifi.slash",
                    text: "No active network detected. Connect to a LAN or Wi-Fi network.",
                    tint: Theme.color(.accentWarn)
                )
            }
            progressSection
        }
    }

    private var networkStatusHeader: some View {
        VStack(alignment: .leading, spacing: Theme.space(.xs)) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.space(.md)) {
                    ForEach(viewModel.statusItems) { item in
                        statusPill(item)
                    }
                    Spacer(minLength: 0)
                }
                VStack(alignment: .leading, spacing: Theme.space(.xs)) {
                    ForEach(viewModel.statusItems) { item in
                        statusPill(item)
                    }
                }
            }
            if let line = viewModel.interfaceLine {
                Text(line)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.color(.textTertiary))
            }
        }
        .cardStyle(cornerRadius: Theme.radius(.md))
        .accessibilityElement(children: .combine)
    }

    private func statusPill(_ item: StatusDashboardViewModel.StatusItem) -> some View {
        HStack(spacing: Theme.space(.xs)) {
            Image(systemName: item.icon)
                .foregroundStyle(viewModel.isOffline ? Theme.color(.accentWarn) : Theme.color(.accentPrimary))
                .font(.caption.weight(.semibold))
            Text(item.value)
                .font(item.usesMono ? Theme.Typography.mono : Theme.Typography.caption)
                .monospacedDigit()
                .foregroundStyle(Theme.color(.textSecondary))
                .lineLimit(1)
        }
    }

    private func banner(icon: String, text: String, tint: Color) -> some View {
        HStack(spacing: Theme.space(.sm)) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .font(.subheadline)
            Text(text)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.color(.textPrimary))
                .frame(maxWidth: .infinity, alignment: .leading)
            if let onRetry {
                Button("Retry", action: onRetry)
                    .font(Theme.Typography.caption)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, Theme.space(.md))
        .padding(.vertical, Theme.space(.sm))
        .background {
            RoundedRectangle(cornerRadius: Theme.radius(.md), style: .continuous)
                .fill(tint.opacity(0.12))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.radius(.md), style: .continuous)
                        .strokeBorder(tint.opacity(0.35), lineWidth: 1)
                }
        }
    }

    @ViewBuilder
    private var progressSection: some View {
        switch viewModel.progressState {
        case .idle:
            EmptyView()
        case let .indeterminate(label):
            HStack(spacing: Theme.space(.sm)) {
                ProgressView()
                    .controlSize(.small)
                    .tint(Theme.color(.accentPrimary))
                Text(label)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.color(.textSecondary))
            }
        case let .determinate(current, total, caption, responsiveSummary):
            VStack(alignment: .leading, spacing: Theme.space(.xs)) {
                ProgressView(value: Double(current), total: Double(max(total, 1)))
                    .tint(Theme.color(.accentPrimary))
                HStack(spacing: Theme.space(.sm)) {
                    Text(caption)
                    Spacer(minLength: 0)
                    Text(responsiveSummary)
                }
                .font(Theme.Typography.caption)
                .monospacedDigit()
                .foregroundStyle(Theme.color(.textSecondary))
            }
        case let .completed(message):
            Label(message, systemImage: "checkmark.circle.fill")
                .font(Theme.Typography.caption)
                .monospacedDigit()
                .foregroundStyle(Theme.color(.statusOnline))
        }
    }
}
