import Foundation

public struct DeviceSnapshotExport: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let deviceCount: Int
    public let devices: [Device]

    public init(schemaVersion: Int = 1, exportedAt: Date, devices: [Device]) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        deviceCount = devices.count
        self.devices = devices
    }
}

public enum DeviceSnapshotExporter {
    public static func encodeJSON(devices: [Device], exportedAt: Date = Date()) throws -> Data {
        let sorted = DeviceQuery.filter(devices, searchText: "", filter: .all, sort: .ipAddress)
        let payload = DeviceSnapshotExport(exportedAt: exportedAt, devices: sorted)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(payload)
    }
}
