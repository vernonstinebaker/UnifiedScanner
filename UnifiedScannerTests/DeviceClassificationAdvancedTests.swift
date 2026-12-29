import Foundation
import Testing
@testable import UnifiedScanner

@Suite("DeviceClassificationAdvanced")
struct DeviceClassificationAdvancedTests {
    @Test func `Classifies Raspberry Pi hostname`() async {
        var device = Device(
            primaryIP: "192.0.2.101",
            hostname: "raspberrypi.example.local",
            services: [ServiceDeriver.makeService(fromRaw: "_ssh._tcp", port: 22)]
        )
        device.classification = await ClassificationService.classify(device: device)
        #expect(device.classification?.rawType == "raspberry_pi")
        #expect(device.classification?.formFactor == .computer)
    }

    @Test func `Classifies Chromecast service`() async {
        var device = Device(
            primaryIP: "192.0.2.102",
            hostname: "chromecast.example.local",
            services: [ServiceDeriver.makeService(fromRaw: "_chromecast._tcp", port: 8009)]
        )
        device.classification = await ClassificationService.classify(device: device)
        #expect(device.classification?.rawType == "chromecast")
        #expect(device.classification?.formFactor == .tv)
    }

    @Test func `Classifies Apple AirPlay Audio only as HomePod speaker`() async {
        var device = Device(
            primaryIP: "192.0.2.103",
            hostname: "homepod.example.local",
            vendor: "Apple",
            services: [ServiceDeriver.makeService(fromRaw: "_raop._tcp", port: 3689)]
        )
        device.classification = await ClassificationService.classify(device: device)
        #expect(device.classification?.formFactor == .speaker)
        #expect(device.classification?.rawType == "homepod")
    }

    @Test func `Classifies TP-Link smart plug`() async {
        var device = Device(
            primaryIP: "192.0.2.104",
            hostname: "plug-2.example.local",
            vendor: "TP-Link",
            openPorts: [Port(
                number: 80,
                serviceName: "http",
                description: "Embedded",
                status: .open,
                lastSeenOpen: Date()
            )]
        )
        device.classification = await ClassificationService.classify(device: device)
        #expect(device.classification?.formFactor == .iot)
    }

    @Test func `Classifies NAS from SMB and HTTP services`() async {
        var device = Device(
            primaryIP: "192.0.2.105",
            hostname: "nas-box.example.local",
            vendor: "Synology",
            services: [
                ServiceDeriver.makeService(fromRaw: "_ssh._tcp", port: 22),
                ServiceDeriver.makeService(fromRaw: "_http._tcp", port: 5000),
                ServiceDeriver.makeService(fromRaw: "_smb._tcp", port: 445)
            ],
            openPorts: [
                Port(number: 445, serviceName: "smb", description: "SMB", status: .open, lastSeenOpen: Date()),
                Port(number: 5000, serviceName: "http", description: "Mgmt", status: .open, lastSeenOpen: Date())
            ]
        )
        device.classification = await ClassificationService.classify(device: device)
        #expect(device.classification?.rawType == "nas")
        #expect(device.classification?.formFactor == .server)
    }

    @Test func `Classifies single HomeKit service as accessory`() async {
        var device = Device(
            primaryIP: "192.0.2.106",
            hostname: "hk-light.example.local",
            services: [ServiceDeriver.makeService(fromRaw: "_hap._tcp", port: 51827)]
        )
        device.classification = await ClassificationService.classify(device: device)
        #expect(device.classification?.formFactor == .accessory)
        #expect(device.classification?.rawType == "homekit_accessory")
    }
}
