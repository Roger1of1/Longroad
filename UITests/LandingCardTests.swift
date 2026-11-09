import XCTest

/// The notification landing card's answers (8 November 2026, UI review U8: the card was shown and audited, never answered). An
/// answer turns the two pills into "Thanks" for 1.1 s, then the card closes; the close key after an answer closes it at once with
/// that answer; the close key before one closes it without; the strain alert's card offers the check-in. The sample landing comes
/// from `-DVScreen landing` (a weekly summary; `-DVLanding acute` the strain alert). Only `AccessibilityID`s, so both languages run.
final class LandingCardTests: XCTestCase {

    @MainActor
    func testAnswerHoldsThenCloses() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.unlockedWithHistory, screen: "landing"))
        let card = AppLaunch.element(AccessibilityID.Scene.landingCard, in: app)
        XCTAssertTrue(card.waitForExistence(timeout: AppLaunch.timeout))
        let useful = AppLaunch.element(AccessibilityID.Scene.landingUseful, in: app)
        XCTAssertTrue(useful.exists && useful.isHittable)
        useful.tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: useful), "the pills give way to the thanks line")
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: card), "the card closes after its hold")
    }

    @MainActor
    func testCloseAfterAnAnswerClosesAtOnce() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.unlockedWithHistory, screen: "landing"))
        let card = AppLaunch.element(AccessibilityID.Scene.landingCard, in: app)
        XCTAssertTrue(card.waitForExistence(timeout: AppLaunch.timeout))
        AppLaunch.element(AccessibilityID.Scene.landingNotRelevant, in: app).tap()
        let close = AppLaunch.element(AccessibilityID.Scene.landingDismiss, in: app)
        XCTAssertTrue(close.exists, "the close key stays through the hold")
        close.tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: card))
    }

    @MainActor
    func testCloseWithoutAnswering() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.unlockedWithHistory, screen: "landing"))
        let card = AppLaunch.element(AccessibilityID.Scene.landingCard, in: app)
        XCTAssertTrue(card.waitForExistence(timeout: AppLaunch.timeout))
        AppLaunch.element(AccessibilityID.Scene.landingDismiss, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: card))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).exists, "Home stays")
    }

    /// The strain alert's card: "How do you feel?" under it opens the check-in (decision 12, 1 November 2026).
    @MainActor
    func testStrainAlertOffersTheCheckIn() {
        continueAfterFailure = false
        var scenario = LaunchScenario(.unlockedWithHistory, screen: "landing")
        scenario.extraArguments = ["-DVLanding", "acute"]
        let app = AppLaunch.launch(scenario)
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.landingCard, in: app).waitForExistence(timeout: AppLaunch.timeout))
        let checkIn = AppLaunch.reveal(AccessibilityID.Scene.landingCheckIn, in: app)
        XCTAssertTrue(checkIn.exists && checkIn.isHittable)
        checkIn.tap()
        XCTAssertTrue(AppLaunch.element(AccessibilityID.CheckIn.sheet, in: app).waitForExistence(timeout: AppLaunch.timeout))
    }
}
