import Foundation
import Testing
@testable import UnifiedScanner

@Suite("DeviceDisplayNameResolver")
struct DeviceDisplayNameResolverTests {
    @Test func `User override always wins`() {
        let device = Device(
            primaryIP: "192.0.2.10",
            hostname: "macmini.local",
            vendor: "Apple",
            modelHint: "macmini9,1",
            name: "Studio Mac"
        )
        let resolved = DeviceDisplayNameResolver.resolve(for: device)
        #expect(resolved?.value == "Studio Mac")
        #expect(resolved?.score == 100)
    }

    @Test func `Model fingerprint beats hostname and legacy model hint`() {
        let device = Device(
            primaryIP: "192.0.2.120",
            hostname: "unknown.local",
            vendor: "Apple",
            modelHint: "UnknownXYZ1,1",
            fingerprints: ["model": "MacBookPro18,3"]
        )
        #expect(DeviceDisplayNameResolver.resolve(for: device)?.value == "MacBook Pro")
    }

    @Test func `Resolves classification, hostname, and vendor fallbacks`() {
        var classified = Device(primaryIP: "192.0.2.30", hostname: "unknown-device")
        classified.classification = Device.Classification(
            formFactor: .router,
            rawType: "tplink_router",
            confidence: .high,
            reason: "mock",
            sources: []
        )
        #expect(DeviceDisplayNameResolver.resolve(for: classified)?.value == "Tplink Router")

        let hostOnly = Device(primaryIP: "192.0.2.40", hostname: "livingroom-tv")
        #expect(DeviceDisplayNameResolver.resolve(for: hostOnly)?.value == "Livingroom Tv")

        let vendorOnly = Device(primaryIP: "192.0.2.50", vendor: "Xiaomi")
        #expect(DeviceDisplayNameResolver.resolve(for: vendorOnly)?.value == "Xiaomi")

        let numericHost = Device(primaryIP: "192.0.2.60", hostname: "0-1-2", vendor: "Apple")
        #expect(DeviceDisplayNameResolver.resolve(for: numericHost)?.value == "Apple")
    }

    @Test(arguments: [
        ("homepod", DeviceFormFactor.speaker, "HomePod"),
        ("ipad", DeviceFormFactor.tablet, "iPad"),
        ("iphone", DeviceFormFactor.phone, "iPhone"),
        ("apple_tv", DeviceFormFactor.tv, "Apple TV")
    ])
    func `Applies Apple brand casing`(rawType: String, formFactor: DeviceFormFactor, expected: String) {
        var device = Device(primaryIP: "192.0.2.70", vendor: "Apple")
        device.classification = Device.Classification(
            formFactor: formFactor,
            rawType: rawType,
            confidence: .high,
            reason: "mock",
            sources: []
        )
        #expect(DeviceDisplayNameResolver.resolve(for: device)?.value == expected)
    }

    @Test(arguments: [
        ("Mac14,2", "MacBook Air"),
        ("MacBookPro18,3", "MacBook Pro"),
        ("iPhone14,7", "iPhone"),
        ("AudioAccessory5,1", "HomePod"),
        ("AudioAccessory6,1", "HomePod")
    ])
    func `Maps Apple model identifiers via database`(identifier: String, expected: String) {
        let device = Device(primaryIP: "192.0.2.100", vendor: "Apple", modelHint: identifier)
        #expect(DeviceDisplayNameResolver.resolve(for: device)?.value == expected)
    }

    @Test func `Infers Apple model family from hostname`() {
        let mbp = Device(primaryIP: "192.0.2.90", hostname: "sample-macbook-pro", vendor: "Apple")
        #expect(DeviceDisplayNameResolver.resolve(for: mbp)?.value == "MacBook Pro")

        let homePod = Device(primaryIP: "192.0.2.91", hostname: "kitchen-homepod", vendor: "Apple")
        #expect(DeviceDisplayNameResolver.resolve(for: homePod)?.value == "HomePod")

        let air = Device(primaryIP: nil, hostname: "macbookair", vendor: "Apple")
        #expect(DeviceDisplayNameResolver.resolve(for: air)?.value == "MacBook Air")
    }
}
