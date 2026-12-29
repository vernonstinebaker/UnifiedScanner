import SwiftUI

extension UnifiedDeviceDetail {
    var allIPs: [String] {
        var result: [String] = []
        if let primary = device.primaryIP { result.append(primary) }
        result.append(contentsOf: device.ips.filter { $0 != device.primaryIP }.sorted())
        return result
    }

    var discoverySources: [DiscoverySource] {
        device.discoverySources
            .filter { $0 != .unknown }
            .sorted { lhs, rhs in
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
                return li == ri ? lhs.rawValue < rhs.rawValue : li < ri
            }
    }

    var header: some View {
        HStack(alignment: .top, spacing: Theme.space(.lg)) {
            ZStack {
                RoundedRectangle(cornerRadius: Theme.radius(.xl), style: .continuous)
                    .fill(Theme.color(.bgElevated))
                    .frame(width: 72, height: 72)
                Image(systemName: DeviceIconResolver.iconName(for: device))
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(device.isOnline ? Theme.color(.accentPrimary) : Theme.color(.textTertiary))
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(primaryTitle)
                        .font(Theme.Typography.title)
                        .foregroundStyle(Theme.color(.textPrimary))
                        .textSelection(.enabled)
                    if onRename != nil {
                        Button {
                            draftName = device.name ?? ""
                            isPresentingRename = true
                        } label: {
                            Image(systemName: "pencil").font(.caption).foregroundStyle(Theme.color(.textSecondary))
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Rename device")
                        .help("Rename device")
                    }
                }
                if let vendor = device.vendor, !vendor.isEmpty {
                    let parts = [vendor, device.modelHint, device.classification?.formFactor?.rawValue.capitalized]
                        .compactMap(\.self)
                        .filter { !$0.isEmpty }
                    Text(parts.joined(separator: " · "))
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.color(.textSecondary))
                }
                if let host = device.hostname, !host.isEmpty {
                    Text(host)
                        .font(Theme.Typography.mono)
                        .foregroundStyle(Theme.color(.textTertiary))
                        .textSelection(.enabled)
                }
                if let classification = device.classification {
                    ConfidenceLevelView(confidence: classification.confidence).padding(.top, 4)
                }
            }
            Spacer(minLength: 8)
            statusBadge
        }
        .cardStyle(cornerRadius: Theme.radius(.xl))
    }

    private var statusBadge: some View {
        let color = device.isOnline ? Theme.color(.statusOnline) : Theme.color(.statusOffline)
        return HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(device.isOnline ? "Online" : "Offline")
                .font(Theme.Typography.tag)
                .foregroundStyle(device.isOnline ? Theme.color(.statusOnline) : Theme.color(.textSecondary))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(0.12), in: Capsule())
    }

    var overviewSection: some View {
        VStack(alignment: .leading, spacing: Theme.space(.sm)) {
            sectionTitle("Overview")
            infoRow("Device ID", device.id, monospaced: true, copyable: true)
            infoRow("Vendor", device.vendor)
            infoRow("Model Hint", device.modelHint)
            if let classification = device.classification {
                infoRow("Type", classification.formFactor?.rawValue.capitalized)
                infoRow("Confidence", classification.confidence.rawValue.capitalized)
                if !classification.reason.isEmpty { infoRow("Reason", classification.reason) }
            }
            infoRow("First Seen", formatted(device.firstSeen))
            infoRow("Last Seen", formatted(device.lastSeen))
        }
        .cardStyle()
    }

    var networkSection: some View {
        VStack(alignment: .leading, spacing: Theme.space(.sm)) {
            sectionTitle("Network")
            infoRow("Primary IP", device.primaryIP, monospaced: true, copyable: true)
            let secondary = Array(allIPs.dropFirst())
            if !secondary.isEmpty {
                HStack(alignment: .top, spacing: Theme.space(.md)) {
                    Text("Other IPs")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.color(.textTertiary))
                        .frame(width: 112, alignment: .leading)
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(secondary, id: \.self) { addr in copyableValue(addr, monospaced: true) }
                    }
                }
            }
            infoRow("Hostname", device.hostname, monospaced: true, copyable: true)
            infoRow("MAC Address", device.macAddress, monospaced: true, copyable: true)
            if let rtt = device.rttMillis {
                infoRow("Latency (RTT)", String(format: "%.1f ms", rtt), monospaced: true)
            }
        }
        .cardStyle()
    }

    var discoverySection: some View {
        VStack(alignment: .leading, spacing: Theme.space(.sm)) {
            sectionTitle("Discovery Sources")
            DiscoveryPillsView(sources: discoverySources)
        }
        .cardStyle()
    }

    var servicesSection: some View {
        VStack(alignment: .leading, spacing: Theme.space(.sm)) {
            sectionTitle("Services")
            ServiceTagsView(services: device.displayServices, device: device) { showFeedback($0) }
        }
        .cardStyle()
    }

    var portsSection: some View {
        VStack(alignment: .leading, spacing: Theme.space(.sm)) {
            sectionTitle("Open Ports")
            VStack(spacing: Theme.space(.xs)) {
                ForEach(device.openPorts) { port in portRow(port) }
            }
        }
        .cardStyle()
    }

    func fingerprintSection(_ fingerprints: [String: String]) -> some View {
        VStack(alignment: .leading, spacing: Theme.space(.sm)) {
            sectionTitle("Fingerprints")
            ForEach(fingerprints.keys.sorted(), id: \.self) { key in
                HStack(alignment: .top, spacing: Theme.space(.md)) {
                    Text(key)
                        .font(Theme.Typography.monoSmall)
                        .foregroundStyle(Theme.color(.textTertiary))
                        .frame(width: 150, alignment: .leading)
                    Text(fingerprints[key] ?? "")
                        .font(Theme.Typography.mono)
                        .foregroundStyle(Theme.color(.textPrimary))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .cardStyle()
    }

    private func portRow(_ port: Port) -> some View {
        HStack(spacing: Theme.space(.md)) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(port.number)/\(port.transport)")
                    .font(Theme.Typography.mono)
                    .monospacedDigit()
                    .foregroundStyle(Theme.color(.textPrimary))
                Text(port.serviceName.isEmpty ? "Unknown" : port.serviceName)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.color(.textSecondary))
            }
            Spacer()
            portStatusButton(for: port)
        }
        .padding(.horizontal, Theme.space(.md))
        .padding(.vertical, Theme.space(.sm))
        .background(Theme.color(.bgElevated), in: RoundedRectangle(cornerRadius: Theme.radius(.md), style: .continuous))
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 10, weight: .bold))
            .tracking(0.6)
            .foregroundStyle(Theme.color(.textTertiary))
            .padding(.bottom, 2)
    }

    @ViewBuilder
    private func infoRow(
        _ label: String,
        _ value: String?,
        monospaced: Bool = false,
        copyable: Bool = false
    ) -> some View {
        if let value, !value.isEmpty {
            HStack(alignment: .top, spacing: Theme.space(.md)) {
                Text(label)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.color(.textTertiary))
                    .frame(width: 112, alignment: .leading)
                if copyable {
                    copyableValue(value, monospaced: monospaced)
                } else {
                    Text(value)
                        .font(monospaced ? Theme.Typography.mono : Theme.Typography.body)
                        .monospacedDigit()
                        .foregroundStyle(Theme.color(.textPrimary))
                        .textSelection(.enabled)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func copyableValue(_ value: String, monospaced: Bool) -> some View {
        HStack(spacing: 6) {
            Text(value)
                .font(monospaced ? Theme.Typography.mono : Theme.Typography.body)
                .monospacedDigit()
                .foregroundStyle(Theme.color(.textPrimary))
                .textSelection(.enabled)
            Button {
                PlatformClipboard.copy(value)
                showFeedback("Copied \(value)")
            } label: {
                Image(systemName: "doc.on.doc").font(.caption2).foregroundStyle(Theme.color(.textSecondary))
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Copy \(value)")
            .help("Copy \(value)")
        }
    }

    @ViewBuilder
    private func portStatusButton(for port: Port) -> some View {
        let color = portStatusColor(port.status)
        let badge = Text(port.status.rawValue.uppercased())
            .font(Theme.Typography.tag)
            .padding(.horizontal, Theme.space(.sm))
            .padding(.vertical, Theme.space(.xs))
            .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: Theme.radius(.sm), style: .continuous))
            .foregroundStyle(color)
        if let interaction = viewModel.interaction(for: port) {
            Button {
                switch interaction.action {
                case let .openURL(url): openURL(url)
                case let .copy(value): PlatformClipboard.copy(value)
                    showFeedback("Copied \(value)")
                }
            } label: { badge }
                .buttonStyle(.plain)
                .accessibilityLabel(interaction.accessibilityLabel)
        } else {
            badge
        }
    }

    private func portStatusColor(_ status: Port.Status) -> Color {
        switch status {
        case .open: Theme.color(.statusOnline)
        case .closed: Theme.color(.textTertiary)
        case .filtered: Theme.color(.accentWarn)
        }
    }

    private func formatted(_ date: Date?) -> String? {
        date?.formatted(date: .abbreviated, time: .shortened)
    }
}
