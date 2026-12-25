import XCTest

/// The public App Store build (public release scope, docs/plans/2026-10-22-public-release-apple-watch-only.md, sections 4 and 5):
/// Apple Watch is the only night-data source and WHOOP is neither visible nor reachable. Runs in Debug with `-DVPublicBuild`
/// (`LaunchScenario.publicBuild()`), which composes the app as the Release configuration does. Locates by `AccessibilityID`;
/// `assertNoWhoop` also reads the whole accessibility tree of a screen once and fails if the copy names WHOOP anywhere on it.
final class PublicBuildTests: XCTestCase {

    /// Fresh install: the night-data step shows only the Apple Watch path (no credentials form, no Connect or Sign in with WHOOP,
    /// no "Use WHOOP instead"); Continue goes on to Health, and the flow reaches the scene without the duplicate-steps step.
    @MainActor
    func testOnboardingOffersOnlyAppleWatch() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.fresh).publicBuild())
        XCTAssertTrue(step("tour", in: app).waitForExistence(timeout: AppLaunch.timeout))
        tapPrimary(in: app)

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
        XCTAssertTrue(step("profile", in: app).exists, "\"About you\" is a section of the Health page (UI refresh, D-UI-12)")
        let allow = AppLaunch.element(AccessibilityID.Onboarding.healthAllowButton, in: app)
        XCTAssertTrue(allow.waitForExistence(timeout: AppLaunch.timeout))
        allow.tap()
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

    /// Home with Notes open (English and Chinese): the verdict, the summary and the four entries name no WHOOP.
    @MainActor
    func testHomeNotesNameNoWhoop() {
        continueAfterFailure = false
        for language in ["en", "zh-Hans"] {
            let app = AppLaunch.launch(LaunchScenario(.homeCalibrated, language: language, screen: "homeMore").publicBuild())
            // The summary line: the readouts are read, so the entries say their values and not "Not yet".
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.summary, in: app).waitForExistence(timeout: AppLaunch.timeout))
            assertNoWhoop(in: app, "home-more \(language)")
            app.terminate()
        }
    }

    /// The four detail pages: their text, charts and data-source rows (Apple Watch and Apple Health only, no "Data by WHOOP").
    @MainActor
    func testDetailPagesNameNoWhoop() {
        continueAfterFailure = false
        let pages: [(screen: String, page: String)] = [
            ("detailSlope", "slope"), ("detailWeather", "weather"), ("detailBodyAge", "bodyAge"), ("detailRoad", "road"),
        ]
        for (screen, page) in pages {
            let app = AppLaunch.launch(LaunchScenario(.homeCalibrated, language: "en", screen: screen).publicBuild())
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.page(page), in: app).waitForExistence(timeout: AppLaunch.timeout), screen)
            assertNoWhoop(in: app, screen)
            app.terminate()
        }
    }

    /// An exercise session on Home (`-DVScreen exerciseSession`): its line names the watch only, never "your watch or WHOOP".
    @MainActor
    func testExerciseHintNamesNoWhoop() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.unlockedWithHistory, language: "en", screen: "exerciseSession").publicBuild())
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Focus.panel, in: app).waitForExistence(timeout: AppLaunch.timeout))
        assertNoWhoop(in: app, "exercise session")
    }

    /// Methods (English and Chinese): the public build's text (`MethodsContent.publicSections`) names no WHOOP.
    @MainActor
    func testMethodsNameNoWhoop() {
        continueAfterFailure = false
        for language in ["en", "zh-Hans"] {
            let app = AppLaunch.launch(LaunchScenario(.unlockedWithHistory, language: language, screen: "methods").publicBuild())
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Methods.screen, in: app).waitForExistence(timeout: AppLaunch.timeout))
            assertNoWhoop(in: app, "methods \(language)")
            app.terminate()
        }
    }

    // MARK: - Helpers

    /// Fails when the copy anywhere on screen names WHOOP (`AppLaunch.assertNoWords`). Case-sensitive: the copy writes the brand
    /// in capitals in both languages, while identifiers spell it in lower or camel case (`onboarding.step.whoop`,
    /// `settings.whoopPage`) and would match a case-insensitive search on screens that are fine.
    @MainActor
    private func assertNoWhoop(in app: XCUIApplication, _ screen: String, file: StaticString = #filePath, line: UInt = #line) {
        AppLaunch.assertNoWords(["WHOOP"], in: AppLaunch.accessibilityTree(of: app), screen, file: file, line: line)
    }

    /// The footer's primary button, once it is hittable and enabled (`AppLaunch.tapOnboardingPrimary`).
    @MainActor
    private func tapPrimary(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        AppLaunch.tapOnboardingPrimary(in: app, file: file, line: line)
    }

    @MainActor
    private func step(_ rawValue: String, in app: XCUIApplication) -> XCUIElement {
        AppLaunch.onboardingStep(rawValue, in: app)
    }
}
