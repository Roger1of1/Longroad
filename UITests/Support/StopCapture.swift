import XCTest

/// Opening one stop and keeping its screenshot, shared by the screenshot tour (`ScreenshotTourTests`) and the App Store set
/// (`StoreScreenshotTests`).
extension XCTestCase {

    /// Launches `scenario`, walks to `stop` (its taps, `vanishes`, `reveal` and anchor; see `ScreenshotTour.Stop`), runs `check` on
    /// the screen and attaches a screenshot of the app named `name` (`.keepAlways`). Nothing about the picture is judged: a failure
    /// is recorded only when the stop does not open, a row to tap is missing or a tap has no effect (`vanishes` still there), so
    /// a "before" screen is never kept as an "after" one. Returns whether the screenshot was attached; the caller carries on with
    /// the next stop either way.
    @MainActor
    @discardableResult
    func captureStop(
        _ stop: ScreenshotTour.Stop, scenario: LaunchScenario, name: String, check: @MainActor (XCUIApplication) -> Void = { _ in }
    ) -> Bool {
        let app = AppLaunch.launch(scenario)
        defer { app.terminate() }
        if !stop.taps.isEmpty || stop.reveal != nil, !AppLaunch.element(stop.tapRoot, in: app).waitForExistence(timeout: AppLaunch.timeout) {
            XCTFail("\(name): did not open (no \(stop.tapRoot))")
            return false
        }
        for identifier in stop.taps {
            let row = AppLaunch.reveal(identifier, in: app)
            guard row.exists, row.isHittable else {
                XCTFail("\(name): no row \(identifier) to tap")
                return false
            }
            row.tap()
        }
        if let vanishes = stop.vanishes, !AppLaunch.waitForDisappearance(of: AppLaunch.element(vanishes, in: app)) {
            XCTFail("\(name): the tap had no effect (\(vanishes) is still there)")
            return false
        }
        if let reveal = stop.reveal, !AppLaunch.reveal(reveal, in: app).exists {
            XCTFail("\(name): cannot scroll to \(reveal)")
            return false
        }
        guard AppLaunch.element(stop.anchor, in: app).waitForExistence(timeout: AppLaunch.timeout) else {
            XCTFail("\(name): did not open (no \(stop.anchor))")
            return false
        }
        AppLaunch.settle()
        check(app)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        return true
    }
}
