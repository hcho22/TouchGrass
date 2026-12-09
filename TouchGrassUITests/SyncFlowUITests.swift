import XCTest

/// End-to-end Journal and sync flows in the simulator (M2-T5, M2-T6, M2-T7), driven by the debug build's
/// scripted motion, accelerated clock, generated camera images, and a fake iCloud kept in a folder, which survives
/// the app being deleted and reinstalled like the Walker's real iCloud does.
@MainActor
final class SyncFlowUITests: XCTestCase {
    private var app: XCUIApplication!
    private var cloudFolder: String!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        cloudFolder = NSTemporaryDirectory() + "TouchGrassFakeCloud-\(UUID().uuidString)"
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(atPath: cloudFolder)
    }

    private func launch(reset: Bool = true, cloud: Bool = true, onboarded: Bool = true, extra: [String] = []) {
        var arguments: [String] = ["-TGMotionScript", "w100000", "-TGTimeScale", "60", "-TGClockStart", UITestClock.noonToday, "-TGSimulatedCamera", "YES"]
        if onboarded { arguments += ["-TGOnboarded", "YES"] }
        if reset { arguments += ["-TGResetState", "YES"] }
        if cloud { arguments += ["-TGFakeCloud", cloudFolder] }
        app.launchArguments = arguments + extra + M5UITestCase.contentSizeArguments
        app.launch()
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

    /// Opens Settings and scrolls to the iCloud sync status, which sits below the reminder, Plant, and permissions.
    private func openICloudSettings() {
        app.buttons["home.settings"].tap()
        let row = element("settings.sync")
        var swipes = 0
        while !(row.exists && row.isHittable), swipes < 10 {
            app.swipeUp()
            swipes += 1
        }
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    /// Opens the Journal and switches it to the grid of every Sighting; the Journal opens on its calendar (`JRNL-01`).
    private func openJournalGrid() {
        waitFor(app.buttons["home.journal"])
        app.buttons["home.journal"].tap()
        let grid = app.segmentedControls["journal.mode"].buttons["All Sightings"]
        waitFor(grid)
        grid.tap()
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

    /// Takes a Completed Walk with `sightings` Sightings and returns to Home.
    private func takeCompletedWalk(sightings: Int) {
        waitFor(app.buttons["home.start"], timeout: 15)
        app.buttons["home.start"].tap()
        waitFor(app.buttons["walk.camera"])
        app.buttons["walk.camera"].tap()
        allowCameraIfAsked()
        for _ in 0..<sightings {
            waitFor(app.buttons["camera.shutter"])
            app.buttons["camera.shutter"].tap()
            waitFor(app.buttons["camera.card.done"])
            app.buttons["camera.card.done"].tap()
        }
        app.buttons["camera.closeButton"].tap()
        waitFor(element("walk.barMet"), timeout: 20)
        app.buttons["walk.finish"].tap()
        waitFor(app.buttons["finish.home"])
        app.buttons["finish.home"].tap()
        waitFor(app.buttons["home.start"])
    }

    // MARK: Journal (M2-T6)

    func testTheJournalStartsEmptyAndInvitesAWalk() {
        launch(cloud: false)
        waitFor(app.buttons["home.journal"])
        app.buttons["home.journal"].tap()
        waitFor(element("journal.empty.start"))
        XCTAssertTrue(app.staticTexts["Your Journal is waiting"].exists) // JRNL-12
        snapshot("20-journal-empty")
        app.buttons["journal.empty.start"].tap()
        waitFor(app.buttons["walk.finish"]) // the invitation starts a Walk
    }

    func testTheGridShowsEverySightingAndTheLookalikeSavesAsYouType() {
        app.resetAuthorizationStatus(for: .camera)
        launch(cloud: false)
        takeCompletedWalk(sightings: 2)
        // An Unfinished Walk's Sighting is in the grid too (JRNL-04).
        app.buttons["home.start"].tap()
        waitFor(app.buttons["walk.camera"])
        app.buttons["walk.camera"].tap()
        waitFor(app.buttons["camera.shutter"])
        app.buttons["camera.shutter"].tap()
        waitFor(app.buttons["camera.card.done"])
        app.buttons["camera.card.done"].tap()
        app.buttons["camera.closeButton"].tap()
        waitFor(app.buttons["walk.finish"])
        app.buttons["walk.finish"].tap()
        waitFor(app.alerts.firstMatch)
        app.alerts.firstMatch.buttons["Finish anyway"].firstMatch.tap()
        waitFor(app.buttons["finish.home"])
        app.buttons["finish.home"].tap()
        waitFor(app.buttons["home.start"])

        openJournalGrid()
        let cells = app.buttons.matching(identifier: "journal.sighting")
        waitFor(cells.firstMatch)
        XCTAssertEqual(cells.count, 3)
        snapshot("21-journal-grid")

        // The newest Sighting first: the Unfinished Walk's.
        cells.element(boundBy: 0).tap()
        let field = element("sighting.lookalike")
        waitFor(field)
        snapshot("22-sighting-detail")
        field.tap()
        field.typeText("  grumpy penguin 🐧  ")
        snapshot("23-sighting-lookalike-typed")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        // SIGHT-08, A11Y-01: saved trimmed, and the cell is described by its Lookalike.
        waitFor(app.buttons["grumpy penguin 🐧"])

        app.terminate()
        launch(reset: false, cloud: false)
        openJournalGrid()
        waitFor(app.buttons["grumpy penguin 🐧"]) // REL-02: it survived termination
    }

    func testDeletingASightingFromItsDetailScreen() {
        app.resetAuthorizationStatus(for: .camera)
        launch(cloud: false)
        takeCompletedWalk(sightings: 2)
        openJournalGrid()
        let cells = app.buttons.matching(identifier: "journal.sighting")
        waitFor(cells.firstMatch)
        cells.element(boundBy: 0).tap()
        waitFor(app.buttons["sighting.delete"])
        app.buttons["sighting.delete"].tap()
        let confirm = app.buttons["Delete Sighting"]
        waitFor(confirm)
        snapshot("24-sighting-delete-confirmation")
        confirm.tap()
        waitFor(cells.firstMatch)
        XCTAssertEqual(cells.count, 1)
    }

    // MARK: Restore (M2-T7)

    func testAReinstallRestoresTheJournalFromICloud() {
        app.resetAuthorizationStatus(for: .camera)
        launch()
        takeCompletedWalk(sightings: 2)
        openJournalGrid()
        let cells = app.buttons.matching(identifier: "journal.sighting")
        waitFor(cells.firstMatch)
        cells.element(boundBy: 0).tap()
        let field = element("sighting.lookalike")
        waitFor(field)
        field.tap()
        field.typeText("sleepy dragon")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        waitFor(app.buttons["sleepy dragon"])
        // Give sync time to send, as a Walker would before deleting the app.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        waitFor(app.buttons["home.start"])
        openICloudSettings()
        let synced = app.staticTexts["Synced with iCloud"]
        waitFor(synced, timeout: 20)
        snapshot("30-settings-synced")

        // Delete and reinstall: the device is wiped, iCloud is not. Photos arrive one by one.
        app.terminate()
        launch(reset: true, onboarded: false, extra: ["-TGFakeCloudPhotoDelay", "8", "-TGFakeNotifications", "notDetermined"])
        waitFor(app.buttons["onboarding.welcome.continue"])
        app.buttons["onboarding.welcome.continue"].tap()
        waitFor(element("firstLaunch.welcomeBack"), timeout: 10) // ONB-06: detected well within 10 seconds
        waitFor(element("firstLaunch.walks"))
        // The Plant's name and Growth Stage (the reset debug clock can put the 60x Walk ahead of now, so the stage varies).
        XCTAssertTrue(element("firstLaunch.welcomeBack.plant").label.hasPrefix("Fern made it back, still a "))
        snapshot("31-welcome-back")
        app.buttons["firstLaunch.continue"].tap()
        // ONB-06: no naming step, only the reminder for this iPhone.
        waitFor(app.buttons["onboarding.reminder.continue"])
        app.buttons["onboarding.reminder.continue"].tap()
        waitFor(app.buttons["onboarding.ready.start"])
        app.buttons["onboarding.ready.start"].tap()
        waitFor(app.buttons["home.journal"])
        openJournalGrid()
        waitFor(cells.firstMatch)
        XCTAssertEqual(cells.count, 2)
        snapshot("32-journal-restoring-placeholders")
        // SYNC-08: every Sighting and Lookalike is back, and the photos follow.
        waitFor(app.buttons["sleepy dragon"])
        sleep(16)
        snapshot("33-journal-restored")
    }

    // MARK: iCloud unavailable (M2-T5)

    func testSignedOutICloudShowsTheNoticeOnceAndTheStatus() {
        launch(extra: ["-TGFakeCloudAccount", "noAccount"])
        let notice = element("home.syncNotice")
        waitFor(notice, timeout: 15) // OFF-03
        snapshot("40-home-sync-notice")
        app.buttons["home.syncNotice.details"].tap()
        let title = app.staticTexts["iCloud is signed out or turned off for Touch Grass"]
        waitFor(title) // SET-04
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'stays on this iPhone only'")).firstMatch.exists)
        snapshot("41-settings-signed-out")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        waitFor(app.buttons["home.start"])
        XCTAssertFalse(notice.exists)

        // Every feature still works, and the notice never comes back.
        app.terminate()
        launch(reset: false, extra: ["-TGFakeCloudAccount", "noAccount"])
        waitFor(app.buttons["home.start"])
        sleep(2)
        XCTAssertFalse(element("home.syncNotice").exists)
    }

    func testFullICloudStorageSaysTheDataStaysOnThePhone() {
        app.resetAuthorizationStatus(for: .camera)
        launch(extra: ["-TGFakeCloudQuotaFull", "YES"])
        takeCompletedWalk(sightings: 1)
        waitFor(element("home.syncNotice"), timeout: 15)
        app.buttons["home.syncNotice.dismiss"].tap()
        openICloudSettings()
        waitFor(app.staticTexts["Your iCloud storage is full"])
        snapshot("42-settings-storage-full")
    }

    func testOfflineIsNotAnError() {
        launch(extra: ["-TGFakeCloudOffline", "YES"])
        waitFor(app.buttons["home.settings"], timeout: 15)
        openICloudSettings()
        waitFor(app.staticTexts["Waiting for a connection"], timeout: 15)
        snapshot("43-settings-offline")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertFalse(element("home.syncNotice").exists)
    }
}
