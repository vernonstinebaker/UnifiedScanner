import Foundation
import Testing
@testable import UnifiedScanner

@Suite("PingOrchestratorTimeout")
@MainActor
struct PingOrchestratorTimeoutTests {
    @Test func `Timeout never creates a device`() async {
        let bus = DeviceMutationBus()
        let store = SnapshotService(
            persistenceKey: "ping-orch-timeout",
            persistence: EphemeralPersistencePOT(),
            classification: ClassificationService.self,
            offlineCheckInterval: 0,
            mutationPublisher: DeviceMutationBusPublisher(bus: bus)
        )
        #expect(store.devices.isEmpty)

        let orchestrator = PingOrchestrator(pingService: TimeoutOnlyPingService(), mutationBus: bus, maxConcurrent: 1)
        await orchestrator.enqueue(
            hosts: ["10.0.0.200"],
            config: PingConfig(host: "placeholder", count: 1, interval: 0.01, timeoutPerPing: 0.01)
        )
        try? await Task.sleep(nanoseconds: 150_000_000)
        #expect(!store.devices.contains { $0.primaryIP == "10.0.0.200" })
    }
}

private struct TimeoutOnlyPingService: PingService {
    func pingStream(config: PingConfig) async -> AsyncStream<PingMeasurement> {
        AsyncStream { continuation in
            Task {
                continuation.yield(PingMeasurement(host: config.host, sequence: 0, status: .timeout))
                continuation.finish()
            }
        }
    }
}

private struct EphemeralPersistencePOT: DevicePersistence {
    func load(key: String) -> [Device] { [] }
    func save(_ devices: [Device], key: String) {}
}
