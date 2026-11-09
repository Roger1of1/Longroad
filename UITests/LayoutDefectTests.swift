import XCTest

/// Layout defects of the Mac round of 2 November 2026 that the accessibility audit cannot see, because nothing is clipped: a
/// word split across two lines, and the primary content of a screen pushed under the fold. Each test pins one of them at the
/// default text size, in English and Chinese, by element frames (XCUITest has no line count; locating is by `AccessibilityID`
/// only, as in every UI test).
///
/// - **One line:** a label is one line when its height is less than `oneLineShare` of a neighbour that is 44 pt tall at every
///   text size (the stepper's keys, the night-source choices; `NotebookMetrics.minimumHitTarget`). At the default size one line
///   of these labels is about 24 pt and two lines 40 pt or more, so the check fails on "Readin / g", "走动 / 段" and
///   "Night / data" and passes on the fixed rows, whatever the fonts' exact metrics.
/// - **Above the fold:** in a session the session entry's foot is above the actions strip once Home has scrolled it up
///   (`HomePage.sessionAnchor`).
final class LayoutDefectTests: XCTestCase {

    /// A label is one line when it is less tall than this share of its 44-pt neighbour.
    private static let oneLineShare: CGFloat = 0.75
    /// The default text size, pinned so a simulator set to another size does not change what one line is.
    private static let defaultContentSize = "UICTContentSizeCategoryL"
    private static let languages = ["en", "zh-Hans"]

    /// Walk rhythm (`settings-rhythm` shots): every row's name and minutes on one line beside the stepper. The sample scene keeps
    /// the standard rhythm, so no row carries a "Default 50" note (which would rightly go under the name).
    @MainActor
    func testWalkRhythmRowsKeepOneLine() {
        continueAfterFailure = true
        for language in Self.languages {
            let app = AppLaunch.launch(
                LaunchScenario(.homeCalibrated, language: language, contentSize: Self.defaultContentSize, screen: "walkRhythm")
            )
            XCTAssertTrue(
                AppLaunch.element(AccessibilityID.Settings.rhythmScreen, in: app).waitForExistence(timeout: AppLaunch.timeout), language
            )
            let key = AppLaunch.element(AccessibilityID.Settings.rhythmStepperKey, in: app)
            XCTAssertTrue(key.waitForExistence(timeout: AppLaunch.timeout), "\(language): a stepper key")
            let limit: CGFloat = key.frame.height * Self.oneLineShare
            let labels: [XCUIElement] = app.descendants(matching: .any)
                .matching(identifier: AccessibilityID.Settings.rhythmRowLabel).allElementsBoundByIndex
            XCTAssertEqual(labels.count, 8, "\(language): four tiers, two rows each")
            for (index, label) in labels.enumerated() {
                let height: CGFloat = label.frame.height
                XCTAssertLessThan(height, limit, "\(language): rhythm row \(index + 1) is \(height) pt tall, more than one line")
            }
            app.terminate()
        }
    }

    /// Settings' "Night data" row (`settings` shots; in builds with WHOOP, as the UI tests' Debug build is): the name on one line
    /// beside the two choices.
    @MainActor
    func testNightSourceTitleKeepsOneLine() {
        continueAfterFailure = true
        for language in Self.languages {
            let app = AppLaunch.launch(
                LaunchScenario(.unlockedWithHistory, language: language, contentSize: Self.defaultContentSize, screen: "settings")
            )
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Settings.screen, in: app).waitForExistence(timeout: AppLaunch.timeout), language)
            let row = AppLaunch.element(AccessibilityID.Settings.nightSource, in: app)
            XCTAssertTrue(row.waitForExistence(timeout: AppLaunch.timeout), "\(language): the night-source row (UI tests run a WHOOP build)")
            let title = AppLaunch.element(AccessibilityID.Settings.nightSourceTitle, in: app)
            let choice = row.descendants(matching: .button).firstMatch
            XCTAssertTrue(title.exists && choice.exists, language)
            let height: CGFloat = title.frame.height
            XCTAssertLessThan(height, choice.frame.height * Self.oneLineShare, "\(language): \"Night data\" is \(height) pt tall, more than one line")
            app.terminate()
        }
    }

    /// Home in a focus session (`focus`, `segmentRating` shots): the session entry, with its timer shape, is on screen above the
    /// actions strip without the person scrolling.
    @MainActor
    func testFocusSessionEntryIsAboveTheFold() {
        continueAfterFailure = true
        for language in Self.languages {
            let app = AppLaunch.launch(
                LaunchScenario(.unlockedWithHistory, language: language, contentSize: Self.defaultContentSize, screen: "focus")
            )
            let entry = AppLaunch.element(AccessibilityID.Focus.panel, in: app)
            XCTAssertTrue(entry.waitForExistence(timeout: AppLaunch.timeout), language)
            let strip = AppLaunch.element(AccessibilityID.Scene.bottomLinks, in: app)
            XCTAssertTrue(strip.waitForExistence(timeout: AppLaunch.timeout), language)
            // Home scrolls the entry up a moment after it appears (150 ms, then a 0.35 s ease-out).
            AppLaunch.settle(1.5)
            let entryFoot: CGFloat = entry.frame.maxY
            let stripTop: CGFloat = strip.frame.minY
            XCTAssertLessThanOrEqual(entryFoot, stripTop + 1, "\(language): the session entry ends at \(entryFoot), under the actions strip at \(stripTop)")
            app.terminate()
        }
    }
}
