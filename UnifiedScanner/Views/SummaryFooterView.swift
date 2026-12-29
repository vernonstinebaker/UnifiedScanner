import SwiftUI

struct SummaryFooterView: View {
    let deviceCount: Int
    let onlineCount: Int
    let serviceCount: Int

    var body: some View {
        HStack(spacing: 0) {
            StatBlock(count: deviceCount, title: "Devices", tint: Theme.color(.accentPrimary))
            divider
            StatBlock(count: onlineCount, title: "Online", tint: Theme.color(.statusOnline))
            divider
            StatBlock(count: serviceCount, title: "Services", tint: Theme.color(.accentSecondary))
        }
        .padding(.horizontal, Theme.space(.md))
        .padding(.vertical, Theme.space(.sm))
        .background(
            Theme.color(.bgCard).opacity(0.96),
            in: RoundedRectangle(cornerRadius: Theme.radius(.lg), style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: Theme.radius(.lg), style: .continuous)
                .strokeBorder(Theme.color(.separator), lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.12), radius: 8, y: 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(deviceCount) devices, \(onlineCount) online, \(serviceCount) services")
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.color(.separator))
            .frame(width: 1, height: 24)
    }
}

struct StatBlock: View {
    let count: Int
    let title: String
    var tint: Color = Theme.color(.accentPrimary)

    var body: some View {
        VStack(spacing: 1) {
            Text("\(count)")
                .font(.system(.title3, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(tint)
            Text(title)
                .font(Theme.Typography.tag)
                .foregroundStyle(Theme.color(.textSecondary))
        }
        .frame(maxWidth: .infinity)
    }
}
