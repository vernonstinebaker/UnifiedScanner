import Foundation
import Testing
@testable import UnifiedScanner

@Suite("PortScanAndSSHHostKeyServices")
struct PortScanServiceTests {
    @Test func `Emits open port mutation and unions discovery sources`() async throws {
        let bus = await MainActor.run { DeviceMutationBus() }
        let prober = StubPortProber(results: [22: .open, 80: .closed, 443: .closed])
        let service = PortScanService(
            mutationBus: bus,
            ports: [22, 80, 443],
            timeout: 0.05,
            rescanInterval: 0,
            prober: prober
        )
        await service.start()
        defer { Task { await service.stop() } }

        let stream = await MainActor.run { bus.mutationStream(includeBuffered: false) }
        let collectTask = Task<DeviceChange?, Never> {
            for await mutation in stream {
                if case let .change(change) = mutation, change.source == .portScan {
                    return change
                }
            }
            return nil
        }

        let device = Device(
            primaryIP: "192.0.2.50",
            ips: ["192.0.2.50"],
            hostname: "node.example.local",
            discoverySources: [.mdns]
        )
        await MainActor.run {
            bus.emit(.change(DeviceChange(
                before: nil,
                after: device,
                changed: Set(DeviceField.allCases),
                source: .mdns
            )))
        }

        let portChange = try #require(await collectTask.value)
        #expect(portChange.source == .portScan)
        #expect(portChange.changed.contains(.openPorts))
        #expect(portChange.changed.contains(.services))
        #expect(portChange.after.openPorts.contains { $0.number == 22 && $0.status == .open })
        #expect(portChange.after.services.contains { $0.port == 22 && $0.type == .ssh })
        #expect(portChange.after.discoverySources == [.mdns, .portScan])
    }

    @Test func `Rescan picks up updated port tiers`() async throws {
        let bus = await MainActor.run { DeviceMutationBus() }
        let prober = StubPortProber(results: [5432: .open])
        let service = PortScanService(
            mutationBus: bus,
            ports: [22],
            timeout: 0.05,
            rescanInterval: 0,
            prober: prober
        )
        await service.updateConfiguration(ports: [5432], timeout: 0.2)

        let stream = await MainActor.run { bus.mutationStream(includeBuffered: false) }
        let collectTask = Task<DeviceChange?, Never> {
            for await mutation in stream {
                if case let .change(change) = mutation, change.source == .portScan {
                    return change
                }
            }
            return nil
        }

        let device = Device(primaryIP: "192.0.2.51", ips: ["192.0.2.51"], discoverySources: [.arp])
        await service.rescan(devices: [device])

        let portChange = try #require(await collectTask.value)
        #expect(portChange.after.openPorts.contains { $0.number == 5432 && $0.status == .open })
    }

    private struct StubPortProber: PortProbing {
        let results: [UInt16: PortProbeResult]
        func probe(host: String, port: UInt16, timeout: TimeInterval) async -> PortProbeResult {
            _ = host
            _ = timeout
            return results[port] ?? .closed
        }
    }
}

@Suite("SSHHostKeyService")
@MainActor
struct SSHHostKeyServiceTests {
    @Test func `Emits host key fingerprint from collector`() async throws {
        let bus = DeviceMutationBus()
        defer { bus.resetForTesting() }

        let collector = MockCollector(result: ["ssh.hostkey.ed25519.sha256": "DEMO_KEY=="])
        let service = SSHHostKeyService(mutationBus: bus, collector: collector, cooldown: 0, timeout: 0.1)

        let stream = bus.mutationStream(includeBuffered: false)
        let collectTask = Task<DeviceChange?, Never> {
            for await mutation in stream {
                if
                    case let .change(change) = mutation,
                    change.after.fingerprints?["ssh.hostkey.ed25519.sha256"] == "DEMO_KEY=="
                {
                    return change
                }
            }
            return nil
        }

        let device = Device(
            primaryIP: "192.0.2.1",
            ips: ["192.0.2.1"],
            hostname: "gateway.example.local",
            discoverySources: [.portScan],
            services: [NetworkService(name: "SSH", type: .ssh, rawType: "_ssh._tcp", port: 22, isStandardPort: true)],
            openPorts: [Port(
                number: 22,
                transport: "tcp",
                serviceName: "ssh",
                description: "SSH",
                status: .open,
                lastSeenOpen: Date()
            )]
        )

        service.rescan(devices: [device], force: true)
        let result = try #require(await collectTask.value)
        #expect(result.after.fingerprints?["ssh.hostkey.ed25519.sha256"] == "DEMO_KEY==")
    }

    private struct MockCollector: SSHHostKeyCollecting {
        let result: [String: String]
        func collect(target: SSHFingerprintTarget, timeout: TimeInterval) async -> [String: String] {
            _ = target
            _ = timeout
            return result
        }
    }
}
