import Foundation
import Testing
@testable import UnifiedScanner

@Suite("OUILookupService")
struct OUILookupServiceTests {
    @Test func `Parses OUI CSV case-insensitively and rejects invalid MACs`() {
        #expect(OUILookupService.shared.vendorFor(mac: "F4:EA:B5:12:34:56") == "Extreme Networks Headquarters")
        #expect(OUILookupService.shared.vendorFor(mac: "f4:ea:b5:12:34:56") == "Extreme Networks Headquarters")
        #expect(OUILookupService.shared.vendorFor(mac: "F4:EA:B5") == "Extreme Networks Headquarters")
        #expect(OUILookupService.shared.vendorFor(mac: "invalid") == nil)
    }
}
