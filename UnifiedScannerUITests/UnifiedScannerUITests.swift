import XCTest

final class UnifiedScannerUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testDemoLaunchShowsDevicesAndDetail() {
        let app = XCUIApplication()
        app.launchEnvironment["UNIFIEDSCANNER_DEMO_FIXTURES"] = "1"
        app.launch()

        let gateway = app.staticTexts["Core Gateway"].firstMatch
        XCTAssertTrue(gateway.waitForExistence(timeout: 8), "Expected Core Gateway fixture row on launch")

        #if os(macOS)
            XCTAssertTrue(app.staticTexts["192.0.2.1"].firstMatch.waitForExistence(timeout: 5))
        #else
            gateway.tap()
            XCTAssertTrue(app.staticTexts["UniFi Network Console"].firstMatch.waitForExistence(timeout: 5))
        #endif
    }

    @MainActor
    func testEmptyStateShowsGuidance() {
        let app = XCUIApplication()
        app.launchEnvironment["UNIFIEDSCANNER_EMPTY_STATE"] = "1"
        app.launch()

        let emptyLabel = app.staticTexts["No Devices Discovered"].firstMatch
        XCTAssertTrue(emptyLabel.waitForExistence(timeout: 8), "Expected empty state message")
    }

    @MainActor
    func testOfflineStateShowsBanner() {
        let app = XCUIApplication()
        app.launchEnvironment["UNIFIEDSCANNER_OFFLINE_ERROR"] = "1"
        app.launch()

        let offlineLabel = app.staticTexts["No Active Network"].firstMatch
        XCTAssertTrue(offlineLabel.waitForExistence(timeout: 8), "Expected offline banner/state message")
    }

    #if os(macOS)
        @MainActor
        func testMacSettingsPortTierAddAndDelete() {
            let app = XCUIApplication()
            app.launchEnvironment["UNIFIEDSCANNER_DEMO_FIXTURES"] = "1"
            app.launchEnvironment["UNIFIEDSCANNER_OPEN_SETTINGS"] = "1"
            app.launch()

            let discoveryButton = app.buttons["settings.section.discovery"].firstMatch
            XCTAssertTrue(discoveryButton.waitForExistence(timeout: 8))
            discoveryButton.click()

            let addButton = app.buttons["settings.addPortTier"].firstMatch
            XCTAssertTrue(addButton.waitForExistence(timeout: 5))
            addButton.click()

            let nameField = app.textFields["portTier.name"].firstMatch
            XCTAssertTrue(nameField.waitForExistence(timeout: 5))
            nameField.click()
            nameField.typeText("Tier 2 Custom")

            let portsField = app.textFields["portTier.ports"].firstMatch
            portsField.click()
            portsField.typeText("5432, 6379")

            app.buttons["portTier.save"].firstMatch.click()
            XCTAssertTrue(app.staticTexts["Tier 2 Custom"].firstMatch.waitForExistence(timeout: 5))

            let deleteButton = app.buttons["Delete Tier 2 Custom"].firstMatch
            XCTAssertTrue(deleteButton.waitForExistence(timeout: 5))
            deleteButton.click()
            XCTAssertFalse(app.staticTexts["Tier 2 Custom"].firstMatch.exists)
        }
    #endif
}
