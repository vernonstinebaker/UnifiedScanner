import Foundation
import Testing
@testable import UnifiedScanner

@Suite("PingOrchestrator")
struct PingOrchestratorTests {
    @Test func `Mock ping service yields expected measurement`() async {
        let stream = await MockPingService().pingStream(config: PingConfig(host: "10.0.0.99"))
        var measurements: [PingMeasurement] = []
        for await measurement in stream {
            measurements.append(measurement)
        }
        #expect(measurements.count == 1)
        #expect(measurements.first?.host == "10.0.0.99")
        #expect(measurements.first?.status == .success(rttMillis: 5.0))
    }

    @Test func `Enqueue updates existing store devices with RTT`() async throws {
        let bus = await MainActor.run { DeviceMutationBus() }
        let store = await MainActor.run {
            SnapshotService(
                persistenceKey: "ping-orch",
                persistence: EphemeralPersistencePO(),
                classification: ClassificationService.self,
                offlineCheckInterval: 0,
                mutationPublisher: DeviceMutationBusPublisher(bus: bus)
            )
        }
        await store.upsert(Device(
            primaryIP: "192.168.1.200",
            ips: ["192.168.1.200"],
            hostname: "h1",
            discoverySources: [.mdns]
        ))
        await store.upsert(Device(
            primaryIP: "192.168.1.201",
            ips: ["192.168.1.201"],
            hostname: "h2",
            discoverySources: [.mdns]
        ))

        let orchestrator = PingOrchestrator(pingService: MockPingService(), mutationBus: bus, maxConcurrent: 2)
        await orchestrator.enqueue(hosts: ["192.168.1.200", "192.168.1.201"], config: PingConfig(host: "placeholder"))

        let deadline = Date().addingTimeInterval(2.0)
        while Date() < deadline {
            let ready = await MainActor.run {
                store.devices.filter { $0.rttMillis != nil }.count >= 2
            }
            if ready { break }
            try? await Task.sleep(nanoseconds: 25_000_000)
        }

        let devices = await MainActor.run { store.devices }
        let d1 = try #require(devices.first { $0.primaryIP == "192.168.1.200" })
        let d2 = try #require(devices.first { $0.primaryIP == "192.168.1.201" })
        #expect(d1.rttMillis == 5.0)
        #expect(d2.rttMillis == 5.0)
    }
}

private struct MockPingService: PingService {
    func pingStream(config: PingConfig) async -> AsyncStream<PingMeasurement> {
        AsyncStream { continuation in
            Task {
                continuation.yield(PingMeasurement(host: config.host, sequence: 0, status: .success(rttMillis: 5.0)))
                continuation.finish()
            }
        }
    }
}

private struct EphemeralPersistencePO: DevicePersistence {
    func load(key: String) -> [Device] { [] }
    func save(_ devices: [Device], key: String) {}
}
