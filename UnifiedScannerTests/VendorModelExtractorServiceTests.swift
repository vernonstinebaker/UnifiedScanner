import Foundation
import Testing
@testable import UnifiedScanner

@Suite("VendorModelExtractorService")
struct VendorModelExtractorServiceTests {
    @Test func `Extracts vendor and model with priority ordering`() {
        let primary = VendorModelExtractorService.extract(from: [
            "Manufacturer": "Apple",
            "ModelName": "MacBookPro16,1"
        ])
        #expect(primary.vendor == "Apple")
        #expect(primary.model == "MacBookPro16,1")

        let tyOnly = VendorModelExtractorService.extract(from: ["TY": "Brother HL-2270DW"])
        #expect(tyOnly.vendor == nil)
        #expect(tyOnly.model == "Brother HL-2270DW")

        let priority = VendorModelExtractorService.extract(from: [
            "Brand": "AltCorp",
            "Manufacturer": "Globex",
            "Company": "ExampleCo"
        ])
        #expect(priority.vendor == "Globex")

        let appleExtended = VendorModelExtractorService.extract(from: ["ACL": "Apple Inc.", "MD": "MacBookPro16,1"])
        #expect(appleExtended.vendor == "Apple")
        #expect(appleExtended.model == "MacBookPro16,1")
    }
}
