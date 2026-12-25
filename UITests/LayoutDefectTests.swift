import XCTest

/// Layout defects of the Mac round of 2 November 2026 that the accessibility audit cannot see, because nothing is clipped: a
/// word split across two lines, and the primary content of a screen pushed under the fold; and those of Roger's iPhone of
/// 9 November 2026: a context squeezed letter by letter and pencil notes past their cards on Home's Notes. Each test pins one of them at the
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
    private static let defaultContentSize = LaunchScenario.ContentSize.large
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

    /// Home's Notes as Roger's iPhone 17 Pro lays them out (TestFlight 1567.2, 9 November 2026: Display Zoom, a 320-pt layout, at
    /// one text size above the default; `home-moreZoomed` shots), with the longest values (`homeLongValues`). There "Slept 6 h 43
    /// min" stood beside the chevron as a column of letters and the pencil notes ran past their cards. Each card keeps its text:
    /// - **Inside the card:** no ink in the strip of pad between a card's trailing edge and the layout's (`ScreenPixels.inkWidth`):
    ///   before the fix "Your usual" reached 8 pt and "Then cloudy" 16 pt past their cards here (English; Chinese has no notes).
    /// - **No letter column:** today's road is less than `oneMoreLine` taller than the slope's card, so "Slept 10 h 43 min" sits on
    ///   one line (under the value); squeezed beside the mark into a few points it would stack five lines or more.
    @MainActor
    func testHomeNotesStayOnTheirCards() {
        continueAfterFailure = true
        for language in Self.languages {
            var scenario = LaunchScenario(
                .homeLongValues, language: language, contentSize: LaunchScenario.ContentSize.extraLarge, appearance: .light,
                screen: "homeMore"
            )
            scenario.extraArguments = LaunchScenario.zoomedLayout
            let app = AppLaunch.launch(scenario)
            // The summary line is there once the readouts are read; before that the cards would say "Not yet".
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.summary, in: app).waitForExistence(timeout: AppLaunch.timeout), language)
            // Notes opening scrolls the verdict's card up a moment after it appears (150 ms, then a 0.35 s ease-out).
            AppLaunch.settle(1.5)
            let strip = AppLaunch.element(AccessibilityID.Scene.bottomLinks, in: app)
            let fold: CGFloat = strip.exists ? strip.frame.minY : app.frame.maxY
            guard let pixels = ScreenPixels(screenOf: app) else {
                XCTFail("\(language): no screen shot to measure")
                app.terminate()
                continue
            }
            var heights: [String: CGFloat] = [:]
            for name in ["slope", "weather", "road"] {
                let entry = AppLaunch.element(AccessibilityID.Scene.entry(name), in: app)
                guard entry.exists else {
                    XCTFail("\(language): no \(name) card")
                    continue
                }
                let frame: CGRect = entry.frame
                heights[name] = frame.height
                let top: CGFloat = max(frame.minY, app.frame.minY)
                let bottom: CGFloat = min(frame.maxY, fold)
                guard bottom - top > 20 else { continue }
                // The pad right of the card: from just past its edge to the layout's edge (the entry spans the layout's width).
                let pad = CGRect(
                    x: frame.maxX - Self.cardInset + Self.edgeAllowance, y: top,
                    width: Self.cardInset - Self.edgeAllowance - 1, height: bottom - top
                )
                let ink: CGFloat = pixels.inkWidth(in: pad)
                XCTAssertEqual(ink, 0, "\(language): ink across \(ink) pt of the pad right of the \(name) card")
            }
            if let slope = heights["slope"], let road = heights["road"] {
                XCTAssertLessThan(
                    road, slope + Self.oneMoreLine,
                    "\(language): today's road is \(road) pt tall, the slope's card \(slope): \"Slept\" wraps beside the mark"
                )
            }
            app.terminate()
        }
    }

    /// The Notebook hub's road card (`notebook` shots; U-8, Roger on 20 November 2026): the value at the dashed line's end
    /// ("~9,100", "约 9,100") stays on its card. Before the fix, in Chinese, it ran past the card's trailing edge to the screen's
    /// (`notebook_zh-Hans_light_default.png`). The calm day's four-digit projection and the long day's five-digit one (18,645:
    /// `homeLongValues`), at the default size and at AX5, where Chinese puts the value over the line's end: no ink in the strip of
    /// pad between the card's trailing edge and the sheet's (`ScreenPixels.inkWidth`), as `testHomeNotesStayOnTheirCards` checks
    /// Home's Notes.
    @MainActor
    func testNotebookRoadValueStaysOnItsCard() {
        continueAfterFailure = true
        let sizes: [String] = [Self.defaultContentSize, LaunchScenario.ContentSize.accessibility5]
        for scenario in [LaunchScenario.Scenario.homeCalibrated, .homeLongValues] {
            for language in Self.languages {
                for size in sizes {
                    let name = "\(scenario.rawValue), \(language), \(size)"
                    let app = AppLaunch.launch(
                        LaunchScenario(scenario, language: language, contentSize: size, appearance: .light, screen: "notebook")
                    )
                    checkRoadCard(in: app, name: name)
                    app.terminate()
                }
            }
        }
    }

    /// The hub's road card on screen, then its trailing pad free of ink.
    @MainActor
    private func checkRoadCard(in app: XCUIApplication, name: String) {
        let card = AppLaunch.element(AccessibilityID.Notebook.card("road"), in: app)
        guard card.waitForExistence(timeout: AppLaunch.timeout) else {
            XCTFail("\(name): no road card")
            return
        }
        // At AX5 the card is under the energy card: drag the hub up a quarter of the screen at a time (a swipe would fling the
        // card past the top) until its drawing, the card's foot, is on screen.
        let sheet = AppLaunch.element(AccessibilityID.Notebook.sheet, in: app)
        var drags = 0
        while card.frame.maxY > app.frame.maxY - 8, drags < 8 {
            let from: XCUICoordinate = sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
            let to: XCUICoordinate = sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            from.press(forDuration: 0.05, thenDragTo: to)
            drags += 1
        }
        AppLaunch.settle(1)
        let frame: CGRect = card.frame
        // Only the part of the card the hub's scroll view shows: under the tabs (the scroll view starts at their foot) and above
        // the screen's bottom. At AX5 the card is taller than that view, so its frame reaches up under the tabs, the header and
        // past the sheet's top; measured from the screen's top, the strip took in the status bar and the dimmed Home above the
        // sheet, 12 pt of "ink" in every case (Mac round on 63921028, 24 November 2026).
        var scrollTop: CGFloat = app.frame.minY
        for raw in ["today", "week"] {
            let tab = AppLaunch.element(AccessibilityID.Notebook.tab(raw), in: app)
            if tab.exists {
                scrollTop = max(scrollTop, tab.frame.maxY)
            }
        }
        let top: CGFloat = max(frame.minY, scrollTop, app.frame.minY)
        let bottom: CGFloat = min(frame.maxY, app.frame.maxY)
        XCTAssertTrue(
            frame.maxY <= app.frame.maxY && bottom - top > Self.leastShownCard,
            "\(name): the road card's foot is not on screen (card \(frame), shown from \(top) to \(bottom))"
        )
        guard let pixels = ScreenPixels(screenOf: app) else {
            XCTFail("\(name): no screen shot to measure")
            return
        }
        // The pad right of the card: from just past its edge to the sheet's (the hub's cards are `cardInset` inside it).
        let pad = CGRect(
            x: frame.maxX + Self.edgeAllowance, y: top, width: Self.cardInset - Self.edgeAllowance - 1, height: bottom - top
        )
        let ink: CGFloat = pixels.inkWidth(in: pad)
        XCTAssertEqual(ink, 0, "\(name): ink across \(ink) pt of the pad right of the road card (pad \(pad))")
        if ink > 0 {
            // The screen as measured, so that a failure can be seen in the round's screenshots (`failure_…`).
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "roadCardPad_\(name.replacingOccurrences(of: ", ", with: "_"))"
            shot.lifetime = .keepAlways
            add(shot)
        }
    }

    /// A Notes card's trailing edge is this far inside its entry (`NotebookMetrics.pieceInset`), and its drawn edge may wander
    /// this far past that line. The hub's cards lie the same distance inside the sheet.
    private static let cardInset: CGFloat = 16
    private static let edgeAllowance: CGFloat = 3
    /// The least height of the road card the hub must show for its pad to be measured: its drawing, the value over or beside the
    /// dashed line's end, is more than this tall at every size.
    private static let leastShownCard: CGFloat = 80
    /// How much taller than the slope's card today's road may be at the pinned size: about one line of its context and the
    /// slope's eyebrow wrapping or not (each about 20 pt), well short of the five lines or more of a squeezed context.
    private static let oneMoreLine: CGFloat = 40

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
