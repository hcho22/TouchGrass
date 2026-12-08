import XCTest

/// The settled edge cases end to end (M6-T6), each on an injected clock and time zone: `-TGClockStart` and
/// `-TGTimeScale` set the app clock, the `TZ` environment variable the time zone at launch, and `-TGTimeZoneChange`
/// moves the app to another time zone at an instant of that clock, as iOS does when the phone travels.
///
/// Every tap waits for its destination screen's own element first, so a slow transition never taps the screen before it.
final class EdgeCaseUITests: M5UITestCase {
    /// Launches onboarded at `clockStart` in `zone`, with scripted walking, generated camera images, and notifications
    /// allowed, optionally with a history of dates ending yesterday (see `ProgressSeed`).
    private func launch(
        at clockStart: String,
        in zone: String,
        timeScale: Int = 60,
        history: String? = nil,
        reset: Bool = true,
        waitForHome: Bool = true,
        extra: [String] = []
    ) {
        // Another suite may have left camera access denied on this simulator; a fresh install asks again.
        if reset { app.resetAuthorizationStatus(for: .camera) }
        app.launchEnvironment["TZ"] = zone
        app.launchArguments = [
            "-TGOnboarded", "YES", "-TGPlantName", "Fern", "-TGMotionScript", "w100000", "-TGSimulatedCamera", "YES",
            "-TGFakeNotifications", "granted", "-TGClockStart", clockStart, "-TGTimeScale", String(timeScale),
        ] + (reset ? ["-TGResetState", "YES"] : []) + (history.map { ["-TGSeedProgress", $0] } ?? []) + extra
            + Self.contentSizeArguments
        app.launch()
        if waitForHome { waitFor(app.buttons["home.plant"], timeout: 20) }
    }

    private func value(_ identifier: String) -> String {
        element(identifier).value as? String ?? ""
    }

    private func waitUntil(
        _ timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line, _ condition: () -> Bool
    ) {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition(), Date() < deadline { RunLoop.current.run(until: Date().addingTimeInterval(0.25)) }
        XCTAssertTrue(condition(), "condition not met in \(timeout) s", file: file, line: line)
    }

    private func goBack() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
    }

    /// Takes one Sighting from the Walk screen and returns to it, optionally giving it a Lookalike on the card.
    private func takeSighting(lookalike: String? = nil) {
        waitFor(app.buttons["walk.camera"])
        app.buttons["walk.camera"].tap()
        allowCameraIfAsked()
        waitFor(app.buttons["camera.shutter"])
        app.buttons["camera.shutter"].tap()
        waitFor(app.buttons["camera.card.done"])
        if let lookalike {
            let field = element("camera.card.lookalike")
            field.tap()
            field.typeText(lookalike)
        }
        app.buttons["camera.card.done"].tap()
        waitFor(app.buttons["camera.closeButton"])
        app.buttons["camera.closeButton"].tap()
        waitFor(app.buttons["walk.finish"])
    }

    /// Takes a Completed Walk from Home and returns to Home.
    private func takeCompletedWalk(sightings: Int = 1) {
        waitFor(app.buttons["home.start"])
        app.buttons["home.start"].tap()
        for _ in 0..<sightings { takeSighting() }
        waitFor(element("walk.barMet"), timeout: 60)
        app.buttons["walk.finish"].tap()
        waitFor(app.buttons["finish.home"])
        XCTAssertEqual(app.staticTexts["finish.title"].label, "Completed Walk!")
        app.buttons["finish.home"].tap()
        waitFor(app.buttons["home.plant"])
    }

    private func openJournal() {
        app.buttons["home.journal"].tap()
        waitFor(element("journal.calendar"))
    }

    private func openFieldLog() -> [String] {
        app.buttons["home.fieldLog"].tap()
        waitFor(element("fieldLog.authorization"))
        let first = element("fieldLog.reminder")
        var swipes = 0
        while !(first.exists && first.isHittable), !element("fieldLog.reminders.none").exists, swipes < 12 {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        snapshot("field-log-reminders")
        waitFor(first)
        let labels = app.descendants(matching: .any).matching(identifier: "fieldLog.reminder").allElementsBoundByIndex.map(\.label)
        app.navigationBars.buttons["Done"].tap()
        waitFor(app.buttons["home.plant"])
        return labels
    }

    // MARK: DAY-03: a Walk crossing midnight counts for its start date

    func testAWalkCrossingMidnightInTokyoCountsForItsStartDate() {
        // 23:30 on Sunday 6 December in Tokyo, 9 hours ahead of UTC, so no date here lines up with UTC's.
        launch(at: "2026-12-06T14:30:00Z", in: "Asia/Tokyo")
        app.buttons["home.start"].tap()
        waitFor(app.buttons["walk.minimize"])
        app.buttons["walk.minimize"].tap()
        waitFor(app.buttons["home.backToWalk"])
        let title = element("home.today.title")
        waitUntil(60) { title.label == "This Walk counts for Sunday" }

        // The Sighting and the bar come after midnight; the Walk still belongs to Sunday.
        app.buttons["home.backToWalk"].tap()
        takeSighting()
        waitFor(element("walk.barMet"), timeout: 60)
        app.buttons["walk.finish"].tap()
        waitFor(app.buttons["finish.home"])
        XCTAssertEqual(element("finish.streak").label, "1, Streak")
        app.buttons["finish.home"].tap()

        waitFor(app.buttons["home.start"])
        XCTAssertEqual(title.label, "Today's Walk is still out there") // Monday needs its own Walk
        XCTAssertEqual(value("home.streak"), "1")
        openJournal()
        XCTAssertTrue(app.buttons["journal.day.2026-12-06"].label.contains(", Walked day"))
        XCTAssertFalse(app.buttons["journal.day.2026-12-07"].label.contains(", Walked day"))
        snapshot("m6-01-journal-walk-across-midnight-tokyo")
    }

    // MARK: DAY-05, DAY-08, REM-08: a time-zone change

    func testATimeZoneChangeKeepsPastWalkedDaysAndFollowsTheNewLocalClock() {
        // 22:00 on Sunday 6 December at UTC-12. At 23:30 there the phone moves to Kiritimati, UTC+14, where it is
        // already 01:30 on Tuesday 8 December: Monday 7 December is jumped over entirely.
        launch(
            at: "2026-12-07T10:00:00Z", in: "Etc/GMT+12", history: "w3",
            extra: ["-TGTimeZoneChange", "Pacific/Kiritimati@2026-12-07T11:30:00Z"]
        )
        XCTAssertEqual(value("home.streak"), "3")
        takeCompletedWalk()
        let title = element("home.today.title")
        XCTAssertEqual(title.label, "Today is a Walked day")
        XCTAssertEqual(value("home.streak"), "4")
        XCTAssertTrue(openFieldLog().first?.contains("2026-12-07 08:00") == true, "the next reminder is Monday at 8:00")

        // DAY-05: the current date follows the new zone at once.
        waitUntil(150) { title.label == "Today's Walk is still out there" }
        snapshot("m6-02-home-after-time-zone-change")
        // DAY-08: the jumped-over Monday is not missed, so the Streak stands, nothing wilts, and there is nothing to cover.
        XCTAssertEqual(value("home.streak"), "4")
        XCTAssertFalse(element("home.freezeBanner").exists)
        XCTAssertFalse(app.buttons["home.plant"].label.contains("Wilting"), app.buttons["home.plant"].label)

        // REM-08: the reminders follow the picked time on the new local clock, starting with Tuesday at 8:00.
        let reminders = openFieldLog()
        XCTAssertTrue(reminders.first?.contains("2026-12-08 08:00") == true, "\(reminders)")
        XCTAssertFalse(reminders.contains { $0.contains("2026-12-07") }, "\(reminders)")

        // DAY-02: Sunday stays a Walked day; Monday was never shown here, so it is not marked at all.
        openJournal()
        XCTAssertTrue(app.buttons["journal.day.2026-12-06"].label.contains(", Walked day"))
        XCTAssertFalse(app.buttons["journal.day.2026-12-07"].label.contains(", Walked day"))
        snapshot("m6-03-journal-after-time-zone-change")
    }

    // MARK: FRZ-05, FRZ-08: Streak Freeze deadlines

    func testTwoConsecutiveMissedDatesAreEachCoveredBeforeTheirOwnDeadline() {
        // 23:55 on Wednesday 9 December in London, 6 times real speed: 14 Walked days hold 2 Streak Freezes, and
        // Tuesday was missed, so it can be covered until midnight.
        launch(at: "2026-12-09T23:55:00Z", in: "Europe/London", timeScale: 6, history: "w14 m1")
        let banner = element("home.freezeBanner")
        waitFor(banner)
        XCTAssertTrue(app.staticTexts["Tuesday can still be covered"].exists)
        XCTAssertEqual(value("home.freezes"), "2 Streak Freezes held, of 2 at most")
        spendFromBanner()
        waitUntil { !banner.exists }
        XCTAssertEqual(value("home.streak"), "14")

        // At midnight Wednesday is missed too, and has its own deadline: the end of Thursday.
        waitFor(app.staticTexts["Wednesday can still be covered"], timeout: 90)
        XCTAssertEqual(value("home.streak"), "14")
        snapshot("m6-04-home-second-missed-date")
        spendFromBanner()
        waitUntil { !banner.exists }
        XCTAssertEqual(value("home.streak"), "14")
        XCTAssertEqual(value("home.freezes"), "0 Streak Freezes held, of 2 at most")
        XCTAssertFalse(app.buttons["home.plant"].label.contains("Wilting"), app.buttons["home.plant"].label)

        openJournal()
        for date in ["2026-12-08", "2026-12-09"] {
            XCTAssertTrue(app.buttons["journal.day.\(date)"].label.contains("Covered by a Streak Freeze"), date)
        }
    }

    func testTheFirstDeadlinePassingUncoveredBreaksTheStreak() {
        // 23:57:30 on Wednesday 9 December in London, 6 times real speed: Tuesday's deadline is 25 seconds away.
        launch(at: "2026-12-09T23:57:30Z", in: "Europe/London", timeScale: 6, history: "w14 m1")
        waitFor(element("home.freezeBanner"))
        XCTAssertEqual(value("home.streak"), "14")

        // At midnight Tuesday's deadline passes uncovered: the Streak breaks then, even though Wednesday, missed at the
        // same moment, still had a day to go, and both Streak Freezes stay held.
        waitUntil(90) { self.value("home.streak") == "0" }
        XCTAssertFalse(element("home.freezeBanner").exists)
        XCTAssertEqual(value("home.freezes"), "2 Streak Freezes held, of 2 at most")
        XCTAssertTrue(app.buttons["home.plant"].label.hasSuffix("Wilting"), app.buttons["home.plant"].label)
        snapshot("m6-05-home-after-first-deadline")
    }

    private func spendFromBanner() {
        app.buttons["home.freezeBanner.spend"].tap()
        let alert = app.alerts.firstMatch
        waitFor(alert)
        alert.buttons["Spend a Streak Freeze"].firstMatch.tap()
    }

    // MARK: WALK-10, SIGHT-11: Sightings outlive Unfinished Walks, and Walked days outlive their Sightings

    func testAnUnfinishedWalkKeepsItsSightingAndAWalkedDayKeepsGoingWithoutItsSightings() {
        // Noon in London at 12 times real speed, so a Walk can be finished well before 10 walking minutes.
        launch(at: "2026-12-06T12:00:00Z", in: "Europe/London", timeScale: 12)
        app.buttons["home.start"].tap()
        takeSighting(lookalike: "sleepy dragon")
        app.buttons["walk.finish"].tap()
        let finishAnyway = app.buttons.matching(identifier: "walk.confirm.finishAnyway").firstMatch
        waitFor(finishAnyway)
        finishAnyway.tap()
        waitFor(app.buttons["finish.home"])
        XCTAssertEqual(app.staticTexts["finish.title"].label, "Unfinished Walk")
        app.buttons["finish.home"].tap()

        // WALK-10: the Sighting stays in the Journal, and the date is not a Walked day.
        openJournal()
        let sunday = app.buttons["journal.day.2026-12-06"]
        XCTAssertFalse(sunday.label.contains(", Walked day"), sunday.label)
        app.segmentedControls["journal.mode"].buttons["All Sightings"].tap()
        waitFor(element("journal.grid"))
        XCTAssertEqual(app.buttons.matching(identifier: "journal.sighting").count, 1)
        goBack()

        // A Completed Walk with two Sightings makes Sunday a Walked day.
        takeCompletedWalk(sightings: 2)
        XCTAssertEqual(value("home.streak"), "1")

        // SIGHT-11: deleting every Sighting of the Completed Walk keeps the Walked day and the Streak.
        openJournal()
        sunday.tap()
        waitFor(element("day.view"))
        // Open each Sighting in turn and delete the ones from the Completed Walk.
        var index = 0
        while index < app.buttons.matching(identifier: "day.sighting").count {
            app.buttons.matching(identifier: "day.sighting").element(boundBy: index).tap()
            waitFor(app.buttons["sighting.delete"])
            if element("sighting.outcome").label.hasPrefix("Completed Walk") {
                app.buttons["sighting.delete"].tap()
                let confirm = app.buttons["Delete Sighting"]
                waitFor(confirm)
                confirm.tap()
            } else {
                goBack()
                index += 1
            }
            waitFor(element("day.view"))
        }
        snapshot("m6-06-day-view-after-deleting")
        XCTAssertEqual(app.buttons.matching(identifier: "day.sighting").count, 1) // the Unfinished Walk's stays
        goBack()
        waitFor(element("journal.calendar"))
        XCTAssertTrue(sunday.label.contains(", Walked day"), sunday.label)
        goBack()
        waitFor(app.buttons["home.plant"])
        XCTAssertEqual(element("home.today.title").label, "Today is a Walked day")
        XCTAssertEqual(value("home.streak"), "1")
    }

    // MARK: HON-01, HON-02, PERM-02: Honour Walk eligibility and motion denial

    func testMotionDenialNeverOffersAnHonourWalkButTheDeclarationStartsOne() {
        launch(at: "2026-12-06T12:00:00Z", in: "Europe/London", extra: ["-TGMotionAuthorization", "denied"])
        app.buttons["home.start"].tap()
        // HON-02, PERM-02: the explanation with a Settings link, and no Walk of either kind.
        waitFor(app.buttons["motion.openSettings"])
        snapshot("m6-07-motion-denied")
        app.buttons["motion.close"].tap()
        waitFor(app.buttons["home.start"])
        XCTAssertFalse(app.buttons["home.backToWalk"].exists)

        // HON-01, HON-07: with the declaration on, the same iPhone starts an Honour Walk at once.
        app.terminate()
        launch(
            at: "2026-12-06T12:00:00Z", in: "Europe/London",
            extra: ["-TGMotionAuthorization", "denied", "-TGDoesNotWalkOnFoot", "YES"]
        )
        app.buttons["home.start"].tap()
        waitFor(app.buttons["walk.camera"])
        XCTAssertEqual(element("walk.status").label, "Honour Walk: minutes are counting")
        XCTAssertFalse(app.buttons["motion.openSettings"].exists)
    }

    // MARK: REL-02: termination during a Walk loses nothing

    func testTerminatingTheAppDuringAWalkLosesNothing() {
        launch(at: "2026-12-06T12:00:00Z", in: "Europe/London", timeScale: 12, history: "w7")
        // A Streak Freeze spent on tomorrow, then a Walk with a Sighting and its Lookalike, all shown as saved.
        app.buttons["home.plant"].tap()
        waitFor(element("plant.screen"))
        let cover = app.buttons["plant.ahead.cover.2026-12-07"]
        scrollTo(cover)
        waitFor(cover)
        cover.tap()
        let alert = app.alerts.firstMatch
        waitFor(alert)
        alert.buttons["Spend a Streak Freeze"].firstMatch.tap()
        waitFor(app.buttons["plant.ahead.takeBack.2026-12-07"])
        goBack()
        waitFor(app.buttons["home.start"])
        app.buttons["home.start"].tap()
        takeSighting(lookalike: "grumpy penguin")
        XCTAssertEqual(element("walk.sightingCount").label, "1 Sighting")

        // Terminated mid-Walk, as when iOS reclaims memory or the Walker force-quits.
        app.terminate()
        launch(at: "2026-12-06T12:00:00Z", in: "Europe/London", timeScale: 12, history: "w7", reset: false, waitForHome: false)

        // The app opens on the Walk, still in progress with its Sighting, and it completes.
        waitFor(app.buttons["walk.finish"], timeout: 20)
        XCTAssertEqual(element("walk.sightingCount").label, "1 Sighting")
        waitFor(element("walk.barMet"), timeout: 90)
        app.buttons["walk.finish"].tap()
        waitFor(app.buttons["finish.home"])
        XCTAssertEqual(app.staticTexts["finish.title"].label, "Completed Walk!")
        app.buttons["finish.home"].tap()

        // The Lookalike and the Streak Freeze spend are still there.
        openJournal()
        app.segmentedControls["journal.mode"].buttons["All Sightings"].tap()
        waitFor(element("journal.grid"))
        let sighting = app.buttons.matching(identifier: "journal.sighting").firstMatch
        waitFor(sighting)
        XCTAssertEqual(sighting.label, "grumpy penguin")
        goBack()
        app.buttons["home.plant"].tap()
        waitFor(element("plant.screen"))
        let takeBack = app.buttons["plant.ahead.takeBack.2026-12-07"]
        scrollTo(takeBack)
        XCTAssertTrue(takeBack.exists)
        snapshot("m6-08-plant-after-termination")
    }
}
