import Foundation
import Testing
@testable import UnifiedScanner

@Suite("AppVersionInfo")
struct AppVersionInfoTests {
    @Test func `Formats complete version, build, and commit stamp`() {
        let info = AppVersionInfo(infoDictionary: [
            "CFBundleShortVersionString": "2026.12.29",
            "CFBundleVersion": "2026122903",
            "GitCommit": "a25e285"
        ])

        #expect(info.shortVersion == "2026.12.29")
        #expect(info.buildNumber == "2026122903")
        #expect(info.gitCommit == "a25e285")
        #expect(info.displayString == "2026.12.29 (2026122903, a25e285)")
    }

    @Test func `Falls back cleanly when keys are missing or blank`() {
        let info = AppVersionInfo(infoDictionary: [
            "CFBundleShortVersionString": "   ",
            "CFBundleVersion": ""
        ])

        #expect(info.shortVersion == "0.0.0")
        #expect(info.buildNumber == "0")
        #expect(info.gitCommit == "unknown")
        #expect(info.displayString == "0.0.0 (0, unknown)")
    }

    @Test func `Trims surrounding whitespace from values`() {
        let info = AppVersionInfo(infoDictionary: [
            "CFBundleShortVersionString": " 2026.1.5 ",
            "CFBundleVersion": " 2026010501\n",
            "GitCommit": " abc1234 "
        ])

        #expect(info.displayString == "2026.1.5 (2026010501, abc1234)")
    }
}
