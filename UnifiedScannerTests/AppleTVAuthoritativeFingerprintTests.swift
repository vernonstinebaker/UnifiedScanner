import Foundation
import Testing
@testable import UnifiedScanner

@Suite("AppleTVAuthoritativeFingerprint")
struct AppleTVAuthoritativeFingerprintTests {
    @Test func `Authoritative Apple TV fingerprint beats hostname heuristic`() async {
        var device = Device(
            primaryIP: "192.0.2.222",
            hostname: "Apple-TV.example.local",
            vendor: "Apple",
            discoverySources: [.mdns],
            services: [ServiceDeriver.makeService(fromRaw: "_airplay._tcp", port: 7000)],
            openPorts: [],
            fingerprints: ["model": "AppleTV11,1"]
        )
        device.classification = await ClassificationService.classify(device: device)
        #expect(device.classification?.formFactor == .tv)
        #expect(device.classification?.confidence == .high)
        #expect(device.classification?.reason.contains("authoritative") == true)
        #expect(device.classification?.sources.contains { $0.hasPrefix("fingerprint") } == true)
    }
}
