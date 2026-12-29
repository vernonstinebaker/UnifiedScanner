import Foundation
import Testing
@testable import UnifiedScanner

@Suite("HTTPFingerprintService")
@MainActor
struct HTTPFingerprintServiceTests {
    @Test func `Handles rescan, cooldown, force, empty services, and stop safely`() {
        let bus = DeviceMutationBus()
        defer { bus.resetForTesting() }

        let service = HTTPFingerprintService(mutationBus: bus, cooldown: 10, requestTimeout: 0.1)
        let httpDevice = Device(
            primaryIP: "127.0.0.1",
            ips: ["127.0.0.1"],
            discoverySources: [.mdns],
            services: [NetworkService(
                id: UUID(),
                name: "HTTP",
                type: .http,
                rawType: "_http._tcp",
                port: 80,
                isStandardPort: true
            )]
        )
        let noServices = Device(primaryIP: "127.0.0.1", ips: ["127.0.0.1"], discoverySources: [.mdns])

        service.start()
        service.rescan(devices: [httpDevice, noServices], force: true)
        service.rescan(devices: [httpDevice], force: false)
        service.stop()
        #expect(bus.bufferedCount == 0)
    }
}
