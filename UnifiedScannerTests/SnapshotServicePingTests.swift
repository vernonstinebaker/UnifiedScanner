import Foundation
import Testing
@testable import UnifiedScanner

@Suite("SnapshotServicePing")
@MainActor
struct SnapshotServicePingTests {
    @Test func `Updates RTT and lastSeen on successful ping`() async throws {
        let store = SnapshotService(
            persistenceKey: "test",
            persistence: EphemeralPersistencePing(),
            offlineCheckInterval: 0
        )
        let initial = Device(
            primaryIP: "192.168.1.10",
            ips: ["192.168.1.10"],
            hostname: "test-host",
            discoverySources: [.mdns]
        )
        await store.upsert(initial)

        let before = try #require(store.devices.first { $0.primaryIP == "192.168.1.10" })
        #expect(before.rttMillis == nil)

        await store.applyPing(PingMeasurement(host: "192.168.1.10", sequence: 0, status: .success(rttMillis: 12.5)))
        let after = try #require(store.devices.first { $0.primaryIP == "192.168.1.10" })
        #expect(after.rttMillis == 12.5)
        #expect(after.discoverySources.contains(.ping))
        #expect(after.lastSeen != nil)
    }

    @Test func `Ignores timeout for existing device`() async throws {
        let store = SnapshotService(
            persistenceKey: "test2",
            persistence: EphemeralPersistencePing(),
            offlineCheckInterval: 0
        )
        let initial = Device(
            primaryIP: "192.168.1.11",
            ips: ["192.168.1.11"],
            hostname: "test-host2",
            discoverySources: [.mdns]
        )
        await store.upsert(initial)

        let before = try #require(store.devices.first { $0.primaryIP == "192.168.1.11" })
        await store.applyPing(PingMeasurement(host: "192.168.1.11", sequence: 0, status: .timeout))
        let after = try #require(store.devices.first { $0.primaryIP == "192.168.1.11" })
        #expect(after.rttMillis == nil)
        #expect(after.lastSeen == before.lastSeen)
        #expect(!after.discoverySources.contains(.ping))
    }
}

private struct EphemeralPersistencePing: DevicePersistence {
    func load(key: String) -> [Device] { [] }
    func save(_ devices: [Device], key: String) {}
}
