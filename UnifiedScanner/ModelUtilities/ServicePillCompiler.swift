import Foundation

struct ServicePill: Identifiable, Hashable {
    let id: String
    let label: String
    let type: NetworkService.ServiceType?
    let isOverflow: Bool
    let serviceID: UUID?
    let port: Int?

    init(
        id: String,
        label: String,
        type: NetworkService.ServiceType?,
        isOverflow: Bool,
        serviceID: UUID? = nil,
        port: Int? = nil
    ) {
        self.id = id
        self.label = label
        self.type = type
        self.isOverflow = isOverflow
        self.serviceID = serviceID
        self.port = port
    }
}

enum ServicePillCompiler {
    static func compile(services: [NetworkService], maxVisible: Int? = nil) -> (pills: [ServicePill], overflow: Int) {
        guard !services.isEmpty else { return ([], 0) }
        let limit = normalizedLimit(maxVisible, total: services.count)
        return maxVisible == nil
            ? compileGrouped(services: services, limit: limit)
            : compileIndividual(services: services, limit: limit)
    }

    static func displayLabel(for service: NetworkService) -> String {
        let base = service.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedBase = base.isEmpty ? service.type.rawValue.uppercased() : base
        guard let port = service.port else { return resolvedBase }
        if
            service.isStandardPort || service.type.matchesDefaultPort(port)
            || (service.type.rawValue == "_miio._udp" && port == 54321)
        {
            return resolvedBase
        }
        if resolvedBase.contains(":\(port)") { return resolvedBase }
        return "\(resolvedBase) :\(port)"
    }

    private static func compileGrouped(
        services: [NetworkService],
        limit: Int
    ) -> (pills: [ServicePill], overflow: Int) {
        var grouped: [GroupKey: [NetworkService]] = [:]
        for service in services {
            let key = GroupKey(type: service.type, label: displayLabel(for: service))
            grouped[key, default: []].append(service)
        }

        let entries = grouped.map { key, value in
            Entry(key: key, count: value.count, firstID: value.first?.id, firstPort: value.first?.port)
        }.sorted { lhs, rhs in
            if lhs.key.type.sortIndex == rhs.key.type.sortIndex {
                return lhs.key.label.localizedCaseInsensitiveCompare(rhs.key.label) == .orderedAscending
            }
            return lhs.key.type.sortIndex < rhs.key.type.sortIndex
        }

        var pills = entries.prefix(limit).map { entry in
            let label = entry.count > 1 ? "\(entry.key.label) ×\(entry.count)" : entry.key.label
            return ServicePill(
                id: "\(entry.key.type.rawValue)|\(entry.key.label)",
                label: label,
                type: entry.key.type,
                isOverflow: false,
                serviceID: entry.firstID,
                port: entry.firstPort
            )
        }
        let overflow = max(0, entries.count - limit)
        if overflow > 0 {
            pills.append(ServicePill(id: "overflow-\(overflow)", label: "+\(overflow)", type: nil, isOverflow: true))
        }
        return (pills, overflow)
    }

    private static func compileIndividual(
        services: [NetworkService],
        limit: Int
    ) -> (pills: [ServicePill], overflow: Int) {
        let sorted = services.sorted { lhs, rhs in
            if lhs.type.sortIndex == rhs.type.sortIndex {
                return displayLabel(for: lhs)
                    .localizedCaseInsensitiveCompare(displayLabel(for: rhs)) == .orderedAscending
            }
            return lhs.type.sortIndex < rhs.type.sortIndex
        }

        var pills = sorted.prefix(limit).map { service in
            let label = displayLabel(for: service)
            return ServicePill(
                id: "\(service.type.rawValue)|\(label)|\(service.id)",
                label: label,
                type: service.type,
                isOverflow: false,
                serviceID: service.id,
                port: service.port
            )
        }
        let overflow = max(0, services.count - limit)
        if overflow > 0 {
            pills.append(ServicePill(id: "overflow-\(overflow)", label: "+\(overflow)", type: nil, isOverflow: true))
        }
        return (pills, overflow)
    }

    private static func normalizedLimit(_ maxVisible: Int?, total: Int) -> Int {
        guard let maxVisible, maxVisible >= 0 else { return total }
        return min(maxVisible, total)
    }

    private struct GroupKey: Hashable {
        let type: NetworkService.ServiceType
        let label: String
    }

    private struct Entry {
        let key: GroupKey
        let count: Int
        let firstID: UUID?
        let firstPort: Int?
    }
}

extension NetworkService.ServiceType {
    private static let defaultPorts: [NetworkService.ServiceType: Set<Int>] = [
        .http: [80],
        .https: [443],
        .ssh: [22],
        .dns: [53],
        .dhcp: [67, 68],
        .smb: [139, 445],
        .ftp: [21],
        .vnc: [5900],
        .airplay: [7000],
        .airplayAudio: [7000],
        .homekit: [51826, 51827, 51828],
        .chromecast: [8008, 8009, 8443],
        .spotify: [57621],
        .printer: [515],
        .ipp: [631],
        .telnet: [23]
    ]

    func matchesDefaultPort(_ port: Int) -> Bool {
        Self.defaultPorts[self]?.contains(port) ?? false
    }
}
