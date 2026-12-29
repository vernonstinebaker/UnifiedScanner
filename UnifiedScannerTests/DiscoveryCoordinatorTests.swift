import Foundation
import Testing
@testable import UnifiedScanner

@Suite("DiscoveryCoordinator")
@MainActor
struct DiscoveryCoordinatorTests {
    @Test func `Stages mDNS before ping and creates device on successful ping`() async throws {
        let bus = DeviceMutationBus()
        let environment = AppEnvironment(deviceMutationBus: bus)
        let store = SnapshotService(
            persistenceKey: "coord-test",
            persistence: MemoryPersistence(),
            classification: ClassificationService.self,
            offlineCheckInterval: 0,
            mutationPublisher: DeviceMutationBusPublisher(bus: environment.deviceMutationBus)
        )
        let providerDevice = Device(
            primaryIP: "192.168.1.10",
            ips: ["192.168.1.10"],
            hostname: "media-box.example.local",
            discoverySources: [.mdns]
        )
        let provider = TestProvider(devices: [providerDevice], perDeviceDelay: 0.02)
        let orchestrator = PingOrchestrator(
            pingService: OneShotMockPingService(rtt: 7.0),
            mutationBus: bus,
            maxConcurrent: 4
        )
        let coordinator = DiscoveryCoordinator(
            store: store,
            pingOrchestrator: orchestrator,
            mutationBus: bus,
            providers: [provider]
        )

        await coordinator.startBonjour()
        await coordinator.startScan(
            pingHosts: ["192.168.1.99"],
            pingConfig: PingConfig(host: "unused", count: 1, interval: 0.05, timeoutPerPing: 0.05),
            mdnsWarmupSeconds: 0.05,
            autoEnumerateIfEmpty: false,
            maxAutoEnumeratedHosts: 0
        )

        let deadline = Date().addingTimeInterval(3.0)
        while store.devices.count < 2, Date() < deadline {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }

        let mdnsDevice = try #require(store.devices.first { $0.primaryIP == "192.168.1.10" })
        let pingDevice = try #require(store.devices.first { $0.primaryIP == "192.168.1.99" })
        #expect(mdnsDevice.discoverySources.contains(.mdns))
        #expect(pingDevice.discoverySources.contains(.ping))
        #expect(pingDevice.rttMillis == 7.0)
    }
}

private struct MemoryPersistence: DevicePersistence {
    func load(key: String) -> [Device] { [] }
    func save(_ devices: [Device], key: String) {}
}

private final class TestProvider: DiscoveryProvider {
    let name = "test-mdns"
    private let devices: [Device]
    private let perDeviceDelay: TimeInterval
    private let state = CancelState()

    private actor CancelState {
        var cancelled = false
        func cancel() { cancelled = true }
    }

    init(devices: [Device], perDeviceDelay: TimeInterval) {
        self.devices = devices
        self.perDeviceDelay = perDeviceDelay
    }

    func start(mutationBus: DeviceMutationBus) -> AsyncStream<DeviceMutation> {
        _ = mutationBus
        return AsyncStream { continuation in
            Task {
                for device in devices {
                    if await state.cancelled || Task.isCancelled { break }
                    let change = DeviceChange(
                        before: nil,
                        after: device,
                        changed: Set(DeviceField.allCases),
                        source: .mdns
                    )
                    continuation.yield(.change(change))
                    try? await Task.sleep(nanoseconds: UInt64(perDeviceDelay * 1_000_000_000))
                }
                continuation.finish()
            }
        }
    }

    func stop() {
        Task { await state.cancel() }
    }
}

private struct OneShotMockPingService: PingService {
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
