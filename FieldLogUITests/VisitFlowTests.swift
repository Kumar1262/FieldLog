import XCTest

final class VisitFlowTests: XCTestCase {
    @MainActor
    func testOfflineSaveAndRelaunch() throws {
        let app = XCUIApplication()
        app.launchEnvironment["FIELDLOG_TEST_ID"] = UUID().uuidString
        app.launchArguments = ["-offline"]
        app.launch()
        XCTAssertTrue(app.buttons["Log visit"].waitForExistence(timeout: 12))
        app.buttons["Log visit"].tap()
        let shop = app.textFields["Enter shop name"]
        XCTAssertTrue(shop.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Save visit"].isEnabled)
        shop.tap()
        shop.typeText("Willow Bakery")
        app.buttons["Order placed"].tap()
        let save = app.buttons["Save visit"]
        XCTAssertTrue(save.wait(for: \.isEnabled, toEqual: true, timeout: 5))
        // Let the keyboard dismissal finish before taking the reference image.
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        capture("Log visit", app: app)
        app.buttons["Save visit"].tap()
        XCTAssertTrue(app.staticTexts["Pending"].waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["Willow Bakery"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Pending"].exists)
        XCTAssertTrue(app.staticTexts["Order placed"].exists)
        capture("Pending after relaunch", app: app)
    }

    @MainActor
    private func capture(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
