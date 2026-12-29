import Foundation
import Testing
@testable import UnifiedScanner

@Suite("DeviceSnapshotExporter")
struct DeviceSnapshotExporterTests {
    @Test func `Encodes deterministic sorted ISO-8601 JSON snapshot`() throws {
        let referenceDate = Date(timeIntervalSince1970: 1_767_000_000)
        let devices = DemoFixtures.devices(referenceDate: referenceDate)

        let data = try DeviceSnapshotExporter.encodeJSON(devices: devices, exportedAt: referenceDate)
        let jsonString = try #require(String(data: data, encoding: .utf8))
        #expect(jsonString.contains("\"schemaVersion\" : 1"))
        #expect(jsonString.contains("\"deviceCount\" : \(devices.count)"))

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let payload = try decoder.decode(DeviceSnapshotExport.self, from: data)
        #expect(payload.schemaVersion == 1)
        #expect(payload.deviceCount == devices.count)
        #expect(payload.devices.count == devices.count)
        #expect(payload.devices.first?.primaryIP == devices.first?.primaryIP)
    }

    @Test func `Exports empty snapshot cleanly`() throws {
        let data = try DeviceSnapshotExporter.encodeJSON(devices: [], exportedAt: Date(timeIntervalSince1970: 0))
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let payload = try decoder.decode(DeviceSnapshotExport.self, from: data)
        #expect(payload.deviceCount == 0)
        #expect(payload.devices.isEmpty)
    }
}
