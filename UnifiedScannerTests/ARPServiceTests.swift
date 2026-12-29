import Darwin
import Foundation
import Testing
@testable import UnifiedScanner

@Suite("ARPService")
struct ARPServiceTests {
    @Test func `Initializes ARP entry properties`() {
        let entry = ARPService.ARPEntry(
            ipAddress: "192.0.2.1",
            macAddress: "02:00:00:00:00:01",
            interface: "en0",
            isStatic: true
        )
        #expect(entry.ipAddress == "192.0.2.1")
        #expect(entry.macAddress == "02:00:00:00:00:01")
        #expect(entry.interface == "en0")
        #expect(entry.isStatic)
    }

    #if os(macOS)
        @Test func `Formats MAC address bytes safely`() throws {
            let bytes: [UInt8] = [0x02, 0x00, 0x00, 0x0A, 0xBB, 0xFF]
            let mac = try bytes.withUnsafeBufferPointer { buffer -> String in
                let ptr = try #require(buffer.baseAddress)
                return ARPService.macString(from: ptr)
            }
            #expect(mac == "02:00:00:0A:BB:FF")
        }

        @Test func `Computes broadcast address from IPv4`() {
            #expect(ARPService.broadcastAddress(from: "192.0.2.10") == "192.0.2.255")
            #expect(ARPService.broadcastAddress(from: "10.0.0.5") == "10.0.0.255")
            #expect(ARPService.broadcastAddress(from: "invalid") == nil)
            #expect(ARPService.broadcastAddress(from: "192.0.2") == nil)
        }
    #endif

    @Test func `Exposes default UDP warmup ports`() {
        let ports = ARPService.defaultUDPPorts
        #expect(ports.count == 5)
        #expect(ports.contains(137))
        #expect(ports.contains(5353))
    }

    #if os(macOS)
        @Test func `Advances aligned sockaddr pointer`() throws {
            var sa = sockaddr()
            sa.sa_len = 16
            let pointer = try #require(UnsafeRawPointer(bitPattern: 0x1000))
            let advanced = ARPService.advancePointer(from: pointer, sockaddr: sa)
            #expect(advanced == UnsafeRawPointer(bitPattern: 0x1010))
        }
    #endif
}
