import Foundation
import Testing
@testable import UnifiedScanner

@Suite("BonjourResolveService")
struct BonjourResolveServiceTests {
    @Test func `Builds canonical service key`() {
        let service = NetService(domain: "local.", type: "_http._tcp.", name: "example", port: 80)
        let resolver = BonjourResolveService(resolveCooldown: 1.0)
        #expect(resolver.serviceKey(service) == "example._http._tcp.local.")
    }

    @Test func `Enforces resolve cooldown for duplicate services`() {
        let service = NetService(domain: "local.", type: "_http._tcp.", name: "cooldown-test", port: 80)
        let resolver = BonjourResolveService(resolveCooldown: 3600)
        #expect(resolver.shouldResolve(service))
        #expect(!resolver.shouldResolve(service))
    }

    @Test func `Returns empty IP list when service has no addresses`() {
        let service = NetService(domain: "local.", type: "_http._tcp.", name: "empty", port: 80)
        let resolver = BonjourResolveService(resolveCooldown: 1.0)
        #expect(resolver.extractIPs(from: service).isEmpty)
    }
}
