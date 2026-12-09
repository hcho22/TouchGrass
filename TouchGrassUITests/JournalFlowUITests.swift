import XCTest

/// End-to-end Journal, Walked-day, and Photos flows in the simulator (M3), driven by the debug build's seeded
/// Journal, scripted motion, accelerated clock, generated camera images, and a stand-in Photos library.
///
/// Every tap waits for its destination screen's own element first, so a slow transition never taps the screen
/// before it.
@MainActor
final class JournalFlowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(
        seed: Bool = true, photos: String = "notDetermined", photosAnswer: String = "granted", clockStart: String = UITestClock.noonToday,
        extra: [String] = []
    ) {
        app.launchArguments = [
            "-TGOnboarded", "YES", "-TGMotionScript", "w100000", "-TGTimeScale", "60", "-TGClockStart", clockStart, "-TGSimulatedCamera", "YES", "-TGResetState", "YES",
            "-TGFakePhotoLibrary", photos, "-TGFakePhotoLibraryAnswer", photosAnswer,
        ] + (seed ? ["-TGSeedJournal", "YES"] : []) + extra + Self.appearanceArguments
        app.launch()
    }

    /// Screenshot runs at the largest text size pass `TEST_RUNNER_TG_CONTENT_SIZE` to `xcodebuild`.
    private static var appearanceArguments: [String] {
        guard let size = ProcessInfo.processInfo.environment["TG_CONTENT_SIZE"], !size.isEmpty else { return [] }
        return ["-UIPreferredContentSizeCategoryName", size]
    }

    private func waitFor(_ element: XCUIElement, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "\(element) did not appear", file: file, line: line)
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

    /// The calendar cell of the date `daysAgo` days before today.
    private func dayCell(daysAgo: Int) -> XCUIElement {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let date = calendar.date(byAdding: .day, value: -daysAgo, to: Date())!
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let id = String(format: "journal.day.%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
        return app.buttons[id]
    }

    /// Moves the calendar to the month of the date `daysAgo` days before today.
    private func showMonth(daysAgo: Int) {
        let cell = dayCell(daysAgo: daysAgo)
        for direction in ["journal.previousMonth", "journal.nextMonth"] {
            let button = app.buttons[direction]
            while !cell.exists, button.isEnabled { button.tap() }
        }
        waitFor(cell)
    }

    private func openJournal() {
        waitFor(app.buttons["home.journal"], timeout: 15)
        app.buttons["home.journal"].tap()
        waitFor(element("journal.calendar"))
    }

    /// Taps a switch itself rather than the middle of its row, which may be its text.
    private func tapSwitch(_ toggle: XCUIElement) {
        let inner = toggle.switches.firstMatch
        (inner.exists ? inner : toggle).tap()
    }

    private func goBack() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
    }

    private func allowCameraIfAsked() {
        let continueButton = app.buttons["camera.continue"]
        guard continueButton.waitForExistence(timeout: 3) else { return }
        continueButton.tap()
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        if alert.waitForExistence(timeout: 5) {
            alert.buttons.allElementsBoundByIndex.first { $0.label == "Allow" || $0.label == "OK" }?.tap()
        }
    }

    // MARK: Calendar and day view (M3-T4, M3-T5)

    func testTheCalendarShowsWalkedDaysWithTheirFavouriteSightings() {
        launch()
        openJournal()
        // JRNL-01: the panel starts on the most recent Walked day, with its default Favourite Sighting: the
        // earliest from the date's Completed Walks (JRNL-06).
        waitFor(element("journal.panel.favourite"))
        XCTAssertEqual(element("journal.panel.favourite").label, "Favourite Sighting: grumpy penguin")
        XCTAssertTrue(dayCell(daysAgo: 1).label.contains(", Walked day"))
        snapshot("50-journal-calendar")

        // JRNL-05: a date with only an Unfinished Walk is not a Walked day.
        showMonth(daysAgo: 3)
        XCTAssertTrue(dayCell(daysAgo: 3).label.contains("Unfinished Walks only"))
        XCTAssertFalse(dayCell(daysAgo: 3).label.contains(", Walked day"))
        // JRNL-07: a Walked day whose Sightings were all deleted keeps its leaf placeholder.
        showMonth(daysAgo: 6)
        XCTAssertTrue(dayCell(daysAgo: 6).label.contains("no Sightings left"))
        dayCell(daysAgo: 6).tap()
        waitFor(element("journal.panel.message"))
        XCTAssertFalse(element("day.view").exists, "a date without Sightings has no day view")
        snapshot("51-journal-walked-day-without-sightings")

        // JRNL-02: back to the first month with a Walk, and never past the current month.
        let previous = app.buttons["journal.previousMonth"]
        while previous.isEnabled { previous.tap() }
        XCTAssertTrue(dayCell(daysAgo: 33).exists)
        snapshot("52-journal-first-month")
        let next = app.buttons["journal.nextMonth"]
        while next.isEnabled { next.tap() }
        XCTAssertTrue(dayCell(daysAgo: 0).exists)
        XCTAssertFalse(next.isEnabled)

        // JRNL-04: one tap switches to the grid of every Sighting, including the Unfinished Walks'.
        app.segmentedControls["journal.mode"].buttons["All Sightings"].tap()
        let cells = app.buttons.matching(identifier: "journal.sighting")
        waitFor(cells.firstMatch)
        if Self.appearanceArguments.isEmpty {
            XCTAssertEqual(cells.count, 13) // at the largest text sizes the grid only builds the cells on screen
        }
    }

    func testTheDayViewGroupsByWalkAndPicksAnotherFavourite() {
        launch()
        openJournal()
        showMonth(daysAgo: 8)
        // The date with two Completed Walks: the Walker picked the later Walk's Sighting (OQ-17).
        dayCell(daysAgo: 8).tap()
        waitFor(element("day.view"))
        XCTAssertEqual(app.otherElements.matching(identifier: "day.walk").count, 2) // JRNL-03
        snapshot("53-day-view")
        let favourite = app.images["day.isFavourite"]
        for _ in 0..<4 where !favourite.exists { app.swipeUp() }
        XCTAssertEqual(app.images.matching(identifier: "day.isFavourite").count, 1)
        goBack()
        waitFor(element("journal.panel.favourite"))
        XCTAssertEqual(element("journal.panel.favourite").label, "Favourite Sighting: moon wearing a hat")

        // The most recent Walked day: pick its last Sighting instead of the default (JRNL-06).
        showMonth(daysAgo: 1)
        dayCell(daysAgo: 1).tap()
        waitFor(element("day.view"))
        let stars = app.buttons.matching(identifier: "day.makeFavourite")
        if Self.appearanceArguments.isEmpty {
            XCTAssertEqual(stars.count, 2)
        } else {
            // At the largest text sizes the grid only builds the Sightings on screen: bring the last one up.
            for _ in 0..<3 { app.swipeUp() }
        }
        stars.element(boundBy: stars.count - 1).tap()
        waitFor(app.images["day.isFavourite"])
        goBack()
        waitFor(element("journal.panel.favourite"))
        XCTAssertEqual(element("journal.panel.favourite").label, "Favourite Sighting, no Lookalike")
    }

    // MARK: Sighting detail (M3-T2, M3-T3, M3-T6)

    func testTheDetailScreenSavesToPhotosAgainAndAgain() {
        launch()
        openJournal()
        dayCell(daysAgo: 1).tap()
        waitFor(element("day.view"))
        app.buttons.matching(identifier: "day.sighting").element(boundBy: 1).tap()
        waitFor(element("sighting.photo"))
        // JRNL-08: outcome, date, the Lookalike editor, Save to Photos, delete, and Make Favourite.
        XCTAssertEqual(element("sighting.outcome").label, "Completed Walk")
        XCTAssertTrue(app.buttons["sighting.makeFavourite"].exists)
        XCTAssertTrue(app.buttons["sighting.delete"].exists)
        XCTAssertEqual(element("sighting.lookalike").value as? String, "a dragon taking a nap 🐉")
        snapshot("54-sighting-detail")

        // PERM-05: the first save explains, then asks iOS for add-only access.
        app.buttons["sighting.saveToPhotos"].tap()
        waitFor(app.buttons["photos.continue"])
        snapshot("55-photos-explanation")
        app.buttons["photos.continue"].tap()
        waitFor(element("toast")) // JRNL-09: confirmed
        XCTAssertEqual(element("toast").label, "Saved to Photos")
        snapshot("56-saved-to-photos")
        let toast = element("toast")
        XCTAssertTrue(toast.waitForNonExistence(timeout: 6))
        // Saving the same Sighting again is allowed, without asking again.
        app.buttons["sighting.saveToPhotos"].tap()
        waitFor(element("toast"))
        XCTAssertFalse(app.buttons["photos.continue"].exists)

        // SIGHT-07: a Lookalike added to a Sighting from an earlier date, which then becomes the Favourite.
        goBack()
        waitFor(element("day.view"))
        app.buttons.matching(identifier: "day.sighting").element(boundBy: 2).tap()
        let field = element("sighting.lookalike")
        waitFor(field)
        XCTAssertEqual(field.value as? String, "") // no Lookalike yet
        field.tap()
        field.typeText("a cloud of bees")
        app.buttons["sighting.makeFavourite"].tap()
        waitFor(element("sighting.isFavourite"))
        goBack()
        waitFor(element("day.view"))
        goBack()
        waitFor(element("journal.panel.favourite"))
        XCTAssertEqual(element("journal.panel.favourite").label, "Favourite Sighting: a cloud of bees")
    }

    func testSaveToPhotosExplainsWhenAccessIsOff() {
        launch(photos: "denied")
        openJournal()
        dayCell(daysAgo: 1).tap()
        waitFor(element("day.view"))
        app.buttons.matching(identifier: "day.sighting").element(boundBy: 0).tap()
        waitFor(app.buttons["sighting.saveToPhotos"])
        app.buttons["sighting.saveToPhotos"].tap()
        waitFor(app.buttons["photos.openSettings"]) // PERM-05: an explanation with a Settings link
        snapshot("57-photos-denied")
        app.buttons["photos.close"].tap()
        waitFor(element("sighting.photo"))
        XCTAssertFalse(element("toast").exists)
    }

    func testDeletingTheFavouriteKeepsTheWalkedDay() {
        launch()
        openJournal()
        showMonth(daysAgo: 2)
        dayCell(daysAgo: 2).tap()
        waitFor(element("day.view"))
        app.buttons["day.sighting"].tap()
        waitFor(app.buttons["sighting.delete"])
        app.buttons["sighting.delete"].tap()
        let confirm = app.buttons["Delete Sighting"]
        waitFor(confirm)
        confirm.tap()
        waitFor(element("day.view"))
        XCTAssertFalse(app.buttons["day.sighting"].exists)
        goBack()
        // SIGHT-11, JRNL-07: still a Walked day, now with the leaf placeholder.
        waitFor(element("journal.calendar"))
        showMonth(daysAgo: 2)
        XCTAssertTrue(dayCell(daysAgo: 2).label.contains(", Walked day"))
        XCTAssertTrue(dayCell(daysAgo: 2).label.contains("no Sightings left"))
    }

    // MARK: Home, auto-save, and the Lookalike on the card (M3-T2, M3-T6, M3-T7)

    func testAutoSaveAndTheLookalikeOnTheCardThenTodayIsAWalkedDay() {
        app.resetAuthorizationStatus(for: .camera)
        launch(seed: false)
        waitFor(element("home.today"), timeout: 15)
        XCTAssertEqual(element("home.today.title").label, "Today's Walk is still out there")
        snapshot("60-home-not-yet")

        // JRNL-10: auto-save is off by default; turning it on explains and asks for add-only access.
        app.buttons["home.settings"].tap()
        let toggle = app.switches["settings.autoSave"]
        waitFor(toggle)
        XCTAssertEqual(toggle.value as? String, "0")
        snapshot("61-settings-auto-save-off")
        tapSwitch(toggle)
        waitFor(app.buttons["photos.continue"])
        app.buttons["photos.continue"].tap()
        waitFor(toggle)
        XCTAssertTrue(toggle.waitForValue("1"))
        snapshot("62-settings-auto-save-on")
        goBack()

        waitFor(app.buttons["home.start"])
        app.buttons["home.start"].tap()
        waitFor(app.buttons["walk.camera"])
        app.buttons["walk.camera"].tap()
        allowCameraIfAsked()
        waitFor(app.buttons["camera.shutter"])
        app.buttons["camera.shutter"].tap()
        waitFor(app.buttons["camera.card.done"])
        waitFor(element("camera.card.autoSave")) // section 7.5: also added to Photos
        XCTAssertEqual(element("camera.card.autoSave").label, "Also saved to Photos")
        // SIGHT-07: a Lookalike right on the post-capture card.
        let field = element("camera.card.lookalike")
        field.tap()
        field.typeText("puddle with opinions")
        snapshot("63-sighting-card-lookalike")
        app.buttons["camera.card.done"].tap()
        waitFor(app.buttons["camera.closeButton"])
        app.buttons["camera.closeButton"].tap()
        waitFor(element("walk.barMet"), timeout: 20)
        app.buttons["walk.finish"].tap()
        waitFor(app.buttons["finish.home"])
        app.buttons["finish.home"].tap()

        // WALK-13: the day is done, and Start stays available.
        waitFor(app.buttons["home.start"])
        XCTAssertEqual(element("home.today.title").label, "Today is a Walked day")
        snapshot("64-home-walked-day")
        app.buttons["home.journal"].tap()
        waitFor(element("journal.panel.favourite"))
        XCTAssertEqual(element("journal.panel.favourite").label, "Favourite Sighting: puddle with opinions")
    }

    func testAutoSaveStaysOffWhenPhotosAccessIsDenied() {
        launch(seed: false, photosAnswer: "denied")
        waitFor(app.buttons["home.settings"], timeout: 15)
        app.buttons["home.settings"].tap()
        let toggle = app.switches["settings.autoSave"]
        waitFor(toggle)
        tapSwitch(toggle)
        waitFor(app.buttons["photos.continue"])
        app.buttons["photos.continue"].tap()
        waitFor(app.buttons["photos.openSettings"]) // PERM-05
        snapshot("65-auto-save-denied")
        app.buttons["photos.close"].tap()
        waitFor(toggle)
        XCTAssertEqual(toggle.value as? String, "0")
    }

    // MARK: A Walk across midnight (M3-T1, M3-T7)

    func testAWalkAcrossMidnightCountsForTheDateItStarted() {
        app.resetAuthorizationStatus(for: .camera)
        app.launchEnvironment["TZ"] = "Europe/London"
        // 30 minutes before midnight at 60 times real speed: 30 seconds to start the Walk, which a slow CI
        // simulator needs (launch to the Start tap alone has taken 13 seconds there).
        launch(seed: false, clockStart: "2026-12-06T23:30:00Z")
        waitFor(app.buttons["home.start"], timeout: 15)
        app.buttons["home.start"].tap()
        waitFor(app.buttons["walk.minimize"])
        app.buttons["walk.minimize"].tap()
        waitFor(app.buttons["home.backToWalk"])

        // DAY-03: after midnight Home attributes the Walk to the date it started.
        let title = element("home.today.title")
        XCTAssertTrue(title.waitForLabel("This Walk counts for Sunday", timeout: 60))
        snapshot("66-home-walk-across-midnight")

        app.buttons["home.backToWalk"].tap()
        waitFor(app.buttons["walk.camera"])
        app.buttons["walk.camera"].tap()
        allowCameraIfAsked()
        waitFor(app.buttons["camera.shutter"])
        app.buttons["camera.shutter"].tap()
        waitFor(app.buttons["camera.card.done"])
        app.buttons["camera.card.done"].tap()
        waitFor(app.buttons["camera.closeButton"])
        app.buttons["camera.closeButton"].tap()
        waitFor(element("walk.barMet"), timeout: 20)
        app.buttons["walk.finish"].tap()
        waitFor(app.buttons["finish.home"])
        app.buttons["finish.home"].tap()

        // The Completed Walk made Sunday the Walked day; Monday still needs its own Walk.
        waitFor(app.buttons["home.start"])
        XCTAssertEqual(title.label, "Today's Walk is still out there")
        app.buttons["home.journal"].tap()
        waitFor(element("journal.calendar"))
        XCTAssertTrue(app.buttons["journal.day.2026-12-06"].label.contains(", Walked day"))
        XCTAssertFalse(app.buttons["journal.day.2026-12-07"].label.contains(", Walked day"))
        snapshot("67-journal-walk-across-midnight")
    }
}

private extension XCUIElement {
    func waitForLabel(_ label: String, timeout: TimeInterval) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", label), object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    func waitForValue(_ value: String, timeout: TimeInterval = 5) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
