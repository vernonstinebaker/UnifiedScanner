import Foundation
import Testing
@testable import UnifiedScanner

@Suite("LoggingService")
struct LoggingServiceTests {
    @Test func `Defines expected level ordering`() {
        #expect(LoggingService.Level.allCases.count == 5)
        #expect(LoggingService.Level.off.rawValue == 0)
        #expect(LoggingService.Level.error.rawValue == 1)
        #expect(LoggingService.Level.warn.rawValue == 2)
        #expect(LoggingService.Level.info.rawValue == 3)
        #expect(LoggingService.Level.debug.rawValue == 4)
    }

    @Test func `Supports sync and nonisolated logging wrappers`() async {
        #expect(LoggingService.shared === LoggingService.shared)
        await LoggingService.setMinimumLevelSync(.debug)
        await LoggingService.infoSync("Info test", category: .discovery)
        await LoggingService.debugSync("Debug test", category: .ping)
        await LoggingService.setMinimumLevelSync(.off)
        LoggingService.warn("Suppressed warning", category: .general)
        await LoggingService.setMinimumLevelSync(.info)
    }
}
