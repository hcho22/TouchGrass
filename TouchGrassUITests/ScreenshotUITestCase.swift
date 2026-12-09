import XCTest

/// Base for UI tests that keep screenshots of the screens they pass through, for review by eye.
@MainActor
class ScreenshotUITestCase: XCTestCase {
    /// How many times a capture is tried before its time-out fails the test.
    private static let captureAttempts = 3

    // Written and read only on the main thread, around the synchronous capture in `snapshot(_:)`; `record(_:)` is
    // nonisolated only because XCTest declares it so.
    nonisolated(unsafe) private var isCapturing = false
    nonisolated(unsafe) private var timedOutCapture: XCTIssue?

    /// Keeps a screenshot in the result bundle so every screen can be reviewed by eye.
    ///
    /// A strained simulator can time a capture out ("Failed to get screenshot: Timed out while requesting screenshot")
    /// while the app on show is fine. That capture is retried after a pause, and only one that times out on every attempt
    /// fails the test.
    func snapshot(_ name: String) {
        for attempt in 1...Self.captureAttempts {
            isCapturing = true
            timedOutCapture = nil
            let screenshot = XCUIScreen.main.screenshot()
            isCapturing = false
            guard let issue = timedOutCapture else {
                let attachment = XCTAttachment(screenshot: screenshot)
                attachment.name = name
                attachment.lifetime = .keepAlways
                add(attachment)
                return
            }
            guard attempt < Self.captureAttempts else { return record(issue) }
            print("Screenshot \"\(name)\" timed out on attempt \(attempt); retrying.")
            RunLoop.current.run(until: Date().addingTimeInterval(5))
        }
    }

    nonisolated override func record(_ issue: XCTIssue) {
        if isCapturing, issue.compactDescription.hasPrefix("Failed to get screenshot") {
            timedOutCapture = issue
        } else {
            super.record(issue)
        }
    }
}
