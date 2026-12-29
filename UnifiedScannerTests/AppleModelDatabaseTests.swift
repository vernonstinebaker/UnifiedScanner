import Foundation
import Testing
@testable import UnifiedScanner

@Suite("AppleModelDatabase")
struct AppleModelDatabaseTests {
    @Test func `Shared instance is stable`() {
        #expect(AppleModelDatabase.shared === AppleModelDatabase.shared)
    }

    @Test func `Looks up known Apple identifiers case-insensitively`() throws {
        let db = AppleModelDatabase.shared
        let iphone = try #require(db.name(for: "iPhone14,7"))
        let iphoneUpper = try #require(db.name(for: "IPHONE14,7"))
        #expect(iphone == iphoneUpper)
        #expect(db.name(for: "Mac14,2") != nil)
        #expect(db.name(for: "NonExistentModel") == nil)
    }

    @Test func `Returns nil for blank input`() {
        #expect(AppleModelDatabase.shared.name(for: "") == nil)
        #expect(AppleModelDatabase.shared.name(for: "   ") == nil)
    }
}
