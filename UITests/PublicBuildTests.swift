import XCTest

/// The public App Store build (public release scope, docs/plans/2026-10-22-public-release-apple-watch-only.md, sections 4 and 5):
/// Apple Watch is the only night-data source and WHOOP is neither visible nor reachable. Runs in Debug with `-DVPublicBuild`
/// (`LaunchScenario.publicBuild()`), which composes the app as the Release configuration does. Locates by `AccessibilityID` only.
final class PublicBuildTests: XCTestCase {

    /// Fresh install: the night-data step shows only the Apple Watch path (no credentials form, no Connect or Sign in with WHOOP,
    /// no "Use WHOOP instead"); Continue goes on to Health, and the flow reaches the scene without the duplicate-steps step.
    @MainActor
    func testOnboardingOffersOnlyAppleWatch() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.fresh).publicBuild())
        XCTAssertTrue(step("tour", in: app).waitForExistence(timeout: AppLaunch.timeout))
        for _ in 0..<3 {
            tapPrimary(in: app)
        }

        XCTAssertTrue(step("whoop", in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Onboarding.appleWatchExplainer, in: app).waitForExistence(timeout: AppLaunch.timeout))
        let whoopControls: [String] = [
            AccessibilityID.Onboarding.whoopConnect, AccessibilityID.Onboarding.credentialClientID, AccessibilityID.Onboarding.connectButton,
            AccessibilityID.Onboarding.oneTapButton, AccessibilityID.Onboarding.useWhoopButton, AccessibilityID.Onboarding.useAppleWatchButton,
        ]
        for identifier in whoopControls {
            XCTAssertFalse(AppLaunch.element(identifier, in: app).exists, "no WHOOP control on the night step: \(identifier)")
        }
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Onboarding.notNowButton, in: app).exists, "the night step has no Not now")
        tapPrimary(in: app)

        XCTAssertTrue(step("health", in: app).waitForExistence(timeout: AppLaunch.timeout))
        let allow = AppLaunch.element(AccessibilityID.Onboarding.healthAllowButton, in: app)
        XCTAssertTrue(allow.waitForExistence(timeout: AppLaunch.timeout))
        allow.tap()
        tapPrimary(in: app)
        XCTAssertTrue(step("profile", in: app).waitForExistence(timeout: AppLaunch.timeout))
        tapPrimary(in: app)
        XCTAssertTrue(step("notifications", in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertFalse(step("whoopWrites", in: app).exists, "no duplicate-steps step in the public build")
        AppLaunch.element(AccessibilityID.Onboarding.notNowButton, in: app).tap()

        XCTAssertTrue(step("trial", in: app).waitForExistence(timeout: AppLaunch.timeout))
        let trialButton = AppLaunch.element(AccessibilityID.Paywall.trialButton, in: app)
        XCTAssertTrue(trialButton.waitForExistence(timeout: AppLaunch.timeout))
        trialButton.tap()
        XCTAssertTrue(step("finale", in: app).waitForExistence(timeout: AppLaunch.timeout))
        tapPrimary(in: app)
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Onboarding.screen, in: app).exists)
    }

    /// Settings without WHOOP: Connections has Apple Health only (no night-source switch, no cross-source row, no WHOOP page), and
    /// You has no WHOOP device changes.
    @MainActor
    func testSettingsHaveNoWhoop() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.unlockedWithHistory, screen: "settings").publicBuild())
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Settings.screen, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.reveal(AccessibilityID.Settings.healthPage, in: app).exists, "Apple Health stays")
        let whoopRows: [String] = [
            AccessibilityID.Settings.whoopPage, AccessibilityID.Settings.nightSource, AccessibilityID.Settings.crossSourceNotice,
        ]
        for identifier in whoopRows {
            XCTAssertFalse(AppLaunch.element(identifier, in: app).exists, "no \(identifier) in the public build")
        }

        AppLaunch.reveal(AccessibilityID.Settings.profilePage, in: app).tap()
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Settings.profileScreen, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertFalse(AppLaunch.reveal(AccessibilityID.Settings.hardwareChanges, in: app).exists, "no WHOOP device changes")
    }

    /// Data page and delete-all confirmation without WHOOP: no Journal import; the confirmation opens and cancels as usual.
    @MainActor
    func testDataPageHasNoWhoop() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.unlocked, screen: "dataPage").publicBuild())
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Settings.dataScreen, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.reveal(AccessibilityID.Settings.diagnosticsButton, in: app).exists)
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Settings.importJournalButton, in: app).exists, "no WHOOP Journal import")
        AppLaunch.reveal(AccessibilityID.Settings.deleteAllButton, in: app).tap()
        let cancel = AppLaunch.element(AccessibilityID.Settings.deleteAllCancel, in: app)
        XCTAssertTrue(cancel.waitForExistence(timeout: AppLaunch.timeout))
        cancel.tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: cancel))
    }

    /// The WHOOP page cannot be opened: the DEBUG shortcut to it lands on Apple Health instead.
    @MainActor
    func testWhoopPageIsUnreachable() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.unlocked, screen: "whoopPage").publicBuild())
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Settings.healthScreen, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Settings.whoopScreen, in: app).exists)
    }

    // MARK: - Helpers

    /// The footer's primary button, once it is hittable and enabled (as in `OnboardingFlowTests`).
    @MainActor
    private func tapPrimary(in app: XCUIApplication) {
        let primary = AppLaunch.element(AccessibilityID.Onboarding.primaryButton, in: app)
        XCTAssertTrue(primary.waitForExistence(timeout: AppLaunch.timeout))
        let hittable = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true AND isEnabled == true"), object: primary)
        XCTAssertEqual(XCTWaiter().wait(for: [hittable], timeout: AppLaunch.timeout), .completed)
        primary.tap()
    }

    @MainActor
    private func step(_ rawValue: String, in app: XCUIApplication) -> XCUIElement {
        AppLaunch.element(AccessibilityID.Onboarding.step(rawValue), in: app)
    }
}
