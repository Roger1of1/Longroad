import XCTest

/// Onboarding helpers shared by the onboarding suites (`OnboardingFlowTests`, `PublicBuildTests`, `FreeBuildTests`).
extension AppLaunch {

    /// The footer's primary button, tapped once it is hittable and enabled: it appears only after WHOOP is connected or Health was
    /// requested, and a page turn must finish first. Failures are reported at the caller's line.
    static func tapOnboardingPrimary(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let primary = element(AccessibilityID.Onboarding.primaryButton, in: app)
        XCTAssertTrue(primary.waitForExistence(timeout: timeout), file: file, line: line)
        let hittable = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true AND isEnabled == true"), object: primary)
        XCTAssertEqual(XCTWaiter().wait(for: [hittable], timeout: timeout), .completed, file: file, line: line)
        primary.tap()
    }

    /// The container of one onboarding page (`OnboardingStep`'s raw value).
    static func onboardingStep(_ rawValue: String, in app: XCUIApplication) -> XCUIElement {
        element(AccessibilityID.Onboarding.step(rawValue), in: app)
    }
}
