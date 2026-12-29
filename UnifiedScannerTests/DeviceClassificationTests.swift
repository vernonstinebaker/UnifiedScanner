import Foundation
import Testing
@testable import UnifiedScanner

@Suite("DeviceClassification")
struct DeviceClassificationTests {
    private let oui = MockOUILookup()

    @Test func `Classifies Apple TV with high confidence`() async {
        var device = Device.mockAppleTV
        device.classification = await ClassificationService.classify(device: device)
        #expect(device.classification?.formFactor == .tv)
        #expect(device.classification?.confidence == .high)
    }

    @Test func `Classifies network printer`() async {
        var device = Device.mockPrinter
        device.classification = await ClassificationService.classify(device: device)
        #expect(device.classification?.formFactor == .printer)
        #expect(device.classification?.confidence == .high || device.classification?.confidence == .medium)
    }

    @Test func `Classifies router`() async {
        var device = Device.mockRouter
        device.classification = await ClassificationService.classify(device: device)
        #expect(device.classification?.formFactor == .router)
    }

    @Test func `Classifies SSH-only device with low confidence`() async {
        var device = Device(
            primaryIP: "192.0.2.90",
            services: [ServiceDeriver.makeService(fromRaw: "_ssh._tcp", port: 22)]
        )
        device.classification = await ClassificationService.classify(device: device)
        #expect(device.classification?.formFactor == .server)
        #expect(device.classification?.confidence == .low)
    }

    @Test func `Distinguishes Mac from AirPlay TV target`() async {
        var mac = Device.mockMac
        mac.classification = await ClassificationService.classify(device: mac)
        #expect(mac.classification?.formFactor == .computer)
        mac.services = mac.services.filter { $0.type != .airplay }
        mac.classification = await ClassificationService.classify(device: mac)
        #expect(mac.classification?.formFactor != .tv)
    }

    @Test func `Elevates Apple TV and HomePod confidence via model fingerprints`() async {
        var tv = Device(
            primaryIP: "192.0.2.150",
            hostname: "living-room.example.local",
            vendor: "Apple",
            discoverySources: [.mdns],
            services: [ServiceDeriver.makeService(fromRaw: "_airplay._tcp", port: 7000)],
            fingerprints: ["md": "AppleTV6,2"]
        )
        tv.classification = await ClassificationService.classify(device: tv)
        #expect(tv.classification?.formFactor == .tv)
        #expect(tv.classification?.confidence == .high)

        var homePod = Device(
            primaryIP: "192.0.2.151",
            hostname: "kitchen-speaker",
            vendor: "Apple",
            discoverySources: [.mdns],
            services: [ServiceDeriver.makeService(fromRaw: "_raop._tcp", port: 7000)],
            fingerprints: ["md": "HomePod", "model": "AudioAccessory5,1"]
        )
        homePod.classification = await ClassificationService.classify(device: homePod)
        #expect(homePod.classification?.formFactor == .speaker)
        #expect(homePod.classification?.confidence == .high)
    }

    @Test func `Uses OUI lookup for Apple HomePod heuristic without fingerprint`() async {
        var device = Device(
            primaryIP: "192.0.2.152",
            hostname: "homepod-kitchen",
            macAddress: "AA:BB:CC:DD:EE:FF",
            discoverySources: [.mdns],
            services: [ServiceDeriver.makeService(fromRaw: "_raop._tcp", port: 7000)]
        )
        device.classification = await ClassificationService.classify(device: device, ouiLookup: oui)
        #expect(device.classification?.formFactor == .speaker)
        #expect(device.classification?.confidence == .medium)
        #expect(device.classification?.reason == "AirPlay Audio only + Apple vendor")
    }

    @Test func `Classifies HTTP fingerprints for routers and NAS appliances`() async {
        struct FingerprintCase {
            let fingerprints: [String: String]
            let formFactor: DeviceFormFactor
            let confidence: ClassificationConfidence
        }
        let cases: [FingerprintCase] = [
            .init(
                fingerprints: ["http.realm": "TP-LINK Wireless N Router WR841N"],
                formFactor: .router,
                confidence: .high
            ),
            .init(fingerprints: ["http.server": "RouterOS v6.45"], formFactor: .router, confidence: .high),
            .init(fingerprints: ["https.cert.cn": "MIWIFI SERVER CERT"], formFactor: .router, confidence: .high),
            .init(fingerprints: ["http.title": "Synology DiskStation Manager"], formFactor: .server, confidence: .high),
            .init(fingerprints: ["model": "MacBookPro16,1"], formFactor: .laptop, confidence: .high),
            .init(fingerprints: ["model": "Mac16,11"], formFactor: .computer, confidence: .high)
        ]

        for item in cases {
            var device = Device(
                primaryIP: "192.0.2.40",
                discoverySources: [.httpProbe],
                openPorts: [Port(
                    number: 80,
                    serviceName: "http",
                    description: "UI",
                    status: .open,
                    lastSeenOpen: Date()
                )],
                fingerprints: item.fingerprints
            )
            device.classification = await ClassificationService.classify(device: device)
            #expect(device.classification?.formFactor == item.formFactor)
            #expect(device.classification?.confidence == item.confidence)
        }
    }

    @Test func `Requires Apple signals for Apple hostname patterns`() async {
        let companion = ServiceDeriver.makeService(fromRaw: "_companion-link._tcp.", port: nil)
        var iphone = Device(
            primaryIP: "192.0.2.60",
            hostname: "sample-iphone.example.local",
            discoverySources: [.mdns],
            services: [companion]
        )
        iphone.classification = await ClassificationService.classify(device: iphone)
        #expect(iphone.classification?.formFactor == .phone)
        #expect(iphone.classification?.confidence == .high)

        let genericHTTP = ServiceDeriver.makeService(fromRaw: "_http._tcp.", port: 80)
        var samsung = Device(
            primaryIP: "192.0.2.61",
            hostname: "marketing-ipad",
            vendor: "Samsung",
            discoverySources: [.mdns],
            services: [genericHTTP]
        )
        samsung.classification = await ClassificationService.classify(device: samsung)
        #expect(samsung.classification?.formFactor != .tablet)

        var noServices = Device(primaryIP: "192.0.2.62", hostname: "spoof-iphone", discoverySources: [.arp])
        noServices.classification = await ClassificationService.classify(device: noServices)
        #expect(noServices.classification?.formFactor != .phone)

        var appleTablet = Device(
            primaryIP: "192.0.2.63",
            hostname: "family-ipad",
            vendor: "Apple",
            discoverySources: [.mdns],
            services: [genericHTTP]
        )
        appleTablet.classification = await ClassificationService.classify(device: appleTablet)
        #expect(appleTablet.classification?.formFactor == .tablet)
    }
}

private final class MockOUILookup: OUILookupProviding {
    func vendorFor(mac: String) -> String? {
        let upper = mac.uppercased().replacingOccurrences(of: "-", with: ":")
        return upper.hasPrefix("AA:BB:CC") ? "Apple" : nil
    }
}
