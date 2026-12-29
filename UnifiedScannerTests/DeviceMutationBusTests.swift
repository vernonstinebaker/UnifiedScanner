import Foundation
import Testing
@testable import UnifiedScanner

@Suite("DeviceMutationBus")
@MainActor
struct DeviceMutationBusTests {
    @Test func `Emits mutation to active subscriber`() async throws {
        let bus = DeviceMutationBus()
        defer { bus.resetForTesting() }

        let stream = bus.mutationStream(includeBuffered: false)
        let collectTask = Task<DeviceMutation?, Never> {
            for await mutation in stream.prefix(1) {
                return mutation
            }
            return nil
        }

        let device = Device(primaryIP: "192.0.2.100", ips: ["192.0.2.100"], discoverySources: [.ping])
        bus.emit(.change(DeviceChange(before: nil, after: device, changed: Set(DeviceField.allCases), source: .ping)))

        let received = try #require(await collectTask.value)
        guard case let .change(change) = received else {
            Issue.record("Expected change mutation")
            return
        }
        #expect(change.after.primaryIP == "192.0.2.100")
    }

    @Test func `Includes buffered events only when requested`() async {
        let bus = DeviceMutationBus()
        defer { bus.resetForTesting() }

        let device = Device(primaryIP: "192.0.2.100", ips: ["192.0.2.100"], discoverySources: [.ping])
        bus.emit(.change(DeviceChange(before: nil, after: device, changed: Set(DeviceField.allCases), source: .ping)))

        let bufferedStream = bus.mutationStream(includeBuffered: true)
        var bufferedCount = 0
        for await _ in bufferedStream.prefix(1) {
            bufferedCount += 1
        }
        #expect(bufferedCount == 1)

        let liveOnlyStream = bus.mutationStream(includeBuffered: false)
        let sentinel = Device(primaryIP: "192.0.2.200", ips: ["192.0.2.200"], discoverySources: [.ping])
        let collectTask = Task<String?, Never> {
            for await mutation in liveOnlyStream.prefix(1) {
                if case let .change(change) = mutation {
                    return change.after.primaryIP
                }
            }
            return nil
        }
        bus.emit(.change(DeviceChange(before: nil, after: sentinel, changed: Set(DeviceField.allCases), source: .ping)))
        #expect(await collectTask.value == "192.0.2.200")
    }

    @Test func `Delivers mutations to multiple subscribers`() async {
        let bus = DeviceMutationBus()
        defer { bus.resetForTesting() }

        let stream1 = bus.mutationStream(includeBuffered: false)
        let stream2 = bus.mutationStream(includeBuffered: false)
        let task1 = Task<String?, Never> {
            for await mutation in stream1.prefix(1) {
                if case let .change(change) = mutation { return change.after.primaryIP }
            }
            return nil
        }
        let task2 = Task<String?, Never> {
            for await mutation in stream2.prefix(1) {
                if case let .change(change) = mutation { return change.after.primaryIP }
            }
            return nil
        }

        let device = Device(primaryIP: "192.0.2.100", ips: ["192.0.2.100"], discoverySources: [.ping])
        bus.emit(.change(DeviceChange(before: nil, after: device, changed: Set(DeviceField.allCases), source: .ping)))

        #expect(await task1.value == "192.0.2.100")
        #expect(await task2.value == "192.0.2.100")
    }

    @Test func `Drops oldest events past buffer limit and clears buffer`() async {
        let bus = DeviceMutationBus(bufferSize: 2)
        defer { bus.resetForTesting() }

        for host in 1 ... 3 {
            let ip = "192.0.2.\(host)"
            let device = Device(primaryIP: ip, ips: [ip], discoverySources: [.ping])
            bus.emit(.change(DeviceChange(
                before: nil,
                after: device,
                changed: Set(DeviceField.allCases),
                source: .ping
            )))
        }
        #expect(bus.bufferedCount == 2)

        var ips: [String] = []
        for await mutation in bus.mutationStream(includeBuffered: true).prefix(2) {
            if case let .change(change) = mutation, let ip = change.after.primaryIP {
                ips.append(ip)
            }
        }
        #expect(ips == ["192.0.2.2", "192.0.2.3"])

        bus.clearBuffer()
        #expect(bus.bufferedCount == 0)
        #expect(DeviceMutationBus.shared === DeviceMutationBus.shared)
    }
}
