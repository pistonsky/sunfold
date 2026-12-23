import XCTest

final class SunfoldUITests: XCTestCase {
    private let app = XCUIApplication()
    private func launch(_ city: String = "Sterlitamak", ru: Bool = false, large: Bool = false) {
        continueAfterFailure = false
        app.launchArguments = ["-demo", city, "-utc", "2026-12-22T11:20:00Z",
                               "-AppleLanguages", ru ? "(ru)" : "(en)", "-AppleLocale", ru ? "ru_RU" : "en_US"]
        if large { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"] }
        app.launch()
    }
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    func testHoldAcrossSeasonsAndReturn() {
        launch()
        XCTAssertTrue(app.buttons["1 hour = 37 min"].waitForExistence(timeout: 15))
        capture("Winter")
        app.buttons["One hour before sunset"].tap()
        XCTAssertTrue(app.staticTexts["Preview"].waitForExistence(timeout: 3))
        let june = app.buttons["June 21"]
        if !june.isHittable { app.swipeUp() }
        june.tap()
        XCTAssertTrue(app.buttons["1 hour = 85 min"].waitForExistence(timeout: 3))
        capture("June")
        if !app.buttons["Now"].isHittable { app.swipeDown() }
        app.buttons["Now"].tap()
        XCTAssertTrue(app.buttons["1 hour = 37 min"].exists)
        XCTAssertFalse(app.buttons["Now"].exists)
    }
    func testRussianLargeText() {
        launch(ru: true, large: true)
        XCTAssertTrue(app.buttons["Подробнее"].waitForExistence(timeout: 15))
        capture("Russian large text")
        app.buttons["Подробнее"].tap()
        XCTAssertTrue(app.buttons["Готово"].waitForExistence(timeout: 5))
    }
    func testPolarNight() {
        launch("Tromsø")
        XCTAssertTrue(app.staticTexts["Polar night · Transit time"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["One hour before sunset"].isEnabled)
        capture("Polar night")
    }
}
