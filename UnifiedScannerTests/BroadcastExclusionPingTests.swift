import Foundation
import Testing
@testable import UnifiedScanner

@Suite("BroadcastExclusionPing")
@MainActor
struct BroadcastExclusionPingTests {
    @Test func `Ignores successful ping to broadcast address`() async {
        let store = SnapshotService(
            persistence: EphemeralPersistenceBroadcast(),
            offlineCheckInterval: 0,
            onlineGraceInterval: 180,
            mutationPublisher: DeviceMutationBusPublisher(bus: DeviceMutationBus())
        )
        #expect(store.devices.isEmpty)

        let measurement = PingMeasurement(host: "192.168.1.255", sequence: 0, status: .success(rttMillis: 5.0))
        await store.applyPing(measurement)
        #expect(store.devices.isEmpty)
    }
}

private struct EphemeralPersistenceBroadcast: DevicePersistence {
    func load(key: String) -> [Device] { [] }
    func save(_ devices: [Device], key: String) {}
}
