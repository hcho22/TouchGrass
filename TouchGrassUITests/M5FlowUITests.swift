import XCTest

/// Shared steps for the M5 flows: launching, waiting on each destination's own element, and keeping screenshots.
@MainActor
class M5UITestCase: XCTestCase {
    var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// Launches the debug build with scripted walking, a 60x clock, generated camera images, and a stand-in for
    /// notifications whose permission prompt answers `notificationAnswer`.
    func launch(
        reset: Bool = true,
        onboarded: Bool,
        notifications: String = "notDetermined",
        notificationAnswer: String = "granted",
        clockStart: String = UITestClock.noonToday,
        extra: [String] = []
    ) {
        app.launchArguments = ["-TGMotionScript", "w100000", "-TGTimeScale", "60", "-TGClockStart", clockStart, "-TGSimulatedCamera", "YES",
                               "-TGFakeNotifications", notifications, "-TGFakeNotificationsAnswer", notificationAnswer]
            + (reset ? ["-TGResetState", "YES"] : [])
            + (onboarded ? ["-TGOnboarded", "YES"] : [])
            + extra + Self.contentSizeArguments
        app.launch()
    }

    /// Screenshot runs at the largest text size pass `TEST_RUNNER_TG_CONTENT_SIZE` to `xcodebuild`.
    static var contentSizeArguments: [String] {
        guard let size = ProcessInfo.processInfo.environment["TG_CONTENT_SIZE"], !size.isEmpty else { return [] }
        return ["-UIPreferredContentSizeCategoryName", size]
    }

    var isLargestText: Bool { !Self.contentSizeArguments.isEmpty }

    func waitFor(_ element: XCUIElement, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "\(element) did not appear", file: file, line: line)
    }

    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    /// Keeps a screenshot in the result bundle so every screen can be reviewed by eye.
    func snapshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Scrolls until `element` is on screen, for long screens at the largest text sizes.
    func scrollTo(_ element: XCUIElement, maxSwipes: Int = 12) {
        var swipes = 0
        while !(element.exists && element.isHittable), swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
    }

    func allowCameraIfAsked() {
        let continueButton = app.buttons["camera.continue"]
        guard continueButton.waitForExistence(timeout: 3) else { return }
        continueButton.tap()
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        if alert.waitForExistence(timeout: 5) {
            alert.buttons.allElementsBoundByIndex.first { $0.label == "Allow" || $0.label == "OK" }?.tap()
        }
    }

    /// Replaces the text of a field.
    func replaceText(of field: XCUIElement, with text: String) {
        field.tap()
        let current = (field.value as? String) ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count + 2))
        if !text.isEmpty { field.typeText(text) }
    }

    func openSettings() {
        waitFor(app.buttons["home.settings"], timeout: 15)
        app.buttons["home.settings"].tap()
        waitFor(app.switches["settings.reminder"])
    }

    func waitForValue(_ element: XCUIElement, _ value: String, timeout: TimeInterval = 5) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// Taps a switch itself rather than the middle of its row.
    func tapSwitch(_ toggle: XCUIElement) {
        let inner = toggle.switches.firstMatch
        (inner.exists ? inner : toggle).tap()
    }
}

/// Onboarding end to end (M5-T1): welcome, naming the Plant, the reminder time, and the ready screen, ending on Home.
final class OnboardingFlowUITests: M5UITestCase {
    func testAFreshInstallOnboardsToASeedOnHome() {
        launch(onboarded: false)
        // ONB-01: the welcome explains the daily bar.
        waitFor(element("onboarding.welcome"))
        XCTAssertTrue(app.staticTexts["One Walk"].exists)
        XCTAssertTrue(app.staticTexts["At least 10 minutes of walking"].exists)
        XCTAssertTrue(app.staticTexts["At least one Sighting"].exists)
        snapshot("m5-01-onboarding-welcome")
        app.buttons["onboarding.welcome.continue"].tap()

        // ONB-02: an editable suggestion; Continue waits for a valid name.
        let field = element("onboarding.name.field")
        waitFor(field)
        XCTAssertFalse((field.value as? String ?? "").isEmpty)
        snapshot("m5-02-onboarding-name")
        replaceText(of: field, with: "")
        XCTAssertFalse(app.buttons["onboarding.name.continue"].isEnabled)
        XCTAssertEqual(element("onboarding.name.hint").label, "Your Plant needs a name of 1 to 24 characters.")
        field.typeText("Fern and the twenty-five characters")
        XCTAssertEqual(field.value as? String, "Fern and the twenty-five") // capped at 24 as you type
        replaceText(of: field, with: "Fern")
        app.buttons["onboarding.name.continue"].tap()

        // ONB-03: the reminder step preset to 8:00, then the permission prompt.
        waitFor(app.buttons["onboarding.reminder.continue"])
        let hour = app.pickerWheels.element(boundBy: 0).value as? String ?? ""
        let minute = app.pickerWheels.element(boundBy: 1).value as? String ?? ""
        XCTAssertTrue(hour.hasPrefix("8") || hour.hasPrefix("08"), hour)
        XCTAssertTrue(minute.hasPrefix("00"), minute)
        snapshot("m5-03-onboarding-reminder")
        app.buttons["onboarding.reminder.continue"].tap()

        // ONB-07: motion and camera come on the first Walk.
        waitFor(app.buttons["onboarding.ready.start"])
        XCTAssertTrue(app.staticTexts["Motion and camera come later"].exists)
        XCTAssertFalse(element("onboarding.ready.remindersOff").exists)
        snapshot("m5-04-onboarding-ready")
        app.buttons["onboarding.ready.start"].tap()

        // ONB-05: Home with the Plant as a seed and Start as the main action.
        waitFor(app.buttons["home.start"])
        XCTAssertTrue(element("home.plant").label.hasPrefix("Fern"))
        XCTAssertTrue(app.staticTexts["Seed"].exists)
        snapshot("m5-05-home-after-onboarding")

        // REM-01: reminders are scheduled at 8:00 with the Plant's name.
        app.buttons["home.fieldLog"].tap()
        let reminder = element("fieldLog.reminder")
        waitFor(element("fieldLog.authorization"))
        scrollTo(reminder)
        waitFor(reminder)
        XCTAssertTrue(reminder.label.contains("08:00"))
        XCTAssertTrue(reminder.label.contains("Fern"))
    }

    func testDenyingNotificationsDoesNotBlockOnboarding() {
        launch(onboarded: false, notificationAnswer: "denied")
        waitFor(app.buttons["onboarding.welcome.continue"])
        app.buttons["onboarding.welcome.continue"].tap()
        waitFor(app.buttons["onboarding.name.continue"])
        app.buttons["onboarding.name.continue"].tap()
        waitFor(app.buttons["onboarding.reminder.continue"])
        app.buttons["onboarding.reminder.continue"].tap()
        // PERM-04: either answer moves on.
        waitFor(element("onboarding.ready.remindersOff"))
        snapshot("m5-06-onboarding-ready-reminders-off")
        app.buttons["onboarding.ready.start"].tap()
        // Settings shows the reminder as off, with a way to the Settings app.
        openSettings()
        XCTAssertEqual(app.switches["settings.reminder"].value as? String, "0")
        XCTAssertTrue(app.buttons["settings.reminder.openSettings"].exists)
    }

    func testBackGoesToThePreviousStep() {
        launch(onboarded: false)
        waitFor(app.buttons["onboarding.welcome.continue"])
        app.buttons["onboarding.welcome.continue"].tap()
        waitFor(app.buttons["onboarding.name.continue"])
        app.buttons["onboarding.name.continue"].tap()
        waitFor(app.buttons["onboarding.back"])
        app.buttons["onboarding.back"].tap()
        waitFor(element("onboarding.name.field"))
        app.buttons["onboarding.back"].tap()
        waitFor(element("onboarding.welcome"))
    }
}

/// Settings end to end (M5-T5), and deleting all data (`SET-05`).
final class SettingsFlowUITests: M5UITestCase {
    func testEveryItemIsThereInOrder() {
        launch(onboarded: true, notifications: "granted")
        openSettings()
        snapshot("m5-10-settings-top")
        XCTAssertEqual(app.switches["settings.reminder"].value as? String, "1")
        scrollTo(app.switches["settings.declaration"])
        XCTAssertEqual(app.switches["settings.declaration"].value as? String, "0") // SET-03: off by default
        app.swipeDown(velocity: .fast)
        app.swipeDown(velocity: .fast)
        // SET-01, section 7.11: reminder, Plant name, auto-save, the declaration, permissions, iCloud, privacy and about,
        // and delete all data at the bottom.
        let order = ["settings.reminder", "settings.plantName", "settings.autoSave", "settings.declaration",
                     "settings.permission.motion", "settings.permission.camera", "settings.permission.notifications",
                     "settings.permission.photos", "settings.sync", "settings.privacy", "settings.version", "settings.deleteAll"]
        var previous: XCUIElement?
        for identifier in order {
            let item = element(identifier)
            scrollTo(item)
            XCTAssertTrue(item.exists, "\(identifier) is missing")
            // Whenever the item before is still on screen, it sits above this one.
            if let previous, previous.exists, previous.isHittable {
                XCTAssertLessThan(previous.frame.minY, item.frame.minY, "\(identifier) comes before the item above it")
            }
            if identifier == "settings.permission.motion" {
                // SET-02: each permission says whether it is granted; the simulator's scripted motion is allowed.
                XCTAssertEqual(item.label, "Motion & Fitness, Allowed")
            }
            previous = item
        }
        snapshot("m5-11-settings-bottom")
    }

    func testRenamingThePlantAndTurningTheReminderOff() {
        launch(onboarded: true, notifications: "granted")
        openSettings()
        scrollTo(app.buttons["settings.plantName"])
        app.buttons["settings.plantName"].tap()
        let field = element("rename.field")
        waitFor(field)
        snapshot("m5-12-settings-rename")
        replaceText(of: field, with: "Basil")
        app.buttons["rename.save"].tap()
        waitFor(app.buttons["settings.plantName"])
        XCTAssertTrue(app.buttons["settings.plantName"].label.contains("Basil"))
        app.swipeDown(velocity: .fast)
        app.swipeDown(velocity: .fast)

        // REM-02: the time shows while the reminder is on; turning it off removes every reminder.
        XCTAssertTrue(element("settings.reminder.time").exists)
        tapSwitch(app.switches["settings.reminder"])
        XCTAssertFalse(element("settings.reminder.time").waitForExistence(timeout: 2))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        waitFor(app.buttons["home.start"])
        XCTAssertTrue(element("home.plant").label.hasPrefix("Basil"))
        app.buttons["home.fieldLog"].tap()
        waitFor(element("fieldLog.authorization"))
        scrollTo(element("fieldLog.reminders.none"))
        waitFor(element("fieldLog.reminders.none"))
    }

    func testDeletingAllDataRemovesItFromICloudAndStartsOver() {
        let cloud = NSTemporaryDirectory() + "TouchGrassFakeCloud-\(UUID().uuidString)"
        defer { try? FileManager.default.removeItem(atPath: cloud) }
        launch(onboarded: true, notifications: "granted", extra: ["-TGFakeCloud", cloud])
        openSettings()
        let synced = app.staticTexts["Synced with iCloud"]
        let sync = element("settings.sync")
        scrollTo(sync)
        if !synced.waitForExistence(timeout: 20) { snapshot("m5-debug-sync-status") }
        waitFor(synced, timeout: 1)
        let delete = app.buttons["settings.deleteAll"]
        scrollTo(delete)
        delete.tap()

        // SET-05: deleting needs the Plant's name typed.
        let field = element("delete.field")
        waitFor(field)
        snapshot("m5-13-delete-all-confirmation")
        XCTAssertFalse(app.buttons["delete.confirm"].isEnabled)
        field.tap()
        // The name must be typed exactly: other capital letters do not confirm.
        field.typeText("fern")
        XCTAssertFalse(app.buttons["delete.confirm"].isEnabled)
        snapshot("m5-13b-delete-all-wrong-case")
        replaceText(of: field, with: "Fer")
        XCTAssertFalse(app.buttons["delete.confirm"].isEnabled)
        field.typeText("n")
        XCTAssertTrue(app.buttons["delete.confirm"].isEnabled)
        snapshot("m5-14-delete-all-typed")
        app.buttons["delete.confirm"].tap()

        // Back to the first launch.
        waitFor(element("onboarding.welcome"), timeout: 20)
        snapshot("m5-15-after-delete-all")

        // A reinstall on the same iCloud finds nothing to restore: the data is gone from iCloud too.
        app.terminate()
        launch(reset: true, onboarded: false, extra: ["-TGFakeCloud", cloud])
        waitFor(app.buttons["onboarding.welcome.continue"])
        app.buttons["onboarding.welcome.continue"].tap()
        waitFor(element("onboarding.name.field"), timeout: 15)
        XCTAssertFalse(element("firstLaunch.welcomeBack").exists)
    }
}

/// Welcome back keeps the reminder switch another iPhone set (`ONB-06`, `SET-06`).
final class WelcomeBackReminderUITests: M5UITestCase {
    func testRemindersTurnedOffStayOffAfterWelcomeBack() {
        let cloud = NSTemporaryDirectory() + "TouchGrassFakeCloud-\(UUID().uuidString)"
        defer { try? FileManager.default.removeItem(atPath: cloud) }
        launch(onboarded: true, notifications: "granted", extra: ["-TGFakeCloud", cloud])
        openSettings()
        tapSwitch(app.switches["settings.reminder"])
        XCTAssertTrue(waitForValue(app.switches["settings.reminder"], "0"))
        let sync = element("settings.sync")
        scrollTo(sync)
        waitFor(app.staticTexts["Synced with iCloud"], timeout: 20)

        // A new iPhone on the same iCloud: Welcome back, then only the reminder time.
        app.terminate()
        launch(reset: true, onboarded: false, notifications: "granted", extra: ["-TGFakeCloud", cloud])
        waitFor(app.buttons["onboarding.welcome.continue"])
        app.buttons["onboarding.welcome.continue"].tap()
        waitFor(element("firstLaunch.welcomeBack"), timeout: 15)
        snapshot("m5-30-welcome-back")
        app.buttons["firstLaunch.continue"].tap()
        waitFor(app.buttons["onboarding.reminder.continue"])
        app.buttons["onboarding.reminder.continue"].tap()
        waitFor(app.buttons["onboarding.ready.start"])
        snapshot("m5-31-welcome-back-ready")
        app.buttons["onboarding.ready.start"].tap()
        openSettings()
        XCTAssertTrue(waitForValue(app.switches["settings.reminder"], "0"))
        snapshot("m5-32-welcome-back-reminder-still-off")
    }
}

/// Honour Walks end to end (M5-T6, M5-T7).
final class HonourWalkFlowUITests: M5UITestCase {
    private func takeASightingAndFinish() {
        app.buttons["walk.camera"].tap()
        allowCameraIfAsked()
        waitFor(app.buttons["camera.shutter"])
        app.buttons["camera.shutter"].tap()
        waitFor(app.buttons["camera.card.done"])
        app.buttons["camera.card.done"].tap()
        app.buttons["camera.closeButton"].tap()
        waitFor(element("walk.barMet"), timeout: 25)
        snapshot("m5-21-honour-walk-bar-met")
        app.buttons["walk.finish"].tap()
        waitFor(app.buttons["finish.home"])
    }

    func testTheDeclarationMakesAnHonourWalkThatShowsItsMarkInTheJournal() {
        app.resetAuthorizationStatus(for: .camera)
        launch(onboarded: true, notifications: "granted", extra: ["-TGMotionAuthorization", "notDetermined"])
        openSettings()
        let declaration = app.switches["settings.declaration"]
        scrollTo(declaration)
        tapSwitch(declaration)
        XCTAssertTrue(waitForValue(declaration, "1"))
        snapshot("m5-19-settings-declaration-on")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // HON-07: Start starts an Honour Walk at once, without asking for motion.
        waitFor(app.buttons["home.start"])
        app.buttons["home.start"].tap()
        waitFor(app.buttons["walk.camera"])
        XCTAssertFalse(app.buttons["motion.continue"].exists)
        // HON-08: elapsed time against the 10-minute bar.
        XCTAssertEqual(element("walk.status").label, "Honour Walk: minutes are counting")
        XCTAssertTrue(element("walk.ring").label.hasSuffix("of 10 minutes"))
        snapshot("m5-20-honour-walk-in-progress")
        takeASightingAndFinish()
        XCTAssertEqual(app.staticTexts["finish.title"].label, "Completed Walk!") // HON-05
        XCTAssertTrue(element("finish.walkingMinutes").label.contains("Minutes"))
        snapshot("m5-22-honour-walk-finished")
        app.buttons["finish.home"].tap()

        // HON-06: the date and the Sighting carry the neutral mark.
        waitFor(app.buttons["home.journal"])
        app.buttons["home.journal"].tap()
        waitFor(element("journal.panel"))
        XCTAssertTrue(element("sighting.honourMark").exists)
        let today = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'journal.day.' AND label CONTAINS 'Honour Walk'")).firstMatch
        XCTAssertTrue(today.exists)
        snapshot("m5-23-journal-honour-mark")
        app.segmentedControls["journal.mode"].buttons["All Sightings"].tap()
        let cell = app.buttons.matching(identifier: "journal.sighting").firstMatch
        waitFor(cell)
        cell.tap()
        waitFor(element("sighting.lookalike"))
        XCTAssertTrue(element("sighting.honourMark").exists)
        snapshot("m5-24-sighting-honour-mark")
    }

    func testAnIPhoneThatCannotRecordMotionStartsAnHonourWalk() {
        launch(onboarded: true, extra: ["-TGMotionAuthorization", "unavailable"])
        waitFor(app.buttons["home.start"])
        app.buttons["home.start"].tap()
        waitFor(app.buttons["walk.camera"])
        XCTAssertEqual(element("walk.status").label, "Honour Walk: minutes are counting") // HON-01, OQ-08
    }

    func testRestrictedMotionIsADenialAndNoHonourWalk() {
        // OQ-08 as settled: a restricted state cannot be told apart from Fitness Tracking off, so it is a denial.
        launch(onboarded: true, extra: ["-TGMotionAuthorization", "restricted"])
        waitFor(app.buttons["home.start"])
        app.buttons["home.start"].tap()
        waitFor(app.buttons["motion.openSettings"])
        XCTAssertFalse(app.buttons["walk.camera"].exists)
        snapshot("m5-25-restricted-motion-explanation")
    }

    func testDeniedMotionShowsTheExplanationAndNoHonourWalk() {
        launch(onboarded: true, extra: ["-TGMotionAuthorization", "denied"])
        waitFor(app.buttons["home.start"])
        app.buttons["home.start"].tap()
        waitFor(app.buttons["motion.openSettings"]) // HON-02, PERM-02
        XCTAssertFalse(app.buttons["walk.camera"].exists)
    }
}
