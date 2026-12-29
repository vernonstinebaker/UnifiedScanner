import Foundation
import Testing
@testable import UnifiedScanner

@Suite("IPHeuristics")
struct IPHeuristicsTests {
    @Test func `Prefers private IPv4 then public IPv4 then IPv6`() {
        #expect(IPHeuristics.bestDisplayIP(["192.168.1.1", "10.0.0.1", "172.16.0.1", "8.8.8.8"]) == "10.0.0.1")
        #expect(IPHeuristics.bestDisplayIP(["8.8.8.8", "1.1.1.1", "203.0.113.1"]) == "1.1.1.1")
        #expect(IPHeuristics.bestDisplayIP(["fe80::1%lo0", "2001:db8::1"]) == "2001:db8::1")
        #expect(IPHeuristics.bestDisplayIP(["192.168.1.1", "fe80::1", "8.8.8.8"]) == "192.168.1.1")
        #expect(IPHeuristics.bestDisplayIP(["169.254.1.1", "169.254.2.2"]) == "169.254.1.1")
        #expect(IPHeuristics.bestDisplayIP(["192.168.1", "invalid", "fe80::1"]) == "fe80::1")
        #expect(IPHeuristics.bestDisplayIP([]) == nil)
    }

    @Test(arguments: [
        ("192.168.1.1", true, true),
        ("10.0.0.1", true, true),
        ("172.16.0.1", true, true),
        ("172.31.0.1", true, true),
        ("172.32.0.1", true, false),
        ("8.8.8.8", true, false),
        ("169.254.1.1", true, false),
        ("255.255.255.255", true, false),
        ("192.168.1.256", false, false),
        ("2001:db8::1", false, false),
        ("invalid", false, false)
    ])
    func `Validates IPv4 and private IPv4 ranges`(ip: String, isIPv4: Bool, isPrivate: Bool) {
        #expect(ip.isIPv4 == isIPv4)
        #expect(ip.isPrivateIPv4 == isPrivate)
    }

    @Test func `Sorts stably in lexical order`() {
        #expect(["b", "a", "c"].sorted(by: IPHeuristics.stableSort) == ["a", "b", "c"])
    }
}
