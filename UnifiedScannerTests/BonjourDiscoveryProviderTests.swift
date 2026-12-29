import Foundation
import Testing
@testable import UnifiedScanner

@Suite("BonjourDiscoveryProvider")
struct BonjourDiscoveryProviderTests {
    @Test func `Emits simulated Bonjour services as device mutations`() async {
        let sims: [BonjourDiscoveryProvider.SimulatedService] = [
            .init(type: "_ssh._tcp", name: "node-a", port: 22, hostname: "node-a.example.local", ip: "192.0.2.20"),
            .init(
                type: "_rfb._tcp",
                name: "desktop-b",
                port: 5900,
                hostname: "desktop-b.example.local",
                ip: "192.0.2.30"
            )
        ]
        let provider = BonjourDiscoveryProvider(simulated: sims)
        let bus = await MainActor.run { DeviceMutationBus() }
        let stream = provider.start(mutationBus: bus)

        var collected: [DeviceChange] = []
        for await mutation in stream {
            if case let .change(change) = mutation {
                collected.append(change)
            }
        }

        let devices = collected.map(\.after).sorted { ($0.hostname ?? "") < ($1.hostname ?? "") }
        #expect(devices.count == 2)
        #expect(devices[0].hostname == "desktop-b.example.local")
        #expect(devices[0].services.first?.type == .vnc)
        #expect(devices[1].hostname == "node-a.example.local")
        #expect(devices[1].services.first?.type == .ssh)
        provider.stop()
    }
}
