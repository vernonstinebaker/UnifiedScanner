import SwiftUI

struct DeviceRowView: View {
    let device: Device
    var isSelected = false

    private var discoverySources: [DiscoverySource] {
        device.discoverySources
            .filter { $0 != .unknown }
            .sorted(by: discoveryOrder)
    }

    private var primaryTitle: String {
        DeviceQuery.displayName(for: device)
    }

    var body: some View {
        HStack(alignment: .top, spacing: Theme.space(.md)) {
            deviceIcon
            VStack(alignment: .leading, spacing: Theme.space(.xs)) {
                headerRow
                metaRow
                if !device.displayServices.isEmpty {
                    ServiceTagsView(services: device.displayServices, device: device, maxVisible: 3)
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 4)
            indicatorColumn
        }
        .padding(Theme.space(.md))
        .cardStyle(cornerRadius: Theme.radius(.lg), isSelected: isSelected)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(voiceOverLabel)
    }

    private var deviceIcon: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Theme.radius(.md), style: .continuous)
                .fill(Theme.color(.bgElevated))
                .frame(width: 44, height: 44)
            Image(systemName: DeviceIconResolver.iconName(for: device))
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(device.isOnline ? Theme.color(.accentPrimary) : Theme.color(.textTertiary))
        }
        .accessibilityHidden(true)
    }

    private var headerRow: some View {
        HStack(spacing: Theme.space(.xs)) {
            Text(primaryTitle)
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.color(.textPrimary))
                .lineLimit(1)
            Spacer(minLength: 0)
        }
    }

    private var metaRow: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: Theme.space(.sm)) {
                if let ip = device.bestDisplayIP {
                    Text(ip)
                        .font(Theme.Typography.mono)
                        .monospacedDigit()
                        .foregroundStyle(Theme.color(.accentPrimary))
                        .lineLimit(1)
                }
                if let rtt = device.rttMillis {
                    Text("\(rtt, format: .number.precision(.fractionLength(1))) ms")
                        .font(Theme.Typography.monoSmall)
                        .monospacedDigit()
                        .foregroundStyle(Theme.color(.textTertiary))
                        .lineLimit(1)
                }
            }
            HStack(spacing: Theme.space(.sm)) {
                if let vendor = device.vendor, !vendor.isEmpty {
                    Text(vendor)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.color(.textSecondary))
                        .lineLimit(1)
                }
                if let host = device.hostname, !host.isEmpty, host != primaryTitle {
                    Text(host)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.color(.textTertiary))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
        }
    }

    private var indicatorColumn: some View {
        VStack(alignment: .trailing, spacing: Theme.space(.sm)) {
            Circle()
                .fill(device.isOnline ? Theme.color(.statusOnline) : Theme.color(.statusOffline))
                .frame(width: 9, height: 9)
                .shadow(
                    color: device.isOnline ? Theme.color(.statusOnline).opacity(0.45) : .clear,
                    radius: 3
                )
                .accessibilityLabel(device.isOnline ? "Online" : "Offline")

            if let source = discoverySources.first {
                let style = Theme.discoveryStyle(for: source)
                Text(style.title)
                    .font(Theme.Typography.tag)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(style.color.opacity(0.14), in: Capsule())
                    .foregroundStyle(style.color)
            }
        }
    }

    private var voiceOverLabel: String {
        var parts: [String] = [primaryTitle]
        if let formFactor = device.classification?.formFactor {
            parts.append(formFactor.rawValue)
        }
        if let vendor = device.vendor { parts.append(vendor) }
        if let ip = device.bestDisplayIP { parts.append("IP \(ip)") }
        parts.append(device.isOnline ? "online" : "offline")
        if let rtt = device.rttMillis {
            parts.append(String(format: "%.1f milliseconds", rtt))
        }
        let serviceCount = device.displayServices.count
        if serviceCount > 0 {
            parts.append("\(serviceCount) \(serviceCount == 1 ? "service" : "services")")
        }
        return parts.joined(separator: ", ")
    }

    private func discoveryOrder(_ lhs: DiscoverySource, _ rhs: DiscoverySource) -> Bool {
        let ranking: [DiscoverySource] = [
            .arp,
            .ping,
            .mdns,
            .ssdp,
            .portScan,
            .httpProbe,
            .reverseDNS,
            .manual,
            .unknown
        ]
        let li = ranking.firstIndex(of: lhs) ?? ranking.count
        let ri = ranking.firstIndex(of: rhs) ?? ranking.count
        if li == ri { return lhs.rawValue < rhs.rawValue }
        return li < ri
    }
}
