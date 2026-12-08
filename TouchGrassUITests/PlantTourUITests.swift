import XCTest

/// Screenshots of Home and the Plant screen at every Growth Stage and while Wilting, for reviewing the Plant art and
/// layouts in each appearance and text size (M4-T4, M4-T5).
///
/// It only runs when asked, since it launches the app many times:
/// `TEST_RUNNER_TG_PLANT_TOUR=1 xcodebuild ... -only-testing:TouchGrassUITests/PlantTourUITests test`, adding
/// `TEST_RUNNER_TG_CONTENT_SIZE=UICTContentSizeCategoryAccessibilityXXXL` for the largest text, and switching the
/// simulator to dark appearance with `xcrun simctl ui <device> appearance dark` beforehand.
@MainActor
final class PlantTourUITests: XCTestCase {
    /// Histories ending yesterday (see `ProgressSeed`), each named for what it shows.
    private static let stops: [(name: String, history: String)] = [
        ("seed", ""),
        ("sprout", "w2"),
        ("grass-tuft", "w4"),
        ("seedling", "w8"),
        ("sapling", "w20"),
        ("sapling-wilting", "w20 m1"),
        ("young-tree", "w40"),
        ("tree-wilting-after-break", "w70 m2"),
        ("flowering-tree", "w120"),
        ("ancient-tree", "w400"),
        ("ancient-tree-wilting", "w400 m1"),
    ]

    override func setUp() async throws {
        continueAfterFailure = false
        guard ProcessInfo.processInfo.environment["TG_PLANT_TOUR"] == "1" else {
            throw XCTSkip("Set TEST_RUNNER_TG_PLANT_TOUR=1 to take the Plant tour screenshots.")
        }
    }

    func testTheTour() {
        let size = ProcessInfo.processInfo.environment["TG_CONTENT_SIZE"] ?? ""
        for stop in Self.stops {
            let app = XCUIApplication()
            app.launchArguments = ["-TGOnboarded", "YES", "-TGResetState", "YES", "-TGSeedProgress", stop.history, "-TGPlantName", "Fern"]
                + (size.isEmpty ? [] : ["-UIPreferredContentSizeCategoryName", size])
            app.launch()
            let plant = app.buttons["home.plant"]
            XCTAssertTrue(plant.waitForExistence(timeout: 15))
            snapshot("home-\(stop.name)")
            plant.tap()
            let screen = app.descendants(matching: .any)["plant.screen"].firstMatch
            XCTAssertTrue(screen.waitForExistence(timeout: 10))
            snapshot("plant-\(stop.name)")
            screen.swipeUp()
            snapshot("plant-\(stop.name)-lower")
            app.terminate()
        }
    }

    private func snapshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
