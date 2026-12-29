import Foundation
import Testing
@testable import UnifiedScanner

@Suite("AutoEnumeration")
@MainActor
struct AutoEnumerationTests {
    @Test func `Uses host enumerator when ping hosts are empty`() async {
        let testBus = DeviceMutationBus()
        let store = SnapshotService(
            persistenceKey: "auto-enum",
            persistence: MemoryPersistenceAE(),
            classification: ClassificationService.self,
            offlineCheckInterval: 0,
            mutationPublisher: DeviceMutationBusPublisher(bus: testBus)
        )
        let mockEnumerator = MockEnumerator(hosts: ["192.168.1.200", "192.168.1.201"])
        let mockPingService = OneShotMockPingServiceAE(rtt: 3.3)
        let orchestrator = PingOrchestrator(pingService: mockPingService, mutationBus: testBus, maxConcurrent: 4)
        let coordinator = DiscoveryCoordinator(
            store: store,
            pingOrchestrator: orchestrator,
            mutationBus: testBus,
            providers: [],
            hostEnumerator: mockEnumerator
        )

        await coordinator.startScan(
            pingHosts: [],
            pingConfig: PingConfig(host: "placeholder", count: 1, interval: 0.05, timeoutPerPing: 0.05),
            mdnsWarmupSeconds: 0.001,
            autoEnumerateIfEmpty: true,
            maxAutoEnumeratedHosts: 10
        )

        let deadline = Date().addingTimeInterval(3.0)
        while store.devices.count < 2, Date() < deadline {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }

        let ips = Set(store.devices.compactMap(\.primaryIP))
        #expect(ips.contains("192.168.1.200"))
        #expect(ips.contains("192.168.1.201"))
        #expect(store.devices.allSatisfy { $0.discoverySources.contains(.ping) })
    }
}

private struct MockEnumerator: HostEnumerator {
    let hosts: [String]
    func enumerate(maxHosts: Int?) -> [String] { hosts }
}

private struct MemoryPersistenceAE: DevicePersistence {
    func load(key: String) -> [Device] { [] }
    func save(_ devices: [Device], key: String) {}
}

private struct OneShotMockPingServiceAE: PingService {
    let rtt: Double
    func pingStream(config: PingConfig) async -> AsyncStream<PingMeasurement> {
        AsyncStream { continuation in
            Task {
                continuation.yield(PingMeasurement(host: config.host, sequence: 0, status: .success(rttMillis: rtt)))
                continuation.finish()
            }
        }
    }
}
