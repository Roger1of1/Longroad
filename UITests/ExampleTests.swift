import XCTest

/// "See an example" (Roger, 31 October 2026): Home on sample data for anyone without nights yet, App Review's reviewers first.
/// One launch per way in, both in the public build (`-DVPublicBuild`, as App Review sees it): the night-data page of onboarding
/// and Home's first-run card. Each opens the example, checks that it is Home on sample data with none of Home's own actions, and
/// closes it back to where it was opened. Inside the example Home's own identifiers apply, so they are looked up under
/// `example.screen`. Locates by `AccessibilityID` only.
final class ExampleTests: XCTestCase {

    /// Onboarding: the night-data page's footer offers the example; it opens on the calm day, switches to the steep, rainy one,
    /// and "Close example" comes back to the same page.
    @MainActor
    func testExampleFromOnboarding() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.fresh, screen: "onboarding", step: "whoop").publicBuild())
        XCTAssertTrue(AppLaunch.onboardingStep("whoop", in: app).waitForExistence(timeout: AppLaunch.timeout))
        let link = AppLaunch.element(AccessibilityID.Onboarding.exampleLink, in: app)
        XCTAssertTrue(link.waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(link.isHittable, "the link is in the footer, on screen without scrolling")
        link.tap()

        let example = Self.openedExample(in: app)
        let day = Self.element(AccessibilityID.Example.dayToggle, under: example)
        let calmLabel = day.label
        day.tap()
        XCTAssertTrue(Self.element(AccessibilityID.Scene.summary, under: example).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertNotEqual(Self.element(AccessibilityID.Example.dayToggle, under: example).label, calmLabel, "the switch now offers the calm day")

        Self.element(AccessibilityID.Example.close, under: example).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: example), "Close example closes it")
        XCTAssertTrue(AppLaunch.onboardingStep("whoop", in: app).waitForExistence(timeout: AppLaunch.timeout), "back on the night-data page")
    }

    /// Home before its first settled picture: the verdict card offers the example; Notes and a detail page open in it (the
    /// sheet's stamp says Example), and "Back to my data" returns to Home, which still offers it.
    @MainActor
    func testExampleFromHomeFirstRun() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeFirstRun).publicBuild())
        let link = AppLaunch.element(AccessibilityID.Scene.exampleLink, in: app)
        XCTAssertTrue(link.waitForExistence(timeout: AppLaunch.timeout), "Home's first-run card offers the example")
        AppLaunch.reveal(AccessibilityID.Scene.exampleLink, in: app).tap()

        let example = Self.openedExample(in: app)
        let toggle = Self.reveal(AccessibilityID.Scene.notesToggle, under: example)
        XCTAssertTrue(toggle.exists && toggle.isHittable, "the example has Home's Notes toggle")
        toggle.tap()
        XCTAssertTrue(
            Self.element(AccessibilityID.Scene.entry("slope"), under: example).waitForExistence(timeout: AppLaunch.timeout),
            "Notes unfolds the sample readouts"
        )
        // Opening Notes scrolls the verdict's card to the top; let the page come to rest before the tap.
        AppLaunch.settle(1)
        let slope = Self.reveal(AccessibilityID.Scene.entry("slope"), under: example)
        XCTAssertTrue(slope.isHittable)
        slope.tap()
        let sheet = AppLaunch.element(AccessibilityID.Detail.sheet, in: app)
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.page("slope"), in: app).waitForExistence(timeout: AppLaunch.timeout))
        AppLaunch.element(AccessibilityID.Detail.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet))

        Self.element(AccessibilityID.Example.close, under: example).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: example), "Back to my data closes it")
        XCTAssertTrue(link.waitForExistence(timeout: AppLaunch.timeout), "Home still offers it: still no picture of its own")
    }

    /// The example once it is up: its marker and readouts are there, and none of Home's own actions (Settings, Start focus,
    /// "How do you feel?"). Failures are reported at the caller's line.
    @MainActor
    private static func openedExample(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let example = AppLaunch.element(AccessibilityID.Example.screen, in: app)
        XCTAssertTrue(example.waitForExistence(timeout: AppLaunch.timeout), "the example opens", file: file, line: line)
        XCTAssertTrue(element(AccessibilityID.Example.marker, under: example).waitForExistence(timeout: AppLaunch.timeout), file: file, line: line)
        XCTAssertTrue(
            element(AccessibilityID.Scene.summary, under: example).waitForExistence(timeout: AppLaunch.timeout), "sample readouts are read",
            file: file, line: line
        )
        for identifier in [AccessibilityID.Scene.settingsButton, AccessibilityID.Scene.startFocusButton, AccessibilityID.Scene.checkInLink] {
            XCTAssertFalse(element(identifier, under: example).exists, "no \(identifier) in the example", file: file, line: line)
        }
        return example
    }

    /// The first element with `identifier` inside `container`.
    @MainActor
    private static func element(_ identifier: String, under container: XCUIElement) -> XCUIElement {
        container.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// That element, once the page has been swiped up until it is hittable (at most `AppLaunch.maxSwipes` times), as
    /// `AppLaunch.reveal` does for the whole app.
    @MainActor
    private static func reveal(_ identifier: String, under container: XCUIElement) -> XCUIElement {
        let target = element(identifier, under: container)
        var swipes = 0
        while !(target.exists && target.isHittable), swipes < AppLaunch.maxSwipes {
            container.swipeUp()
            swipes += 1
        }
        return target
    }
}
