import Foundation
import Testing
@testable import UnifiedScanner

@Suite("DeviceModel")
struct DeviceModelTests {
    @Test func `Resolves identity in priority order MAC, primaryIP, hostname, UUID`() {
        #expect(Device(primaryIP: "192.0.2.10", hostname: "host", macAddress: "02:00:00:00:11:22")
            .id == "02:00:00:00:11:22")
        #expect(Device(primaryIP: "192.0.2.20", hostname: "host").id == "192.0.2.20")
        #expect(Device(hostname: "myhost.example.local").id == "myhost.example.local")
        #expect(Device(id: "explicit", primaryIP: "192.0.2.30").id == "explicit")

        let d1 = Device()
        let d2 = Device()
        #expect(d1.id != d2.id)
        #expect(UUID(uuidString: d1.id) != nil)
    }

    @Test func `Normalizes MAC addresses consistently`() {
        #expect(Device.normalizeMAC("aa:bb:cc:dd:ee:ff") == "AA:BB:CC:DD:EE:FF")
        #expect(Device.normalizeMAC("aabbccddeeff") == "AABBCCDDEEFF")
        #expect(Device.normalizeMAC("AA-BB-CC-DD-EE-FF") == "AA:BB:CC:DD:EE:FF")
        #expect(Device.normalizeMAC("aa-bb-cc-dd-ee-f") == "AA:BB:CC:DD:EE:0F")
    }

    @Test func `Computes online state from grace interval and override`() {
        var device = Device(primaryIP: "192.0.2.3")
        #expect(!device.isOnline)
        device.lastSeen = Date().addingTimeInterval(-100)
        #expect(device.isOnline)
        device.lastSeen = Date().addingTimeInterval(-DeviceConstants.onlineGraceInterval)
        #expect(!device.recentlySeen)
        device.isOnlineOverride = true
        #expect(device.isOnline)
        device.isOnlineOverride = false
        #expect(!device.isOnline)
    }

    @Test func `Deduplicates display services and includes port-derived entries`() {
        let explicitHTTP = NetworkService(
            name: "Custom HTTP",
            type: .http,
            rawType: nil,
            port: 80,
            isStandardPort: true
        )
        let portSSH = Port(number: 22, serviceName: "ssh", description: "SSH", status: .open, lastSeenOpen: Date())
        let device = Device(primaryIP: "192.0.2.5", services: [explicitHTTP], openPorts: [portSSH])
        let display = device.displayServices
        #expect(display.count == 2)
        #expect(display.contains { $0.type == .http && $0.name == "Custom HTTP" })
        #expect(display.contains { $0.type == .ssh && $0.name == "SSH" })
    }

    @Test func `Roundtrips Device through JSON Codable`() throws {
        let original = Device(
            id: "test",
            primaryIP: "192.0.2.1",
            services: [NetworkService(name: "HTTP", type: .http, rawType: nil, port: 80, isStandardPort: true)]
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(Device.self, from: data)
        #expect(decoded.id == original.id)
        #expect(decoded.primaryIP == original.primaryIP)
        #expect(decoded.services.count == original.services.count)
    }

    @Test func `Mocks are unique and enums retain expected cases`() {
        let mocks = Device.allMocks
        #expect(!mocks.isEmpty)
        #expect(Set(mocks.map(\.id)).count == mocks.count)
        #expect(DeviceFormFactor.allCases.count == 15)
        #expect(ClassificationConfidence.allCases.count == 4)
        #expect(DiscoverySource.allCases.count == 9)
        #expect(NetworkService.ServiceType.allCases.count == 17)
    }
}

@Suite("DeviceDetailViewModel")
@MainActor
struct DeviceDetailViewModelTests {
    private typealias DevicePort = UnifiedScanner.Port

    private func makeDevice(
        hostname: String? = "router.example.local",
        primaryIP: String? = "192.0.2.5",
        openPorts: [DevicePort] = []
    ) -> Device {
        Device(
            primaryIP: primaryIP,
            ips: Set([primaryIP].compactMap(\.self)),
            hostname: hostname,
            openPorts: openPorts
        )
    }

    @Test func `Returns expected openURL and copy actions for ports`() throws {
        let httpPort = DevicePort(
            number: 80,
            transport: "tcp",
            serviceName: "http",
            description: "",
            status: .open,
            lastSeenOpen: nil
        )
        let sshPort = DevicePort(
            number: 22,
            transport: "tcp",
            serviceName: "ssh",
            description: "",
            status: .open,
            lastSeenOpen: nil
        )
        let customPort = DevicePort(
            number: 1234,
            transport: "tcp",
            serviceName: "custom",
            description: "",
            status: .open,
            lastSeenOpen: nil
        )
        let closedPort = DevicePort(
            number: 443,
            transport: "tcp",
            serviceName: "https",
            description: "",
            status: .closed,
            lastSeenOpen: nil
        )

        let viewModel = DeviceDetailViewModel(device: makeDevice(openPorts: [
            httpPort,
            sshPort,
            customPort,
            closedPort
        ]))

        let httpAction = try #require(viewModel.interaction(for: httpPort)?.action)
        #expect(try httpAction == .openURL(#require(URL(string: "http://router.example.local"))))

        let sshAction = try #require(viewModel.interaction(for: sshPort)?.action)
        #expect(sshAction == .copy("ssh router.example.local"))

        let customAction = try #require(viewModel.interaction(for: customPort)?.action)
        #expect(customAction == .copy("router.example.local:1234"))

        #expect(viewModel.interaction(for: closedPort) == nil)
    }

    @Test func `Returns nil when host information is absent`() {
        let port = DevicePort(
            number: 1234,
            transport: "tcp",
            serviceName: "custom",
            description: "",
            status: .open,
            lastSeenOpen: nil
        )
        let viewModel = DeviceDetailViewModel(device: makeDevice(hostname: nil, primaryIP: nil, openPorts: [port]))
        #expect(viewModel.interaction(for: port) == nil)
    }
}
