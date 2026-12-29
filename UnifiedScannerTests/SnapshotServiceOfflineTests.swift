import Foundation
import Testing
@testable import UnifiedScanner

@Suite("SnapshotServiceOffline")
@MainActor
struct SnapshotServiceOfflineTests {
    @Test func `Marks stale device offline during sweep with controlled clock`() async throws {
        let clock = MutableSnapshotClock(now: Date(timeIntervalSince1970: 1_767_000_000))
        let store = SnapshotService(
            persistence: EphemeralPersistence(),
            offlineCheckInterval: 0.05,
            onlineGraceInterval: 10,
            clock: clock
        )

        var device = Device(
            primaryIP: "192.168.1.100",
            ips: ["192.168.1.100"],
            hostname: "node.example.local",
            discoverySources: [.arp]
        )
        device.isOnlineOverride = true
        await store.upsert(device)

        let stored = try #require(store.devices.first { $0.id == device.id })
        #expect(stored.isOnlineOverride == true)

        // Advance clock past grace interval and allow heartbeat sweep to run.
        clock.advance(by: 20)
        try? await Task.sleep(nanoseconds: 150_000_000)

        let afterSweep = try #require(store.devices.first { $0.id == device.id })
        #expect(afterSweep.isOnlineOverride == false)
    }
}

private final class MutableSnapshotClock: SnapshotClock, @unchecked Sendable {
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

    func sleep(seconds: TimeInterval) async {
        guard seconds > 0 else { return }
        let nanoseconds = UInt64((seconds * 1_000_000_000).rounded())
        try? await Task.sleep(nanoseconds: nanoseconds)
    }
}
