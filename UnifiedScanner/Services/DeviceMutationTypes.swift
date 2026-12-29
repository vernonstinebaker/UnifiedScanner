import Foundation

/// Mutation event and field-diff types shared between discovery providers and `SnapshotService`.
public enum DeviceField: String, CaseIterable, Sendable {
    case hostname
    case vendor
    case modelHint
    case rttMillis
    case services
    case openPorts
    case discoverySources
    case classification
    case ips
    case primaryIP
    case lastSeen
    case firstSeen
    case macAddress
    case fingerprints
    case isOnlineOverride
    case name
    case autoName
}

public enum MutationSource: Sendable {
    case mdns
    case ping
    case arp
    case portScan
    case httpFingerprint
    case classification
    case persistenceRestore
    case offline
    case manual
}

public struct DeviceChange: Sendable {
    public let before: Device?
    public let after: Device
    public let changed: Set<DeviceField>
    public let source: MutationSource

    public init(before: Device?, after: Device, changed: Set<DeviceField>, source: MutationSource) {
        self.before = before
        self.after = after
        self.changed = changed
        self.source = source
    }
}

public enum DeviceMutation: Sendable {
    case snapshot([Device])
    case change(DeviceChange)
    case ping(PingMeasurement)
}

extension DeviceField {
    static func differences(old: Device, new: Device) -> Set<DeviceField> {
        let checks: [(DeviceField, Bool)] = [
            (.hostname, old.hostname != new.hostname),
            (.vendor, old.vendor != new.vendor),
            (.modelHint, old.modelHint != new.modelHint),
            (.rttMillis, old.rttMillis != new.rttMillis),
            (.services, old.services != new.services),
            (.openPorts, old.openPorts != new.openPorts),
            (.discoverySources, old.discoverySources != new.discoverySources),
            (.classification, old.classification != new.classification),
            (.ips, old.ips != new.ips),
            (.primaryIP, old.primaryIP != new.primaryIP),
            (.lastSeen, old.lastSeen != new.lastSeen),
            (.firstSeen, old.firstSeen != new.firstSeen),
            (.macAddress, old.macAddress != new.macAddress),
            (.fingerprints, old.fingerprints != new.fingerprints),
            (.isOnlineOverride, old.isOnlineOverride != new.isOnlineOverride),
            (.name, old.name != new.name),
            (.autoName, old.autoName != new.autoName)
        ]
        return Set(checks.compactMap { $0.1 ? $0.0 : nil })
    }
}
