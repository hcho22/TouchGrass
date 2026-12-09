import XCTest

/// The accessibility audit of every screen (M6-T1): Xcode's Accessibility Inspector audit, run from the UI test on each
/// screen, in the appearance the simulator is set to: run it once with the simulator light and once dark
/// (`xcrun simctl ui <device> appearance dark`, and `TEST_RUNNER_TG_APPEARANCE=dark` so the results say so), each at the
/// default and at the largest accessibility text size. Setting the appearance from inside a test does not take in the
/// iOS 26 simulator, so the device setting is the only reliable switch.
///
/// The audit checks contrast (`A11Y-03`), element descriptions (`A11Y-01`), hit regions (`A11Y-05`), Dynamic Type
/// support and clipped text (`A11Y-02`), and traits. Each issue fails the test with the screen it was found
/// on, unless `AccessibilityAuditUITests.accepted` lists it with the reason it is not a defect; the results are
/// recorded in `docs/accessibility/m6-accessibility-audit.md`.
final class AccessibilityAuditUITests: M5UITestCase {
    /// Issues the audit reports that are not defects in Touch Grass, each with its reason.
    struct Accepted {
        var type: XCUIAccessibilityAuditType
        /// The screen it appears on, as `audit` names it.
        var screen: String
        /// Part of the element's description or the issue's description that identifies it.
        var matching: String
        var reason: String
    }

    static let accepted: [Accepted] = [
        // Dynamic Type and clipped text are audited in the run at the largest accessibility size, where they are real
        // rather than predicted (see `auditTypes`).
        Accepted(
            type: .textClipped, screen: "", matching: "may be clipped at larger Dynamic Type sizes",
            reason: "A prediction about sizes beyond the one on screen, reported with no element; at the largest "
                + "accessibility size every screen's screenshot shows each line whole, scrolling where it is long."
        ),
        Accepted(
            type: .textClipped, screen: "Day view (", matching: "🐉",
            reason: "The emoji's glyph rises above its line box; the text wraps and shows whole in every screenshot."
        ),
        Accepted(
            type: .contrast, screen: "Rename your Plant", matching: "id=rename.save",
            reason: "Save is disabled until the name changes, and WCAG 2.2 exempts inactive controls from contrast; once "
                + "enabled it is the system's toolbar button in the accent colour."
        ),
        Accepted(
            type: .contrast, screen: "Home", matching: "for SwiftUI.AccessibilityNode",
            reason: "Reported with no element, on Home scrolled to its end: the screenshots show the only faint content is "
                + "the top of the page fading under the navigation bar, the system's scroll edge effect."
        ),
        // Two screens are audited a second time scrolled partway down, to reach what lies below the first screenful. The
        // content above then sits under the navigation bar's scroll edge effect; the same elements pass the audit at rest
        // on the unscrolled pass of the same screen, and the screenshots show every flagged text at full contrast and size.
        Accepted(
            type: .contrast, screen: "Plant screen, Cover a date ahead", matching: "",
            reason: "Scrolled pass; the same elements pass on the unscrolled Plant screen audit."
        ),
        Accepted(
            type: .contrast, screen: "Beta measures, What sharing sends", matching: "",
            reason: "Scrolled pass; the same elements pass on the unscrolled Beta measures audit."
        ),
        Accepted(
            type: .dynamicType, screen: "Beta measures, What sharing sends", matching: "no element",
            reason: "Scrolled pass, reported with no element; the screenshot shows every text on it, the summary included, "
                + "at the largest size."
        ),
        Accepted(
            type: .dynamicType, screen: "Rename your Plant", matching: "id=rename.save",
            reason: "Save is the system navigation bar's button, whose size iOS caps; at accessibility sizes a long press "
                + "shows it in the system's Large Content Viewer."
        ),
        Accepted(
            type: .sufficientElementDescription, screen: "Rename your Plant", matching: "[1 label=\"\"]",
            reason: "An unnamed element of type Other, present only on this screen, where the keyboard is up: the system "
                + "keyboard's empty suggestion strip (autocorrection is off for Plant names). The name field is labelled."
        ),
        Accepted(
            type: .contrast, screen: "Sighting saved card", matching: "camera.sightingCount",
            reason: "The camera's Sighting count sits under the card's dark scrim while the card is open, on purpose: the card "
                + "is the screen then, and the count reads at full contrast as soon as the card closes."
        ),
        Accepted(
            type: .dynamicType, screen: "Journal calendar", matching: "partially unsupported",
            reason: "The month grid keeps seven columns, so its date numbers stop growing at xxxLarge; each date's VoiceOver "
                + "label and the selected-date panel under the grid say everything a cell shows, at every text size (A11Y-02)."
        ),
    ]

    private var issues: [String] = []

    override func tearDown() async throws {
        // Reported here, so a screen the test could not reach never hides the issues found before it. A failure recorded in
        // tear-down with continueAfterFailure off stops XCTest from finishing, so it is turned on first.
        continueAfterFailure = true
        reportIssues()
        try await super.tearDown()
    }

    /// At the default text size the audit can only predict what larger sizes would do, so Dynamic Type and clipped text
    /// are audited in the run at the largest accessibility size, where they are real.
    private var auditTypes: XCUIAccessibilityAuditType {
        isLargestText ? .all : XCUIAccessibilityAuditType.all.subtracting([.dynamicType, .textClipped])
    }

    /// The appearance this run audits, as the simulator is set (see the type's documentation).
    private static var appearanceName: String {
        ProcessInfo.processInfo.environment["TG_APPEARANCE"] == "dark" ? "dark" : "light"
    }

    /// How many times an audit is run before its time-out fails the test.
    private static let auditAttempts = 3

    /// Audits the screen on show, keeping a screenshot of it.
    ///
    /// A strained simulator can stop an audit before it finishes ("Audit failed to complete in time") while the screen on
    /// show is fine. That audit is run again after a pause, and only one that times out on every attempt fails the test.
    /// An audit that completes reports its issues exactly once, however many attempts it took.
    private func audit(_ screen: String, file: StaticString = #filePath, line: UInt = #line) {
        // Let the screen settle before it is read.
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))
        let name = "\(screen) (\(Self.appearanceName)\(isLargestText ? ", largest text" : ""))"
        snapshot("a11y-\(name)")
        for attempt in 1...Self.auditAttempts {
            var found: [String] = []
            do {
                try app.performAccessibilityAudit(for: auditTypes) { issue in
                    let description = "\(issue.auditType.name): \(issue.compactDescription) [\(issue.element?.debugDescriptionLine ?? "no element")]"
                        + (issue.element == nil ? " \(issue.detailedDescription)" : "")
                    if issue.auditType == .contrast, let element = issue.element, self.isUnderScrollEdge(element) {
                        print("Accepted on \(name): \(description) (under the scroll edge effect)")
                    } else if let accepted = Self.accepted.first(where: {
                        $0.type == issue.auditType && name.hasPrefix($0.screen)
                            && ($0.matching.isEmpty || description.contains($0.matching))
                    }) {
                        print("Accepted on \(name): \(description) (\(accepted.reason))")
                    } else {
                        found.append("\(name): \(description)")
                    }
                    return true
                }
                issues += found
                return
            } catch let error as NSError
                where error.domain == "com.apple.xcode.xctest.accessibilityAudit" && error.code == -56
                && attempt < Self.auditAttempts
            {
                print("The audit of \(name) timed out on attempt \(attempt); running it again.")
                RunLoop.current.run(until: Date().addingTimeInterval(5))
            } catch {
                issues += found
                XCTFail("The audit could not run on \(name): \(error)", file: file, line: line)
                return
            }
        }
    }

    /// System alerts and confirmation dialogs are drawn by iOS, which owns their contrast and text sizes; an audit run
    /// over one also scores the dimmed screen behind it, so they are not audited. The largest-text screenshots show them.
    private func showConfirmation(_ screen: String, _ confirmation: XCUIElement) {
        waitFor(confirmation)
        snapshot("a11y-\(screen)\(isLargestText ? " (largest text)" : "")")
    }

    /// Whether an element sits partly in the band where iOS fades content passing under the navigation bar or under the
    /// pinned button at the bottom of a screen. That fade is the system's scroll edge effect, deliberately low in contrast,
    /// and the content reads at full contrast once scrolled out of it.
    /// A button wholly inside a band is pinned there, such as the navigation bar's buttons or Start a Walk, and must meet
    /// contrast like everything else; only a button that straddles a band's edge is scrolled content passing under it.
    private func isUnderScrollEdge(_ element: XCUIElement) -> Bool {
        let frame = element.frame
        let window = app.windows.firstMatch.frame
        guard !window.isEmpty else { return false }
        // Scrolled wholly out of the window, it is not on screen at all.
        if frame.isEmpty || !frame.intersects(window) { return true }
        let top = window.minY + 180, bottom = window.maxY - 120
        let straddles = (frame.minY < top && frame.maxY > top) || (frame.minY < bottom && frame.maxY > bottom)
        if element.elementType == .button { return straddles }
        return straddles || frame.maxY <= top || frame.minY >= bottom
    }

    /// Swipes to the end of a scrolling screen and lets it come to rest, so the audit never reads it mid-scroll.
    private func settleAfterSwipe() {
        // From the screen's edge, so the swipe never starts on a button and leaves it pressed.
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.8))
        start.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.2)))
        RunLoop.current.run(until: Date().addingTimeInterval(2))
    }

    private func reportIssues() {
        let attachment = XCTAttachment(string: issues.isEmpty ? "No issues." : issues.joined(separator: "\n"))
        attachment.name = "accessibility-audit-issues"
        attachment.lifetime = .keepAlways
        add(attachment)
        for issue in issues { XCTFail(issue) }
    }

    private func goBack() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
    }

    // MARK: The screens

    func testEveryScreenPassesTheAccessibilityAudit() {
        // The camera explanation is one of the screens, so camera access starts undecided.
        app.resetAuthorizationStatus(for: .camera)
        onboardingScreens()
        homeAndPlantScreens()
        walkScreens()
        journalScreens()
        settingsScreens()
        permissionScreens()
    }

    private func onboardingScreens() {
        launch(onboarded: false)
        waitFor(element("onboarding.welcome"))
        audit("Welcome to Touch Grass")
        app.buttons["onboarding.welcome.continue"].tap()
        waitFor(app.buttons["onboarding.name.continue"])
        audit("Name your Plant")
        app.buttons["onboarding.name.continue"].tap()
        waitFor(app.buttons["onboarding.reminder.continue"])
        audit("When should we nudge you?")
        app.buttons["onboarding.reminder.continue"].tap()
        waitFor(app.buttons["onboarding.ready.start"])
        audit("You're all set")
    }

    private func homeAndPlantScreens() {
        launch(onboarded: true, extra: ["-TGSeedProgress", "w9 m1", "-TGPlantName", "Fern"])
        waitFor(element("home.freezeBanner"), timeout: 20)
        // Content passing under the pinned Start a Walk button fades out by design; audit it at rest, scrolled to the end.
        settleAfterSwipe()
        audit("Home with the Streak Freeze banner, Wilting")
        app.buttons["home.plant"].tap()
        waitFor(element("plant.screen"))
        audit("Plant screen")
        scrollTo(element("plant.ahead"))
        audit("Plant screen, Cover a date ahead")
        goBack()
        waitFor(app.buttons["home.freezeBanner.spend"])
        app.buttons["home.freezeBanner.spend"].tap()
        let alert = app.alerts.firstMatch
        waitFor(alert)
        showConfirmation("Cover with a Streak Freeze? confirmation", alert)
        alert.buttons["Spend a Streak Freeze"].firstMatch.tap()
        waitFor(element("home.today"))
        settleAfterSwipe()
        audit("Home")
    }

    private func walkScreens() {
        app.buttons["home.start"].tap()
        waitFor(app.buttons["walk.camera"])
        audit("Walk in progress")
        app.buttons["walk.finish"].tap()
        let keepWalking = app.buttons.matching(identifier: "walk.confirm.keepWalking").firstMatch
        waitFor(keepWalking)
        showConfirmation("Finish this Walk? confirmation", keepWalking)
        keepWalking.tap()
        waitFor(app.buttons["walk.camera"])
        app.buttons["walk.camera"].tap()
        let explanation = app.buttons["camera.continue"]
        if explanation.waitForExistence(timeout: 3) {
            audit("Sightings come from the camera")
        }
        allowCameraIfAsked()
        waitFor(app.buttons["camera.shutter"])
        audit("Sighting camera")
        app.buttons["camera.shutter"].tap()
        waitFor(app.buttons["camera.card.done"])
        audit("Sighting saved card")
        app.buttons["camera.card.done"].tap()
        waitFor(app.buttons["camera.closeButton"])
        app.buttons["camera.closeButton"].tap()
        waitFor(element("walk.barMet"), timeout: 30)
        audit("Walk in progress, bar met")
        app.buttons["walk.minimize"].tap()
        waitFor(app.buttons["home.backToWalk"])
        audit("Home, Back to your Walk")
        app.buttons["home.backToWalk"].tap()
        waitFor(app.buttons["walk.finish"])
        app.buttons["walk.finish"].tap()
        waitFor(app.buttons["finish.home"])
        audit("Finish screen, Completed Walk")
        app.buttons["finish.home"].tap()
        waitFor(app.buttons["home.plant"])
    }

    private func journalScreens() {
        // A fixed date, so the calendar audited is the same month on every run: its seeded Walked days with photos, a
        // Walked day with no Sightings left, a date with only an Unfinished Walk, today, and future dates.
        launch(
            onboarded: true, clockStart: "2026-12-09T12:00:00Z",
            extra: ["-TGSeedJournal", "YES", "-TGFakePhotoLibrary", "notDetermined"]
        )
        waitFor(app.buttons["home.journal"], timeout: 20)
        app.buttons["home.journal"].tap()
        waitFor(element("journal.calendar"))
        audit("Journal calendar")
        let favourite = element("journal.panel.favourite")
        (favourite.exists ? favourite : app.buttons["journal.panel.openDay"].firstMatch).tap()
        if element("day.view").waitForExistence(timeout: 5) {
            audit("Day view")
            app.buttons["day.sighting"].firstMatch.tap()
            waitFor(app.buttons["sighting.delete"])
            audit("Sighting detail")
            scrollTo(app.buttons["sighting.saveToPhotos"])
            app.buttons["sighting.saveToPhotos"].tap()
            waitFor(app.buttons["photos.continue"])
            audit("Save Sightings to Photos")
            app.buttons["photos.notNow"].tap()
            waitFor(app.buttons["sighting.delete"])
            goBack()
            waitFor(element("day.view"))
            goBack()
        }
        waitFor(element("journal.calendar"))
        app.segmentedControls["journal.mode"].buttons["All Sightings"].tap()
        waitFor(element("journal.grid"))
        audit("Sighting grid")
        goBack()

        // The empty Journal.
        launch(onboarded: true)
        waitFor(app.buttons["home.journal"], timeout: 20)
        app.buttons["home.journal"].tap()
        waitFor(element("journal.empty"))
        audit("Your Journal is waiting")
        goBack()
    }

    private func settingsScreens() {
        openSettings()
        audit("Settings")
        let plantName = app.buttons["settings.plantName"]
        scrollTo(plantName)
        plantName.tap()
        waitFor(app.buttons["rename.save"])
        audit("Rename your Plant")
        goBack()
        waitFor(plantName)
        let beta = app.buttons["settings.betaMeasures"]
        scrollTo(beta)
        beta.tap()
        waitFor(element("beta.measures"))
        audit("Beta measures")
        scrollTo(app.buttons["beta.share"])
        audit("Beta measures, What sharing sends")
        goBack()
        waitFor(beta)
        let delete = app.buttons["settings.deleteAll"]
        scrollTo(delete)
        delete.tap()
        waitFor(element("delete.field"))
        audit("Delete everything?")
        app.buttons["delete.cancel"].tap()
    }

    private func permissionScreens() {
        launch(onboarded: true, extra: ["-TGMotionAuthorization", "notDetermined"])
        waitFor(app.buttons["home.start"], timeout: 20)
        app.buttons["home.start"].tap()
        waitFor(app.buttons["motion.continue"])
        audit("Touch Grass counts real walking")
        app.buttons["motion.notNow"].tap()

        launch(onboarded: true, extra: ["-TGMotionAuthorization", "denied"])
        waitFor(app.buttons["home.start"], timeout: 20)
        app.buttons["home.start"].tap()
        waitFor(app.buttons["motion.openSettings"])
        audit("Motion access is off")
        app.buttons["motion.close"].tap()
    }
}

private extension XCUIAccessibilityAuditType {
    var name: String {
        switch self {
        case .contrast: "contrast"
        case .elementDetection: "element detection"
        case .hitRegion: "hit region"
        case .sufficientElementDescription: "element description"
        case .dynamicType: "Dynamic Type"
        case .textClipped: "clipped text"
        case .trait: "trait"
        default: "audit \(rawValue)"
        }
    }
}

private extension XCUIElement {
    /// One line naming the element, for the issue list.
    var debugDescriptionLine: String {
        let identifier = self.identifier.isEmpty ? "" : " id=\(self.identifier)"
        return "\(elementType.rawValue)\(identifier) label=\"\(label)\""
    }
}
