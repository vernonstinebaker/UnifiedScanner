import Foundation
import Testing
@testable import UnifiedScanner

@Suite("LocalSubnetEnumerator")
struct LocalSubnetEnumeratorTests {
    @Test func `Parses valid CIDR blocks and rejects invalid ones`() throws {
        let block = try #require(CIDRBlock(cidr: "192.168.1.0/24"))
        #expect(block.baseAddress == 3_232_235_776)
        #expect(block.prefix == 24)

        let single = try #require(CIDRBlock(cidr: "10.0.0.1/32"))
        #expect(single.baseAddress == 167_772_161)
        #expect(single.prefix == 32)
        #expect(single.hostAddresses() == ["10.0.0.1"])

        #expect(CIDRBlock(cidr: "invalid") == nil)
        #expect(CIDRBlock(cidr: "256.1.2.3/24") == nil)
        #expect(CIDRBlock(cidr: "192.168.1.0/33") == nil)
        #expect(CIDRBlock(cidr: "192.168.1.0/-1") == nil)
    }

    @Test func `Enumerates hosts with optional network and broadcast addresses`() throws {
        let block = try #require(CIDRBlock(cidr: "192.168.1.0/24"))
        let hosts = block.hostAddresses()
        #expect(hosts.count == 254)
        #expect(!hosts.contains("192.168.1.0"))
        #expect(!hosts.contains("192.168.1.255"))

        let all = block.hostAddresses(includeNetwork: true, includeBroadcast: true)
        #expect(all.count == 256)
        #expect(all.contains("192.168.1.0"))
        #expect(all.contains("192.168.1.255"))
    }

    @Test func `Converts IPv4 strings to UInt32 and back`() {
        #expect(IPv4Parser.addressToUInt32("192.168.1.1") == 3_232_235_777)
        #expect(IPv4Parser.addressToUInt32("255.255.255.255") == 4_294_967_295)
        #expect(IPv4Parser.addressToUInt32("invalid") == nil)
        #expect(IPv4Parser.addressToUInt32("192.168.1.256") == nil)
        #expect(IPv4Parser.uint32ToAddress(3_232_235_777) == "192.168.1.1")
        #expect(IPv4Parser.uint32ToAddress(0) == "0.0.0.0")
    }

    @Test func `Filters link-local hosts when enumerating`() {
        let hosts = LocalSubnetEnumerator().enumerate(maxHosts: 10)
        #expect(hosts.allSatisfy { $0.isIPv4 && !$0.hasPrefix("169.254.") })
    }
}
