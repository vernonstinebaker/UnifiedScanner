import Foundation
import Testing
@testable import UnifiedScanner

@Suite("DeviceQuery")
struct DeviceQueryTests {
    private let sampleDevices: [Device] = {
        let now = Date(timeIntervalSince1970: 1_767_000_000)
        return [
            Device(
                id: "router-1",
                primaryIP: "192.0.2.1",
                ips: ["192.0.2.1"],
                hostname: "gateway.example.local",
                macAddress: "02:00:00:00:00:01",
                vendor: "Ubiquiti",
                classification: .init(
                    formFactor: .router,
                    rawType: "router",
                    confidence: .high,
                    reason: "Gateway router",
                    sources: ["host:router"]
                ),
                name: "Core Gateway",
                discoverySources: [.arp, .httpProbe],
                rttMillis: 1.4,
                services: [ServiceDeriver.makeService(fromRaw: "_https._tcp.", port: 443)],
                openPorts: [Port(
                    number: 443,
                    serviceName: "https",
                    description: "HTTPS",
                    status: .open,
                    lastSeenOpen: now
                )],
                lastSeen: now,
                isOnlineOverride: true
            ),
            Device(
                id: "apple-tv",
                primaryIP: "192.0.2.12",
                ips: ["192.0.2.12"],
                hostname: "lounge-tv.example.local",
                macAddress: "02:00:00:00:00:02",
                vendor: "Apple",
                classification: .init(
                    formFactor: .tv,
                    rawType: "apple_tv",
                    confidence: .high,
                    reason: "AirPlay + model",
                    sources: ["fingerprint:model"]
                ),
                name: "Lounge Apple TV",
                discoverySources: [.mdns, .ping],
                rttMillis: 5.2,
                services: [ServiceDeriver.makeService(fromRaw: "_airplay._tcp.", port: 7000)],
                lastSeen: now.addingTimeInterval(-30),
                isOnlineOverride: true
            ),
            Device(
                id: "offline-nas",
                primaryIP: "192.0.2.5",
                ips: ["192.0.2.5"],
                hostname: "archive-nas.example.local",
                macAddress: "02:00:00:00:00:03",
                vendor: "Synology",
                classification: .init(
                    formFactor: .server,
                    rawType: "synology_nas",
                    confidence: .high,
                    reason: "SMB + HTTP",
                    sources: ["http.title"]
                ),
                name: "Archive NAS",
                discoverySources: [.arp, .portScan],
                rttMillis: nil,
                services: [ServiceDeriver.makeService(fromRaw: "_smb._tcp.", port: 445)],
                lastSeen: now.addingTimeInterval(-3600),
                isOnlineOverride: false
            ),
            Device(
                id: "plug-1",
                primaryIP: "192.0.2.20",
                ips: ["192.0.2.20"],
                hostname: "desk-plug.example.local",
                macAddress: "02:00:00:00:00:04",
                vendor: "TP-Link",
                classification: .init(
                    formFactor: .iot,
                    rawType: "smart_plug",
                    confidence: .medium,
                    reason: "Port 80",
                    sources: ["port:80"]
                ),
                discoverySources: [.ping],
                rttMillis: 18.7,
                openPorts: [Port(
                    number: 80,
                    serviceName: "http",
                    description: "HTTP",
                    status: .open,
                    lastSeenOpen: now
                )],
                lastSeen: now.addingTimeInterval(-10),
                isOnlineOverride: true
            )
        ]
    }()

    @Test func `Filters by online and offline status`() {
        let online = DeviceQuery.filter(sampleDevices, searchText: "", filter: .online, sort: .ipAddress)
        #expect(online.map(\.id) == ["router-1", "apple-tv", "plug-1"])

        let offline = DeviceQuery.filter(sampleDevices, searchText: "", filter: .offline, sort: .ipAddress)
        #expect(offline.map(\.id) == ["offline-nas"])
    }

    @Test func `Filters by category`() {
        #expect(DeviceQuery.filter(sampleDevices, searchText: "", filter: .apple, sort: .ipAddress)
            .map(\.id) == ["apple-tv"])
        #expect(DeviceQuery.filter(sampleDevices, searchText: "", filter: .network, sort: .ipAddress)
            .map(\.id) == ["router-1"])
        #expect(DeviceQuery.filter(sampleDevices, searchText: "", filter: .media, sort: .ipAddress)
            .map(\.id) == ["apple-tv"])
        #expect(DeviceQuery.filter(sampleDevices, searchText: "", filter: .servers, sort: .ipAddress)
            .map(\.id) == ["offline-nas"])
        #expect(DeviceQuery.filter(sampleDevices, searchText: "", filter: .iot, sort: .ipAddress)
            .map(\.id) == ["plug-1"])
    }

    @Test func `Searches across name, hostname, IP, MAC, vendor, and services`() {
        #expect(DeviceQuery.filter(sampleDevices, searchText: "synology", filter: .all, sort: .ipAddress)
            .map(\.id) == ["offline-nas"])
        #expect(DeviceQuery.filter(sampleDevices, searchText: "02:00:00:00:00:02", filter: .all, sort: .ipAddress)
            .map(\.id) == ["apple-tv"])
        #expect(DeviceQuery.filter(sampleDevices, searchText: "airplay", filter: .all, sort: .ipAddress)
            .map(\.id) == ["apple-tv"])
        #expect(DeviceQuery.filter(sampleDevices, searchText: "192.0.2.20", filter: .all, sort: .ipAddress)
            .map(\.id) == ["plug-1"])
        #expect(DeviceQuery.filter(sampleDevices, searchText: "443", filter: .all, sort: .ipAddress)
            .map(\.id) == ["router-1"])
        #expect(!DeviceQuery.filter(sampleDevices, searchText: "nonexistent", filter: .all, sort: .ipAddress)
            .contains { _ in true })
    }

    @Test func `Sorts numerically by IP, by name, by last seen, and by latency`() {
        let byIP = DeviceQuery.filter(sampleDevices, searchText: "", filter: .all, sort: .ipAddress)
        #expect(byIP.map(\.id) == ["router-1", "offline-nas", "apple-tv", "plug-1"])

        let byName = DeviceQuery.filter(sampleDevices, searchText: "", filter: .all, sort: .name)
        #expect(byName.map(\.id) == ["offline-nas", "router-1", "plug-1", "apple-tv"])

        let byLastSeen = DeviceQuery.filter(sampleDevices, searchText: "", filter: .all, sort: .lastSeen)
        #expect(byLastSeen.map(\.id) == ["router-1", "plug-1", "apple-tv", "offline-nas"])

        let byLatency = DeviceQuery.filter(sampleDevices, searchText: "", filter: .all, sort: .latency)
        #expect(byLatency.map(\.id) == ["router-1", "apple-tv", "plug-1", "offline-nas"])
    }
}
