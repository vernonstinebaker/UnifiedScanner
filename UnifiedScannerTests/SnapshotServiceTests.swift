import Foundation
import Testing
@testable import UnifiedScanner

@Suite("SnapshotService")
@MainActor
struct SnapshotServiceTests {
    @Test func `Preserves firstSeen and advances lastSeen using injected clock`() async throws {
        let clock = SteppingClock(now: Date(timeIntervalSince1970: 1_767_000_000))
        let store = SnapshotService(persistence: EphemeralPersistence(), offlineCheckInterval: 0, clock: clock)
        var device = Device.mockMac
        device.firstSeen = nil
        await store.upsert(device)

        let first = try #require(store.devices.first)
        let firstSeen = try #require(first.firstSeen)

        clock.advance(by: 5)
        await store.upsert(device)
        let second = try #require(store.devices.first)
        let secondLastSeen = try #require(second.lastSeen)
        #expect(second.firstSeen == firstSeen)
        #expect(secondLastSeen.timeIntervalSince(firstSeen) >= 5)
    }

    @Test func `Unions IPs, preserves primaryIP, deduplicates services, and prioritizes open ports`() async throws {
        let store = SnapshotService(persistence: EphemeralPersistence(), offlineCheckInterval: 0)
        var base = Device.mockMac
        base.primaryIP = "192.168.1.10"
        base.services = []
        base.openPorts = [Port(
            number: 80,
            serviceName: "http",
            description: "HTTP",
            status: .closed,
            lastSeenOpen: nil
        )]
        await store.upsert(base)

        var update = base
        update.primaryIP = nil
        update.ips.insert("192.168.1.11")
        update.discoverySources = [.ping, .mdns]
        update.services = [
            NetworkService(name: "HTTP", type: .http, rawType: "_http._tcp", port: 80, isStandardPort: true),
            NetworkService(name: "HTTP Alt", type: .http, rawType: "_http._tcp", port: 80, isStandardPort: true)
        ]
        update.openPorts = [
            Port(number: 80, serviceName: "http", description: "HTTP", status: .open, lastSeenOpen: Date()),
            Port(number: 22, serviceName: "ssh", description: "SSH", status: .filtered, lastSeenOpen: nil)
        ]
        await store.upsert(update)

        let result = try #require(store.devices.first)
        #expect(result.primaryIP == "192.168.1.10")
        #expect(result.ips.contains("192.168.1.11"))
        #expect(result.services.count == 1)
        #expect(result.services.first?.name == "HTTP Alt")
        #expect(result.openPorts.map(\.number) == [22, 80])
        #expect(result.openPorts.first { $0.number == 80 }?.status == .open)
        #expect(result.discoverySources.contains(.arp))
        #expect(result.discoverySources.contains(.ping))
        #expect(result.discoverySources.contains(.mdns))
    }

    @Test func `Extracts vendor and model from fingerprints and preserves rename overrides`() async throws {
        let store = SnapshotService(
            persistence: EphemeralPersistence(),
            offlineCheckInterval: 0,
            allowDocumentationRanges: true
        )
        let device = Device(primaryIP: "192.0.2.5", ips: ["192.0.2.5"])
        await store.upsert(device)

        var update = device
        update.fingerprints = ["acl": "Apple Inc.", "md": "MacBookPro16,1"]
        await store.upsert(update)

        let merged = try #require(store.devices.first)
        #expect(merged.vendor == "Apple")
        #expect(merged.modelHint == "MacBookPro16,1")

        store.renameDevice(id: merged.id, name: "Edit Suite Mac")
        #expect(store.devices.first?.name == "Edit Suite Mac")

        store.renameDevice(id: merged.id, name: "   ")
        #expect(store.devices.first?.name == nil)
    }

    @Test func `Replaces store with demo fixtures cleanly`() {
        let store = SnapshotService(
            persistence: EphemeralPersistence(),
            offlineCheckInterval: 0,
            allowDocumentationRanges: true
        )
        let fixtures = DemoFixtures.devices()
        store.replaceDevicesForDemo(fixtures)
        #expect(store.devices.count == fixtures.count)
    }
}

struct EphemeralPersistence: DevicePersistence {
    func load(key: String) -> [Device] { [] }
    func save(_ devices: [Device], key: String) {}
}

private final class SteppingClock: SnapshotClock, @unchecked Sendable {
    private let lock = NSLock()
    private var current: Date

    init(now: Date) {
        current = now
    }

    var now: Date {
        lock.lock()
        defer { lock.unlock() }
        return current
    }

    func advance(by seconds: TimeInterval) {
        lock.lock()
        current = current.addingTimeInterval(seconds)
        lock.unlock()
    }

    func sleep(seconds: TimeInterval) async {}
}
