import Foundation
import Testing
@testable import UnifiedScanner

@Suite("BonjourBrowseService")
struct BonjourBrowseServiceTests {
    @Test(arguments: ["_http._tcp.", "_ssh._udp.", "_airplay._tcp.", "_device-info._tcp."])
    func `Accepts valid DNS-SD service types`(type: String) {
        #expect(BonjourBrowseService.isValidServiceType(type))
    }

    @Test(arguments: ["http._tcp.", "_http.tcp.", "_http._tcpp.", "_a_b_c._tcp.", "plain"])
    func `Rejects malformed DNS-SD service types`(type: String) {
        #expect(!BonjourBrowseService.isValidServiceType(type))
    }

    @Test func `Stores curated service types and cap`() {
        let service = BonjourBrowseService(curatedServiceTypes: ["_http._tcp."], dynamicBrowserCap: 10)
        #expect(service.curatedServiceTypes == ["_http._tcp."])
        #expect(service.dynamicBrowserCap == 10)
    }
}
