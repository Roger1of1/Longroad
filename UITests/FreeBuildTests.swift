import XCTest

/// The purchase-free builds (decision of 27 October 2026; Roger: the test version has no paid part). Beta is the public build without
/// any purchase and Internal is Roger's WHOOP build without it: no trial, lock, paywall, price, unlock or restore anywhere. Runs in
/// Debug with `-DVFreeBuild` (`LaunchScenario.freeBuild()`; with `-DVPublicBuild` too for Beta, `betaBuild()`), which composes the app
/// as those configurations do. Locates by `AccessibilityID`; `assertNoPurchaseWording` also reads the whole accessibility tree of a
/// screen once and fails on any word that names a purchase, in English and Chinese.
final class FreeBuildTests: XCTestCase {

    /// Fresh install (Beta): the picture, night data (Apple Watch), Health, notifications and the first weeks, with no trial page in
    /// between; no page names a trial, a price or an unlock. Get started reaches Home, unlocked.
    @MainActor
    func testOnboardingHasNoTrialPage() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.fresh, language: "en").betaBuild())
        XCTAssertTrue(step("tour", in: app).waitForExistence(timeout: AppLaunch.timeout))
        assertNoPurchaseWording(in: app, "tour")
        AppLaunch.tapOnboardingPrimary(in: app)

        XCTAssertTrue(AppLaunch.element(AccessibilityID.Onboarding.appleWatchExplainer, in: app).waitForExistence(timeout: AppLaunch.timeout))
        assertNoPurchaseWording(in: app, "night data")
        AppLaunch.tapOnboardingPrimary(in: app)

        XCTAssertTrue(step("health", in: app).waitForExistence(timeout: AppLaunch.timeout))
        let allow = AppLaunch.element(AccessibilityID.Onboarding.healthAllowButton, in: app)
        XCTAssertTrue(allow.waitForExistence(timeout: AppLaunch.timeout))
        allow.tap()
        assertNoPurchaseWording(in: app, "health")
        AppLaunch.tapOnboardingPrimary(in: app)

        XCTAssertTrue(step("notifications", in: app).waitForExistence(timeout: AppLaunch.timeout))
        assertNoPurchaseWording(in: app, "notifications")
        AppLaunch.element(AccessibilityID.Onboarding.notNowButton, in: app).tap()

        XCTAssertTrue(step("finale", in: app).waitForExistence(timeout: AppLaunch.timeout), "notifications go straight to the finale")
        XCTAssertFalse(step("trial", in: app).exists, "no trial page in the purchase-free build")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Paywall.trialButton, in: app).exists)
        assertNoPurchaseWording(in: app, "finale")
        AppLaunch.tapOnboardingPrimary(in: app)

        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Locked.overlay, in: app).exists, "unlocked without a trial")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.startFocusButton, in: app).waitForExistence(timeout: AppLaunch.timeout))
        assertNoPurchaseWording(in: app, "home after onboarding")
    }

    /// The expired-trial scenario (`lockedExpired`), whose scripted App Store would lock a build with the purchase: the Beta build is
    /// unlocked anyway (no App Store at all), with no lock card, no paywall and no purchase wording on Home.
    @MainActor
    func testHomeIsUnlockedWithoutPurchase() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.lockedExpired, language: "en").betaBuild())
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.startFocusButton, in: app).waitForExistence(timeout: AppLaunch.timeout))
        let paidSurfaces: [String] = [
            AccessibilityID.Locked.overlay, AccessibilityID.Locked.primaryButton, AccessibilityID.Locked.restoreButton,
            AccessibilityID.Scene.trialEndingSoon, AccessibilityID.Paywall.sheet,
        ]
        for identifier in paidSurfaces {
            XCTAssertFalse(AppLaunch.element(identifier, in: app).exists, "no \(identifier) in the purchase-free build")
        }
        assertNoPurchaseWording(in: app, "home")
    }

    /// Home with Notes open (Beta, English and Chinese): the summary and the four entries name no purchase.
    @MainActor
    func testHomeNotesHaveNoPurchaseWording() {
        continueAfterFailure = false
        for language in ["en", "zh-Hans"] {
            let app = AppLaunch.launch(LaunchScenario(.homeCalibrated, language: language, screen: "homeMore").betaBuild())
            // The summary line: the readouts are read, so the entries say their values and not "Not yet".
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.summary, in: app).waitForExistence(timeout: AppLaunch.timeout))
            assertNoPurchaseWording(in: app, "home-more \(language)")
            app.terminate()
        }
    }

    /// Settings (Beta, English and Chinese): no "Longroad Unlock" section (status, paywall link, Restore purchases); the data page
    /// has no note about unlocking and the delete-all sheet no App Store purchase line.
    @MainActor
    func testSettingsHaveNoPurchaseSection() {
        continueAfterFailure = false
        for language in ["en", "zh-Hans"] {
            let app = AppLaunch.launch(LaunchScenario(.unlockedWithHistory, language: language, screen: "settings").betaBuild())
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Settings.screen, in: app).waitForExistence(timeout: AppLaunch.timeout))
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Settings.healthPage, in: app).exists, "the other sections stay")
            let purchaseControls: [String] = [
                AccessibilityID.Paywall.purchaseSection, AccessibilityID.Paywall.unlockButton, AccessibilityID.Paywall.restoreButton,
            ]
            for identifier in purchaseControls {
                XCTAssertFalse(AppLaunch.element(identifier, in: app).exists, "no \(identifier) in the purchase-free build")
            }
            assertNoPurchaseWording(in: app, "settings \(language)")

            AppLaunch.reveal(AccessibilityID.Settings.dataPage, in: app).tap()
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Settings.dataScreen, in: app).waitForExistence(timeout: AppLaunch.timeout))
            assertNoPurchaseWording(in: app, "data page \(language)")
            AppLaunch.reveal(AccessibilityID.Settings.deleteAllButton, in: app).tap()
            let cancel = AppLaunch.element(AccessibilityID.Settings.deleteAllCancel, in: app)
            XCTAssertTrue(cancel.waitForExistence(timeout: AppLaunch.timeout))
            assertNoPurchaseWording(in: app, "delete-all sheet \(language)")
            cancel.tap()
            XCTAssertTrue(AppLaunch.waitForDisappearance(of: cancel))
            app.terminate()
        }
    }

    /// The Internal build (WHOOP on, no purchase): Settings keeps its WHOOP row and has no purchase section.
    @MainActor
    func testInternalSettingsHaveNoPurchaseSection() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.unlockedWithHistory, language: "en", screen: "settings").freeBuild())
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Settings.screen, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.reveal(AccessibilityID.Settings.whoopPage, in: app).exists, "WHOOP stays in the Internal build")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Paywall.purchaseSection, in: app).exists)
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Paywall.restoreButton, in: app).exists)
        assertNoPurchaseWording(in: app, "internal settings")
    }

    /// No way into the paywall: the DEBUG shortcuts to the paywall and to a locked Home land on an unlocked Home, and a start on the
    /// trial step opens the finale.
    @MainActor
    func testPaywallIsUnreachable() {
        continueAfterFailure = false
        for screen in ["paywall", "locked"] {
            let app = AppLaunch.launch(LaunchScenario(.unlockedWithHistory, language: "en", screen: screen).betaBuild())
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).waitForExistence(timeout: AppLaunch.timeout), screen)
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.startFocusButton, in: app).waitForExistence(timeout: AppLaunch.timeout))
            XCTAssertFalse(AppLaunch.element(AccessibilityID.Paywall.sheet, in: app).exists, "\(screen): no paywall")
            XCTAssertFalse(AppLaunch.element(AccessibilityID.Locked.overlay, in: app).exists, "\(screen): no lock card")
            app.terminate()
        }
        let app = AppLaunch.launch(LaunchScenario(.fresh, language: "en", screen: "onboarding", step: "trial").betaBuild())
        XCTAssertTrue(step("finale", in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertFalse(step("trial", in: app).exists)
    }

    // MARK: - Helpers

    /// Words that name a purchase surface in English and Chinese. The paywall, lock card, trial and unlock copy all use them; no other
    /// copy on these screens does (checked against the string catalog on 27 October 2026).
    private static let purchaseWords: [String] = [
        "trial", "unlock", "purchase", "price", "subscription", "refund", "试用", "解锁", "购买", "价格", "订阅", "退款",
    ]

    /// Fails when anything on screen names a purchase: labels, values and identifiers of the whole accessibility tree (one snapshot,
    /// in lower case), plus a dollar amount.
    @MainActor
    private func assertNoPurchaseWording(
        in app: XCUIApplication, _ screen: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        let tree: String = AppLaunch.accessibilityTree(of: app).lowercased()
        AppLaunch.assertNoWords(Self.purchaseWords, in: tree, screen, file: file, line: line)
        XCTAssertNil(tree.range(of: #"\$[0-9]"#, options: .regularExpression), "\(screen): a price on screen", file: file, line: line)
    }

    @MainActor
    private func step(_ rawValue: String, in app: XCUIApplication) -> XCUIElement {
        AppLaunch.onboardingStep(rawValue, in: app)
    }
}
