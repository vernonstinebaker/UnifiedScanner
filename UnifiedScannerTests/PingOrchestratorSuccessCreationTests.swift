import Foundation
import Testing
@testable import UnifiedScanner

@Suite("PingOrchestratorSuccessCreation")
@MainActor
struct PingOrchestratorSuccessCreationTests {
    @Test func `Successful ping creates a new device with RTT`() async {
        let bus = DeviceMutationBus()
        let store = SnapshotService(
            persistenceKey: "ping-orch-success",
            persistence: EphemeralPersistencePOS(),
            classification: ClassificationService.self,
            offlineCheckInterval: 0,
            mutationPublisher: DeviceMutationBusPublisher(bus: bus)
        )
        #expect(store.devices.isEmpty)

        let orchestrator = PingOrchestrator(pingService: SuccessOnlyPingService(), mutationBus: bus, maxConcurrent: 1)
        await orchestrator.enqueue(
            hosts: ["10.0.0.201"],
            config: PingConfig(host: "placeholder", count: 1, interval: 0.01, timeoutPerPing: 0.05)
        )

        let deadline = Date().addingTimeInterval(2.0)
        while store.devices.isEmpty, Date() < deadline {
            try? await Task.sleep(nanoseconds: 25_000_000)
        }
        #expect(store.devices.contains { $0.primaryIP == "10.0.0.201" && $0.rttMillis == 3.2 })
    }
}

private struct SuccessOnlyPingService: PingService {
    func pingStream(config: PingConfig) async -> AsyncStream<PingMeasurement> {
        AsyncStream { continuation in
            Task {
                continuation.yield(PingMeasurement(host: config.host, sequence: 0, status: .success(rttMillis: 3.2)))
                continuation.finish()
            }
        }
    }
}

private struct EphemeralPersistencePOS: DevicePersistence {
    func load(key: String) -> [Device] { [] }
    func save(_ devices: [Device], key: String) {}
}
