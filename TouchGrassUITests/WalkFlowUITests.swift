import XCTest

/// End-to-end Walk flows in the simulator, driven by the debug build's scripted motion, accelerated clock,
/// and generated camera images.
@MainActor
final class WalkFlowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(script: String, timeScale: Double = 60, extra: [String] = [], reset: Bool = true) {
        app.launchArguments = ["-TGOnboarded", "YES", "-TGMotionScript", script, "-TGTimeScale", String(timeScale), "-TGClockStart", UITestClock.noonToday,
                               "-TGSimulatedCamera", "YES"]
            + (reset ? ["-TGResetState", "YES"] : [])
            + extra
        app.launch()
    }

    private func waitFor(_ element: XCUIElement, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "\(element) did not appear", file: file, line: line)
    }

    /// Keeps a screenshot in the result bundle so every screen can be reviewed by eye.
    private func snapshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func answerSystemAlert(allow: Bool) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 10), "no system permission alert")
        let buttons = alert.buttons.allElementsBoundByIndex
        let target = buttons.first { button in
            let label = button.label
            return allow ? (label == "Allow" || label == "OK") : label.hasPrefix("Don")
        }
        XCTAssertNotNil(target, "alert buttons: \(buttons.map { $0.label })")
        target?.tap()
    }

    private func takeSighting(firstTime: Bool) {
        app.buttons["walk.camera"].tap()
        if firstTime {
            waitFor(app.buttons["camera.continue"])
            snapshot("03-camera-explanation")
            app.buttons["camera.continue"].tap()
            answerSystemAlert(allow: true)
        }
        waitFor(app.buttons["camera.shutter"])
        app.buttons["camera.shutter"].tap()
        waitFor(app.buttons["camera.card.done"])
        snapshot("04-sighting-card")
        XCTAssertTrue(app.descendants(matching: .any)["camera.card.saved"].exists)
        app.buttons["camera.card.done"].tap()
        app.buttons["camera.closeButton"].tap()
        waitFor(app.buttons["walk.finish"])
    }

    // MARK: Outcomes (section 7.7)

    func testCompletedWalkWithASighting() {
        app.resetAuthorizationStatus(for: .camera)
        launch(script: "w100000")
        waitFor(app.buttons["home.start"])
        snapshot("01-home")
        app.buttons["home.start"].tap()
        waitFor(app.buttons["walk.camera"])
        snapshot("02-walk-in-progress")
        XCTAssertEqual(app.descendants(matching: .any)["walk.sightingCount"].label, "No Sightings yet")

        takeSighting(firstTime: true)
        XCTAssertEqual(app.descendants(matching: .any)["walk.sightingCount"].label, "1 Sighting")

        waitFor(app.descendants(matching: .any)["walk.barMet"], timeout: 20)
        snapshot("06-walk-bar-met")
        app.buttons["walk.finish"].tap() // both conditions met: no confirmation
        waitFor(app.staticTexts["finish.title"])
        snapshot("07-finish-completed")
        XCTAssertEqual(app.staticTexts["finish.title"].label, "Completed Walk!")
        app.buttons["finish.home"].tap()
        waitFor(app.buttons["home.start"])
    }

    func testStandingStillEndsTheWalkItself() {
        launch(script: "s100000")
        app.buttons["home.start"].tap()
        waitFor(app.staticTexts["finish.title"], timeout: 20)
        XCTAssertEqual(app.staticTexts["finish.title"].label, "Unfinished Walk")
        snapshot("08-finish-ended-itself")
        let lines = app.staticTexts.allElementsBoundByIndex.map { $0.label }.joined(separator: " ")
        XCTAssertTrue(lines.contains("ended itself"), lines)
        XCTAssertTrue(lines.contains("0 of 10 walking minutes"), lines)
    }

    func testEnoughWalkingWithoutASightingIsUnfinished() {
        launch(script: "w720")
        app.buttons["home.start"].tap()
        waitFor(app.staticTexts["finish.title"], timeout: 40)
        snapshot("09-finish-no-sighting")
        let lines = app.staticTexts.allElementsBoundByIndex.map { $0.label }.joined(separator: " ")
        XCTAssertTrue(lines.contains("needs a Sighting to count"), lines)
        XCTAssertTrue(lines.contains("ended itself"), lines)
    }

    func testFinishEarlyDefaultsToKeepWalking() {
        launch(script: "w100000", timeScale: 1)
        app.buttons["home.start"].tap()
        waitFor(app.buttons["walk.finish"])
        app.buttons["walk.finish"].tap()

        let alert = app.alerts.firstMatch
        waitFor(alert)
        XCTAssertTrue(alert.staticTexts["You still need 10 more walking minutes and a Sighting for a Completed Walk."].exists)
        snapshot("05-finish-confirmation")
        alert.buttons["Keep walking"].firstMatch.tap()
        XCTAssertTrue(app.buttons["walk.finish"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.staticTexts["finish.title"].exists)

        app.buttons["walk.finish"].tap()
        waitFor(app.alerts.firstMatch)
        app.alerts.firstMatch.buttons["Finish anyway"].firstMatch.tap()
        waitFor(app.staticTexts["finish.title"])
        XCTAssertEqual(app.staticTexts["finish.title"].label, "Unfinished Walk")
        snapshot("14-finish-short")
    }

    // MARK: Permissions

    func testFirstStartExplainsMotionBeforeThePrompt() {
        launch(script: "w100000", extra: ["-TGMotionAuthorization", "notDetermined", "-TGMotionPromptAnswer", "authorized"])
        app.buttons["home.start"].tap()
        waitFor(app.staticTexts["Touch Grass counts real walking"])
        snapshot("10-motion-explanation")
        app.buttons["motion.continue"].tap()
        waitFor(app.buttons["walk.finish"])
    }

    func testDeniedMotionStartsNothing() {
        launch(script: "w100000", extra: ["-TGMotionAuthorization", "denied"])
        app.buttons["home.start"].tap()
        waitFor(app.staticTexts["Motion access is off"])
        snapshot("11-motion-denied")
        XCTAssertTrue(app.buttons["motion.openSettings"].exists)
        app.buttons["motion.close"].tap()
        waitFor(app.buttons["home.start"])
        XCTAssertFalse(app.buttons["home.backToWalk"].exists)
    }

    func testDeniedCameraKeepsTheWalkGoing() {
        app.resetAuthorizationStatus(for: .camera)
        launch(script: "w100000", timeScale: 1)
        app.buttons["home.start"].tap()
        waitFor(app.buttons["walk.camera"])
        app.buttons["walk.camera"].tap()
        waitFor(app.buttons["camera.continue"])
        app.buttons["camera.continue"].tap()
        answerSystemAlert(allow: false)
        waitFor(app.staticTexts["Camera access is off"])
        snapshot("12-camera-denied")
        XCTAssertTrue(app.buttons["camera.openSettings"].exists)
        app.buttons["camera.close"].tap()
        waitFor(app.buttons["walk.finish"])
        XCTAssertEqual(app.descendants(matching: .any)["walk.status"].label, "Walking - minutes are counting")
    }

    // MARK: Survival (WALK-14)

    func testWalkSurvivesTermination() {
        launch(script: "w100000")
        app.buttons["home.start"].tap()
        let minutes = app.staticTexts["walk.minutes"]
        waitFor(minutes)
        let reachedThree = NSPredicate { _, _ in (Int(minutes.label) ?? 0) >= 3 }
        wait(for: [XCTNSPredicateExpectation(predicate: reachedThree, object: nil)], timeout: 15)

        app.terminate()
        launch(script: "w100000", reset: false)
        waitFor(app.staticTexts["walk.minutes"])
        XCTAssertGreaterThanOrEqual(Int(app.staticTexts["walk.minutes"].label) ?? 0, 3)

        app.buttons["walk.minimize"].tap()
        waitFor(app.buttons["home.backToWalk"])
        snapshot("13-home-back-to-walk")
        app.buttons["home.backToWalk"].tap()
        waitFor(app.buttons["walk.finish"])
    }
}
