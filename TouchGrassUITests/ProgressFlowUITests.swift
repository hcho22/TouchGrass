import XCTest

/// End-to-end Streak, Streak Freeze, and Plant flows in the simulator (M4), driven by the debug build's seeded
/// history of past dates (`-TGSeedProgress`), scripted motion, accelerated clock, and generated camera images.
///
/// Every tap waits for its destination screen's own element first, so a slow transition never taps the screen
/// before it.
@MainActor
final class ProgressFlowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// Launches with a history of dates ending yesterday, such as `w7 m1` (see `ProgressSeed`).
    private func launch(history: String, extra: [String] = []) {
        app.launchArguments = [
            "-TGOnboarded", "YES", "-TGMotionScript", "w100000", "-TGTimeScale", "60", "-TGClockStart", UITestClock.noonToday, "-TGSimulatedCamera", "YES", "-TGResetState", "YES",
            "-TGSeedProgress", history, "-TGPlantName", "Fern",
        ] + extra + Self.contentSizeArguments
        app.launch()
        waitFor(app.buttons["home.plant"], timeout: 15)
    }

    /// Screenshot runs at the largest text size pass `TEST_RUNNER_TG_CONTENT_SIZE` to `xcodebuild`.
    private static var contentSizeArguments: [String] {
        guard let size = ProcessInfo.processInfo.environment["TG_CONTENT_SIZE"], !size.isEmpty else { return [] }
        return ["-UIPreferredContentSizeCategoryName", size]
    }

    private func waitFor(_ element: XCUIElement, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "\(element) did not appear", file: file, line: line)
    }

    private func waitUntil(_ timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line, _ condition: () -> Bool) {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition(), Date() < deadline { RunLoop.current.run(until: Date().addingTimeInterval(0.2)) }
        XCTAssertTrue(condition(), "condition not met in \(timeout) s", file: file, line: line)
    }

    private func snapshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    private func value(_ identifier: String) -> String {
        element(identifier).value as? String ?? ""
    }

    /// `yyyy-MM-dd` of the date `days` after today on this phone.
    private func date(daysFromToday days: Int) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let date = calendar.date(byAdding: .day, value: days, to: Date())!
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    private func openPlant() {
        app.buttons["home.plant"].tap()
        waitFor(element("plant.screen"))
    }

    private func goBack() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
    }

    private var allText: String {
        app.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " ")
    }

    /// Takes a Completed Walk: a Sighting, then Finish once the bar is met, ending on the finish screen.
    private func takeCompletedWalk() {
        app.buttons["home.start"].tap()
        waitFor(app.buttons["walk.camera"])
        app.buttons["walk.camera"].tap()
        let continueButton = app.buttons["camera.continue"]
        if continueButton.waitForExistence(timeout: 3) {
            continueButton.tap()
            let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
            if alert.waitForExistence(timeout: 5) {
                alert.buttons.allElementsBoundByIndex.first { $0.label == "Allow" || $0.label == "OK" }?.tap()
            }
        }
        waitFor(app.buttons["camera.shutter"])
        app.buttons["camera.shutter"].tap()
        waitFor(app.buttons["camera.card.done"])
        app.buttons["camera.card.done"].tap()
        app.buttons["camera.closeButton"].tap()
        waitFor(element("walk.barMet"), timeout: 30)
        app.buttons["walk.finish"].tap()
        waitFor(app.staticTexts["finish.title"])
    }

    // MARK: Earning (FRZ-01) and the finish screen's progress moments (M4-T7)

    func testTheSeventhWalkedDayEarnsAStreakFreezeAndABonusWalkAddsNothing() {
        launch(history: "w6")
        XCTAssertEqual(value("home.streak"), "6")
        XCTAssertEqual(value("home.freezes"), "0 Streak Freezes held, of 2 at most")
        snapshot("m4-01-home-streak-6")

        takeCompletedWalk()
        waitFor(element("finish.plant"))
        XCTAssertEqual(element("finish.growth").label, "+1, Growth")
        XCTAssertEqual(element("finish.streak").label, "7, Streak")
        XCTAssertEqual(element("finish.newStage").label, "Fern is a seedling now!")
        XCTAssertEqual(element("finish.freezeEarned").label, "You earned a Streak Freeze: your Streak reached 7.")
        snapshot("m4-02-finish-new-walked-day")

        app.buttons["finish.home"].tap()
        waitFor(app.buttons["home.plant"])
        XCTAssertEqual(value("home.streak"), "7")
        XCTAssertEqual(value("home.freezes"), "1 Streak Freeze held, of 2 at most")

        // WALK-13: a second Completed Walk on the same date is a bonus and changes nothing.
        takeCompletedWalk()
        XCTAssertTrue(allText.contains("Today was already a Walked day, so this Walk is a bonus for your Journal."), allText)
        XCTAssertFalse(element("finish.growth").exists)
        XCTAssertFalse(element("finish.plant").exists)
        snapshot("m4-03-finish-bonus-walk")
        app.buttons["finish.home"].tap()
        waitFor(app.buttons["home.plant"])
        XCTAssertEqual(value("home.streak"), "7")
        XCTAssertEqual(value("home.freezes"), "1 Streak Freeze held, of 2 at most")
    }

    // MARK: Spending after a missed date (FRZ-04, FRZ-05, FRZ-10, PLANT-06)

    func testAMissedDateWiltsThePlantAndAStreakFreezeRevivesIt() {
        launch(history: "w7 m1")
        XCTAssertTrue(app.buttons["home.plant"].label.hasSuffix("Wilting"), app.buttons["home.plant"].label)
        waitFor(element("home.freezeBanner"))
        XCTAssertEqual(value("home.streak"), "7") // the missed date can still be covered, so nothing broke yet
        snapshot("m4-04-home-wilting-banner")

        // Nothing is spent without the Walker's confirmation, and "Not now" spends nothing.
        app.buttons["home.freezeBanner.spend"].tap()
        let alert = app.alerts.firstMatch
        waitFor(alert)
        XCTAssertTrue(alert.label.hasPrefix("Cover "), alert.label)
        snapshot("m4-05-spend-confirmation")
        alert.buttons["Not now"].firstMatch.tap()
        waitFor(element("home.freezeBanner"))
        XCTAssertEqual(value("home.freezes"), "1 Streak Freeze held, of 2 at most")

        app.buttons["home.freezeBanner.spend"].tap()
        waitFor(alert)
        alert.buttons["Spend a Streak Freeze"].firstMatch.tap()
        waitUntil { !self.element("home.freezeBanner").exists }
        XCTAssertFalse(app.buttons["home.plant"].label.contains("Wilting"), app.buttons["home.plant"].label)
        XCTAssertEqual(value("home.streak"), "7")
        XCTAssertEqual(value("home.freezes"), "0 Streak Freezes held, of 2 at most")
        snapshot("m4-06-home-revived")

        // FRZ-11: the covered date carries the frost mark in the Journal calendar.
        app.buttons["home.journal"].tap()
        waitFor(element("journal.calendar"))
        let yesterday = app.buttons["journal.day.\(date(daysFromToday: -1))"]
        if !yesterday.exists { app.buttons["journal.previousMonth"].tap() }
        waitFor(yesterday)
        XCTAssertTrue(yesterday.label.contains("Covered by a Streak Freeze"), yesterday.label)
        yesterday.tap()
        waitFor(element("journal.panel.covered"))
        snapshot("m4-07-journal-frost-mark")
    }

    // MARK: A break (STRK-03, PLANT-07, STRK-06)

    func testAnUncoveredMissedDateTakesGrowthBackToTheStartOfItsGrowthStage() {
        // 20 Walked days hold 2 Streak Freezes; two dates go by uncovered, so the first one's deadline passes.
        launch(history: "w20 m2")
        XCTAssertEqual(value("home.streak"), "0")
        XCTAssertFalse(element("home.freezeBanner").exists)
        openPlant()
        XCTAssertEqual(element("plant.stage").label, "Sapling")
        XCTAssertEqual(element("plant.growth").label, "Growth, 14")
        XCTAssertEqual(value("plant.streak"), "0")
        XCTAssertEqual(value("plant.longestStreak"), "20")
        XCTAssertEqual(value("plant.freezes"), "2 Streak Freezes held, of 2 at most")
        XCTAssertTrue(element("plant.wilting.body").exists)
        snapshot("m4-08-plant-after-a-break")
    }

    // MARK: Spending in advance (FRZ-06)

    func testCoveringADateAheadAndTakingItBack() {
        launch(history: "w7")
        openPlant()
        let tomorrow = date(daysFromToday: 1)
        let cover = app.buttons["plant.ahead.cover.\(tomorrow)"]
        waitFor(cover)
        XCTAssertTrue(app.buttons["plant.ahead.cover.\(date(daysFromToday: 6))"].exists)
        XCTAssertFalse(app.buttons["plant.ahead.cover.\(date(daysFromToday: 7))"].exists)
        snapshot("m4-09-plant-cover-ahead")
        cover.tap()
        let alert = app.alerts.firstMatch
        waitFor(alert)
        alert.buttons["Spend a Streak Freeze"].firstMatch.tap()

        let takeBack = app.buttons["plant.ahead.takeBack.\(tomorrow)"]
        waitFor(takeBack)
        XCTAssertEqual(value("plant.freezes"), "0 Streak Freezes held, of 2 at most")
        snapshot("m4-10-plant-covered-ahead")

        takeBack.tap()
        waitFor(alert)
        alert.buttons["Take it back"].firstMatch.tap()
        waitFor(cover)
        XCTAssertEqual(value("plant.freezes"), "1 Streak Freeze held, of 2 at most")
    }
}
