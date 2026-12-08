import XCTest

/// Cold launch to an interactive Home (`REL-01`, M6-T4), measured with `XCTApplicationLaunchMetric` over 5 launches of an
/// onboarded build that holds two months of Walks.
///
/// It measures the build it runs, which is a Debug build under `xcodebuild test`, so it is an upper bound for what
/// Walkers get; the reference measurement is Instruments' App Launch template on the oldest supported iPhone
/// (`docs/field/m6-field-protocol.md`). It runs only with `TEST_RUNNER_TG_MEASURE_LAUNCH=1`, since timing on a shared CI
/// machine says nothing about a phone.
final class LaunchPerformanceUITests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["TG_MEASURE_LAUNCH"] == "1",
            "Set TEST_RUNNER_TG_MEASURE_LAUNCH=1 to measure launch time"
        )
    }

    @MainActor
    func testColdLaunchToHome() {
        let app = XCUIApplication()
        // The first launch fills the store; every measured launch then opens that store, as a Walker's would.
        app.launchArguments = ["-TGResetState", "YES", "-TGOnboarded", "YES", "-TGSeedProgress", "w40 m2 w18", "-TGPlantName", "Fern"]
        app.launch()
        XCTAssertTrue(app.buttons["home.start"].waitForExistence(timeout: 20))
        app.terminate()

        app.launchArguments = ["-TGOnboarded", "YES", "-TGPlantName", "Fern"]
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)], options: options) {
            app.launch()
            XCTAssertTrue(app.buttons["home.start"].waitForExistence(timeout: 10))
            app.terminate()
        }
    }
}
