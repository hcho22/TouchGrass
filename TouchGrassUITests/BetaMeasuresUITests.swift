import XCTest

/// The Beta measures screen end to end (M6-T5, `MEAS-01` to `MEAS-08`, `OQ-31`): Settings opens it, it shows this
/// Walker's measures from a seeded history, and Share these counts offers the counts-only summary to the share sheet.
///
/// The history is 31 dates ending yesterday, the first of them the onboarding date:
/// `w7 f1 w9 u1 m1 w12` is 7 Walked days (a Streak Freeze earned), a date covered by it, 9 Walked days (another
/// earned), a date with only an Unfinished Walk, a date with no Walk, and 12 Walked days.
final class BetaMeasuresUITests: M5UITestCase {
    private func openBetaMeasures() {
        openSettings()
        let row = app.buttons["settings.betaMeasures"]
        scrollTo(row)
        row.tap()
        waitFor(element("beta.measures"))
    }

    /// Screenshot names say the appearance and text size of the run: the simulator's appearance is set outside the test
    /// (`xcrun simctl ui <device> appearance dark` with `TEST_RUNNER_TG_APPEARANCE=dark`).
    private var suffix: String {
        (ProcessInfo.processInfo.environment["TG_APPEARANCE"] == "dark" ? "-dark" : "") + (isLargestText ? "-largest-text" : "")
    }

    /// A measure's label, scrolled into view first: at the largest text sizes the rows run past the screen.
    private func label(_ identifier: String) -> String {
        let row = element(identifier)
        scrollTo(row)
        return row.label
    }

    func testTheBetaMeasuresShowThisWalkersCountsAndShareThem() {
        launch(onboarded: true, extra: ["-TGSeedProgress", "w7 f1 w9 u1 m1 w12", "-TGPlantName", "Fern"])
        openBetaMeasures()

        // MEAS-01 to MEAS-03: Walked days on the onboarding date, on day 7 (covered, so not one), and on day 30.
        XCTAssertTrue(label("beta.activation").hasSuffix(", Yes"), label("beta.activation"))
        XCTAssertTrue(label("beta.day7").hasSuffix(", No"), label("beta.day7"))
        XCTAssertTrue(label("beta.day30").hasSuffix(", Yes"), label("beta.day30"))
        // MEAS-04: 4 full weeks with Walked days so far.
        XCTAssertTrue(label("beta.weekly").contains("the 4 full weeks"), label("beta.weekly"))
        snapshot("m6-beta-measures-top\(suffix)")

        // MEAS-05 to MEAS-08, read in screen order, since scrolling only goes down.
        XCTAssertTrue(label("beta.completed").hasSuffix(", 28 of 29"), label("beta.completed"))
        XCTAssertTrue(label("beta.honour").hasSuffix(", 0 of 28"), label("beta.honour"))
        XCTAssertTrue(label("beta.lookalikes").hasSuffix(", 0 of 0"), label("beta.lookalikes"))
        XCTAssertTrue(label("beta.saves").hasSuffix(", 1 of 2"), label("beta.saves"))

        // OQ-31: the summary holds counts only, and nothing leaves until the Walker picks where it goes.
        let summary = element("beta.summary")
        scrollTo(app.buttons["beta.share"])
        XCTAssertTrue(summary.label.hasPrefix("Touch Grass beta measures, version "), summary.label)
        XCTAssertTrue(summary.label.contains("Missed dates saved: 1 of 2"), summary.label)
        XCTAssertFalse(summary.label.contains("2026"), "the summary holds no dates: \(summary.label)")
        snapshot("m6-beta-measures-share\(suffix)")
        app.buttons["beta.share"].tap()
        let shareSheet = app.otherElements["ActivityListView"].firstMatch
        XCTAssertTrue(shareSheet.waitForExistence(timeout: 10), "the share sheet opens")
        snapshot("m6-beta-measures-share-sheet\(suffix)")
    }

    func testSettingsShowsTheBetaMeasuresRow() {
        launch(onboarded: true)
        openSettings()
        let row = app.buttons["settings.betaMeasures"]
        scrollTo(row)
        XCTAssertTrue(row.exists)
        snapshot("m6-settings-beta-row\(suffix)")
    }
}
