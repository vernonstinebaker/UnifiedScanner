import Foundation

public enum DeviceFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case online
    case offline
    case apple
    case network
    case media
    case servers
    case iot

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .all: "All"
        case .online: "Online"
        case .offline: "Offline"
        case .apple: "Apple"
        case .network: "Network"
        case .media: "Media"
        case .servers: "Servers"
        case .iot: "IoT"
        }
    }

    public func matches(_ device: Device) -> Bool {
        switch self {
        case .all:
            true
        case .online:
            device.isOnline
        case .offline:
            !device.isOnline
        case .apple:
            isAppleDevice(device)
        case .network:
            isNetworkDevice(device)
        case .media:
            isMediaDevice(device)
        case .servers:
            isServerDevice(device)
        case .iot:
            isIoTDevice(device)
        }
    }

    private func isAppleDevice(_ device: Device) -> Bool {
        if let vendor = device.vendor?.lowercased(), vendor.contains("apple") {
            return true
        }
        if
            let model = device.modelHint?.lowercased(),
            model.contains("apple") || model.hasPrefix("mac") || model.hasPrefix("iphone") || model.hasPrefix("ipad")
        {
            return true
        }
        return false
    }

    private func isNetworkDevice(_ device: Device) -> Bool {
        device.classification?.formFactor == .router || device.classification?.formFactor == .hub
    }

    private func isMediaDevice(_ device: Device) -> Bool {
        let form = device.classification?.formFactor
        if form == .tv || form == .speaker { return true }
        return device.displayServices.contains {
            $0.type == .airplay || $0.type == .airplayAudio || $0.type == .chromecast || $0.type == .spotify
        }
    }

    private func isServerDevice(_ device: Device) -> Bool {
        device.classification?.formFactor == .server || device.displayServices.contains { $0.type == .smb }
    }

    private func isIoTDevice(_ device: Device) -> Bool {
        let form = device.classification?.formFactor
        return form == .iot || form == .accessory || form == .camera
    }
}

public enum DeviceSortOrder: String, CaseIterable, Identifiable, Sendable {
    case ipAddress
    case name
    case lastSeen
    case latency

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .ipAddress: "IP Address"
        case .name: "Name"
        case .lastSeen: "Last Seen"
        case .latency: "Latency"
        }
    }
}

public enum DeviceQuery {
    public static func filter(
        _ devices: [Device],
        searchText: String,
        filter: DeviceFilter,
        sort: DeviceSortOrder
    ) -> [Device] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = devices.filter { device in
            guard filter.matches(device) else { return false }
            guard !query.isEmpty else { return true }
            return matchesSearch(device, query: query)
        }
        return filtered.sorted { compare($0, $1, by: sort) }
    }

    public static func displayName(for device: Device) -> String {
        device.name ?? device.autoName ?? device.hostname ?? device.bestDisplayIP ?? device.id
    }

    public static func compareIPs(_ lhs: String, _ rhs: String) -> Bool {
        let lhsParts = lhs.split(separator: ".").compactMap { Int($0) }
        let rhsParts = rhs.split(separator: ".").compactMap { Int($0) }
        if lhsParts.count == 4, rhsParts.count == 4 {
            for (lPart, rPart) in zip(lhsParts, rhsParts) where lPart != rPart {
                return lPart < rPart
            }
            return false
        }
        return lhs < rhs
    }

    private static func matchesSearch(_ device: Device, query: String) -> Bool {
        var fields: [String] = [
            device.id,
            device.name ?? "",
            device.autoName ?? "",
            device.hostname ?? "",
            device.primaryIP ?? "",
            device.macAddress ?? "",
            device.vendor ?? "",
            device.modelHint ?? "",
            device.classification?.rawType ?? "",
            device.classification?.formFactor?.rawValue ?? "",
            device.classification?.reason ?? ""
        ]
        fields.append(contentsOf: device.ips)
        fields.append(contentsOf: device.displayServices.map(\.name))
        fields.append(contentsOf: device.displayServices.compactMap(\.rawType))
        fields.append(contentsOf: device.openPorts.map { "\($0.number)" })
        fields.append(contentsOf: device.openPorts.map(\.serviceName))
        if let fingerprints = device.fingerprints {
            fields.append(contentsOf: fingerprints.keys)
            fields.append(contentsOf: fingerprints.values)
        }
        return fields.contains { $0.lowercased().contains(query) }
    }

    private static func compare(_ lhs: Device, _ rhs: Device, by sort: DeviceSortOrder) -> Bool {
        switch sort {
        case .ipAddress:
            compareByIP(lhs, rhs)
        case .name:
            compareByName(lhs, rhs)
        case .lastSeen:
            compareByLastSeen(lhs, rhs)
        case .latency:
            compareByLatency(lhs, rhs)
        }
    }

    private static func compareByIP(_ lhs: Device, _ rhs: Device) -> Bool {
        let lhsIP = lhs.bestDisplayIP ?? lhs.primaryIP ?? "255.255.255.255"
        let rhsIP = rhs.bestDisplayIP ?? rhs.primaryIP ?? "255.255.255.255"
        if lhsIP == rhsIP { return lhs.id < rhs.id }
        return compareIPs(lhsIP, rhsIP)
    }

    private static func compareByName(_ lhs: Device, _ rhs: Device) -> Bool {
        let cmp = displayName(for: lhs).localizedCaseInsensitiveCompare(displayName(for: rhs))
        if cmp == .orderedSame { return compareByIP(lhs, rhs) }
        return cmp == .orderedAscending
    }

    private static func compareByLastSeen(_ lhs: Device, _ rhs: Device) -> Bool {
        let lDate = lhs.lastSeen ?? .distantPast
        let rDate = rhs.lastSeen ?? .distantPast
        if lDate == rDate { return compareByIP(lhs, rhs) }
        return lDate > rDate
    }

    private static func compareByLatency(_ lhs: Device, _ rhs: Device) -> Bool {
        let lRTT = lhs.rttMillis ?? .infinity
        let rRTT = rhs.rttMillis ?? .infinity
        if lRTT == rRTT { return compareByIP(lhs, rhs) }
        return lRTT < rRTT
    }
}
