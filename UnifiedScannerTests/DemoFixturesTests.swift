import Foundation
import Testing
@testable import UnifiedScanner

@Suite("DemoFixtures")
struct DemoFixturesTests {
    @Test func `Uses only RFC-5737 documentation IPs and locally administered MACs`() {
        let devices = DemoFixtures.devices()
        #expect(devices.count >= 8)
        #expect(Set(devices.map(\.id)).count == devices.count)
        #expect(devices.contains(where: { $0.isOnline }))
        #expect(devices.contains(where: { !$0.isOnline }))

        for device in devices {
            if let ip = device.primaryIP {
                #expect(ip.hasPrefix("192.0.2.") || ip.hasPrefix("198.51.100.") || ip.hasPrefix("203.0.113."))
            }
            if let mac = device.macAddress {
                #expect(mac.hasPrefix("02:00:00:"))
            }
            let host = (device.hostname ?? "").lowercased()
            #expect(host.hasSuffix(".example.local"))
            #expect(!host.contains(".ts.net"))
        }
    }

    @Test func `Parses demo launch flags accurately`() {
        #expect(LaunchMode.from(environment: ["UNIFIEDSCANNER_DEMO_FIXTURES": "1"], arguments: []) == .demoFixtures)
        #expect(LaunchMode.from(environment: [:], arguments: ["--demo-fixtures"]) == .demoFixtures)
        #expect(LaunchMode.from(environment: ["UNIFIEDSCANNER_EMPTY_STATE": "1"], arguments: []) == .emptyState)
        #expect(LaunchMode.from(environment: ["UNIFIEDSCANNER_OFFLINE_ERROR": "1"], arguments: []) == .offlineError)
        #expect(LaunchMode
            .from(environment: ["UNIFIEDSCANNER_DISABLE_NETWORK_DISCOVERY": "1"], arguments: []) == .disabledDiscovery)
        #expect(LaunchMode.from(environment: [:], arguments: []) == .live)
    }
}
