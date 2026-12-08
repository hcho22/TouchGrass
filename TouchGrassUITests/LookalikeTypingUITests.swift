import XCTest

/// Typing a Lookalike on a Sighting detail screen with the day view and the Journal behind it (section 7.6): every
/// keystroke is saved as it is typed, even typed slowly, a one-tap Make Favourite shows at once, and the screens
/// behind show the change when they appear again, including after the app is killed mid-edit.
@MainActor
final class LookalikeTypingUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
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

    private var yesterdayCell: XCUIElement {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let date = calendar.date(byAdding: .day, value: -1, to: Date())!
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return app.buttons[String(format: "journal.day.%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)]
    }

    private func openYesterday() {
        waitFor(app.buttons["home.journal"], timeout: 15)
        app.buttons["home.journal"].tap()
        waitFor(element("journal.calendar"))
        let previous = app.buttons["journal.previousMonth"]
        while !yesterdayCell.exists, previous.isEnabled { previous.tap() }
        yesterdayCell.tap()
        waitFor(element("day.view"))
    }

    func testSlowTypingIsSavedAndOneTapActionsShowAtOnce() {
        let common = ["-TGOnboarded", "YES", "-TGMotionScript", "w100000", "-TGSimulatedCamera", "YES", "-TGFakePhotoLibrary", "granted"]
        app.launchArguments = common + ["-TGResetState", "YES", "-TGSeedJournal", "YES"]
        app.launch()
        openYesterday()
        // The third Sighting has no Lookalike and is not the Favourite.
        app.buttons.matching(identifier: "day.sighting").element(boundBy: 2).tap()
        let field = element("sighting.lookalike")
        waitFor(field)
        XCTAssertEqual(field.value as? String, "")
        XCTAssertFalse(element("sighting.isFavourite").exists)
        field.tap()
        // Slower than any burst window: each keystroke lands on its own.
        for character in "slow oak" {
            field.typeText(String(character))
            Thread.sleep(forTimeInterval: 0.45)
        }
        XCTAssertEqual(field.value as? String, "slow oak", "no keystroke may be lost or reverted while typing")

        // A one-tap action shows on the visible screen at once.
        app.buttons["sighting.makeFavourite"].tap()
        XCTAssertTrue(element("sighting.isFavourite").waitForExistence(timeout: 1.5), "Make Favourite did not show at once")
        snapshot("70-detail-after-slow-typing-and-make-favourite")

        // Killed mid-edit, without leaving the screen: what was typed is already saved.
        field.tap()
        field.typeText("!")
        app.terminate()
        app.launchArguments = common
        app.launch()
        waitFor(app.buttons["home.journal"], timeout: 15)
        app.buttons["home.journal"].tap()
        waitFor(element("journal.panel.favourite"))
        XCTAssertEqual(element("journal.panel.favourite").label, "Favourite Sighting: slow oak!")
        snapshot("71-journal-after-relaunch")
    }

    func testScreensBehindTheDetailShowTheEditWhenTheyAppearAgain() {
        app.launchArguments = ["-TGOnboarded", "YES", "-TGMotionScript", "w100000", "-TGSimulatedCamera", "YES", "-TGFakePhotoLibrary", "granted",
                               "-TGResetState", "YES", "-TGSeedJournal", "YES"]
        app.launch()
        openYesterday()
        // The first Sighting is the default Favourite, "grumpy penguin".
        app.buttons.matching(identifier: "day.sighting").element(boundBy: 0).tap()
        let field = element("sighting.lookalike")
        waitFor(field)
        XCTAssertEqual(field.value as? String, "grumpy penguin")
        // Put the cursor after the text, then clear it and type a new one.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "grumpy penguin".count))
        field.typeText("happy heron")
        XCTAssertEqual(field.value as? String, "happy heron")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        waitFor(element("day.view"))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "happy heron")).firstMatch.waitForExistence(timeout: 2),
                      "the day view did not show the new Lookalike when it appeared again")
        snapshot("72-day-view-after-edit")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        waitFor(element("journal.panel.favourite"))
        XCTAssertEqual(element("journal.panel.favourite").label, "Favourite Sighting: happy heron")
        snapshot("73-journal-panel-after-edit")
    }
}
