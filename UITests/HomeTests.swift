import XCTest

/// Field Notebook 的首页（计划第 5 节第 2 步；D-UI-8）：四条读数点开同一个详情弹层、关闭键收起；身体年龄一打开就在（D-UI-25）。
/// 数据由 DEBUG 的样例来源答（`homeCalibrated`，D-UI-10 第 22 条）。只按 `AccessibilityID` 定位（第 8 节），双语都能跑。
///
/// Since D-UI-14 (26 October 2026) the four entries sit in the Notes section under the summary line, closed whenever Home is
/// entered: the tests tap "Notes" (`scene.notesToggle`) before they look for a row.
final class HomeTests: XCTestCase {

    /// The public Home shows the summary line and the toggle, not the rows; "Notes" unfolds them in place (no sheet) and folds
    /// them again, and the section is closed after the app has been in the background.
    @MainActor
    func testNotesUnfoldInPlace() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeCalibrated))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.summary, in: app).waitForExistence(timeout: AppLaunch.timeout), "读数读到了")
        let slope = AppLaunch.element(AccessibilityID.Scene.entry("slope"), in: app)
        XCTAssertFalse(slope.exists, "Home shows no rows until Notes is opened")
        let toggle = Self.revealNotesToggle(in: app)
        XCTAssertTrue(toggle.exists && toggle.isHittable)
        let closedValue = toggle.value as? String
        toggle.tap()
        XCTAssertTrue(slope.waitForExistence(timeout: AppLaunch.timeout), "Notes unfolds the rows")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Detail.sheet, in: app).exists, "in place, not in a sheet")
        XCTAssertNotEqual(AppLaunch.element(AccessibilityID.Scene.notesToggle, in: app).value as? String, closedValue, "the toggle says it is open")
        Self.revealNotesToggle(in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: slope), "Notes folds the rows again")

        Self.revealNotesToggle(in: app).tap()
        XCTAssertTrue(slope.waitForExistence(timeout: AppLaunch.timeout))
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.notesToggle, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: slope), "closed again after the background")
    }

    /// 四条读数各点开一次：弹层 `detail.sheet`、那一页 `detail.<条目>`，关闭键 `detail.close` 收起。
    @MainActor
    func testEntriesOpenTheirDetailPage() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeCalibrated))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).waitForExistence(timeout: AppLaunch.timeout))
        Self.openNotes(in: app)
        for entry in ["slope", "weather", "road", "bodyAge"] {  // Home's order since 23 October 2026 (body age last)
            let row = Self.revealEntry(entry, in: app)
            XCTAssertTrue(row.exists && row.isHittable, "首页有这一条：\(entry)")
            // Recovery is a word here; its milliseconds wait behind "See the numbers" on the page (D-UI-28).
            XCTAssertNil(row.label.range(of: "[0-9] ?ms", options: .regularExpression), "no milliseconds on Home: \(row.label)")
            Self.tapUpperHalf(of: row)
            let sheet = AppLaunch.element(AccessibilityID.Detail.sheet, in: app)
            XCTAssertTrue(sheet.waitForExistence(timeout: AppLaunch.timeout), "点开详情：\(entry)")
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.page(entry), in: app).waitForExistence(timeout: AppLaunch.timeout))
            AppLaunch.element(AccessibilityID.Detail.close, in: app).tap()
            XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet), "关闭键收起：\(entry)")
        }
    }

    /// A page answers in words; its numbers, ranges and charts are behind "See the numbers", which is closed whenever a page opens (D-UI-28,
    /// 25 December 2026).
    @MainActor
    func testTheNumbersWaitUntilAskedFor() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeCalibrated, screen: "detailSlope"))
        let headline = AppLaunch.element(AccessibilityID.Detail.headline, in: app)
        XCTAssertTrue(headline.waitForExistence(timeout: AppLaunch.timeout), "the answer")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.advice, in: app).exists, "what to do today")
        let chart = AppLaunch.element(AccessibilityID.Detail.slopeRangeGroup, in: app)
        XCTAssertFalse(chart.exists, "no chart before it is asked for")
        AppLaunch.reveal(AccessibilityID.Detail.numbers, in: app).tap()
        XCTAssertTrue(chart.waitForExistence(timeout: AppLaunch.timeout), "a tap brings the numbers and the chart")
        let row = AppLaunch.element(AccessibilityID.Detail.numbers, in: app)
        XCTAssertTrue(row.isHittable, "the row stays where it was")
        row.tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: chart), "a second one puts them away")
    }

    /// Body age needs no tap to be shown (D-UI-25; until 25 December 2026 it stood behind a veil until "Tap to show", and the veil
    /// came back whenever the app had been in the background): the entry opens the page with the number there, the number stays
    /// after the background, and the Notebook's card says it too.
    @MainActor
    func testBodyAgeIsOpenAtOnce() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeCalibrated))
        Self.openNotes(in: app)
        Self.tapUpperHalf(of: Self.revealEntry("bodyAge", in: app))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.page("bodyAge"), in: app).waitForExistence(timeout: AppLaunch.timeout))
        let value = AppLaunch.element(AccessibilityID.Detail.bodyAgeValue, in: app)
        XCTAssertTrue(value.waitForExistence(timeout: AppLaunch.timeout), "the page opens with the number, nothing to tap first")
        XCTAssertTrue(Self.saysANumber(value), "the number itself: \(value.label)")
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(value.waitForExistence(timeout: AppLaunch.timeout), "nothing covers it again after the background")
        app.terminate()

        // The card stands there from the first frame ("Not yet") and says the number once the readouts are read.
        let notebook = AppLaunch.launch(LaunchScenario(.homeCalibrated, screen: "notebook"))
        let card = AppLaunch.element(AccessibilityID.Notebook.card("bodyAge"), in: notebook)
        XCTAssertTrue(card.waitForExistence(timeout: AppLaunch.timeout), "the Notebook has the card")
        XCTAssertTrue(Self.saysANumber(card), "the card says the number: \(card.label)")
    }

    /// Waits until the element's words hold a figure (its label, as VoiceOver reads it).
    @MainActor
    private static func saysANumber(_ element: XCUIElement) -> Bool {
        waits(for: element) { words in words.rangeOfCharacter(from: .decimalDigits) != nil }
    }

    /// Waits until the element's words are the ones asked for.
    @MainActor
    private static func waits(for element: XCUIElement, toSay isRight: (String) -> Bool) -> Bool {
        let deadline = Date(timeIntervalSinceNow: AppLaunch.timeout)
        while Date() < deadline {
            if element.exists, isRight(element.label) { return true }
            AppLaunch.settle(0.25)
        }
        return false
    }

    /// A day on which the person looks old (the figure's daily age, phase 2): Notes lists "You today", which opens its page with the last
    /// seven nights, today's last. A touched night says itself in the line under the bars, in the place of the picture's rule, and a second
    /// touch brings the rule back (D-UI-28).
    @MainActor
    func testTodaysAgeOpensItsPage() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeOldTimer))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).waitForExistence(timeout: AppLaunch.timeout))
        Self.openNotes(in: app)
        let row = Self.revealEntry("figureAge", in: app)
        XCTAssertTrue(row.exists && row.isHittable, "Notes lists You today")
        Self.tapUpperHalf(of: row)
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.page("figureAge"), in: app).waitForExistence(timeout: AppLaunch.timeout))
        let week = AppLaunch.reveal(AccessibilityID.Detail.figureAgeWeek, in: app)
        XCTAssertTrue(week.exists, "the seven nights")
        for index in 0..<7 {
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.figureAgeDay(index), in: app).exists, "day \(index)")
        }
        let line = AppLaunch.reveal(AccessibilityID.Detail.figureAgeLine, in: app)
        let rule: String = line.label
        let today = AppLaunch.element(AccessibilityID.Detail.figureAgeDay(6), in: app)
        today.tap()
        XCTAssertTrue(Self.waits(for: line) { words in words != rule }, "a touched night says itself")
        today.tap()
        XCTAssertTrue(Self.waits(for: line) { words in words == rule }, "a second touch brings the rule back")
        AppLaunch.element(AccessibilityID.Detail.close, in: app).tap()
    }

    /// The Notebook hub (product v3): the header's button opens it over Home; a card opens its reading's detail page over the hub
    /// (the detail's close key folds that page only); the "Last 7 days" tab shows the ledger; the hub's close key folds it.
    @MainActor
    func testNotebookOpensFromHome() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeCalibrated))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.summary, in: app).waitForExistence(timeout: AppLaunch.timeout), "读数读到了")
        let button = AppLaunch.element(AccessibilityID.Scene.notebookButton, in: app)
        XCTAssertTrue(button.exists && button.isHittable, "Home's header has the Notebook button")
        button.tap()
        let hub = AppLaunch.element(AccessibilityID.Notebook.sheet, in: app)
        XCTAssertTrue(hub.waitForExistence(timeout: AppLaunch.timeout), "the button opens the hub")

        let card = AppLaunch.reveal(AccessibilityID.Notebook.card("slope"), in: app)
        XCTAssertTrue(card.exists && card.isHittable, "the hub has the recovery card")
        card.tap()
        let detail = AppLaunch.element(AccessibilityID.Detail.sheet, in: app)
        XCTAssertTrue(detail.waitForExistence(timeout: AppLaunch.timeout), "a card opens its detail page")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.page("slope"), in: app).waitForExistence(timeout: AppLaunch.timeout))
        AppLaunch.element(AccessibilityID.Detail.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: detail), "the detail's close key folds the page")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Notebook.sheet, in: app).exists, "the hub is still open under it")

        let week = AppLaunch.element(AccessibilityID.Notebook.tab("week"), in: app)
        XCTAssertTrue(week.waitForExistence(timeout: AppLaunch.timeout) && week.isHittable, "the hub has the Last 7 days tab")
        week.tap()
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Notebook.week, in: app).waitForExistence(timeout: AppLaunch.timeout), "the ledger")

        AppLaunch.element(AccessibilityID.Notebook.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: hub), "the hub's close key folds it")
    }

    /// The heads in the week tab answer as those on the page "You today" do (D-UI-25, 25 December 2026): a tap says that day's reason under
    /// the row, a second one takes it away. The row is one element for VoiceOver, so the test taps the place of its last day, today.
    @MainActor
    func testAHeadInTheWeekSaysWhy() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeOldTimer, screen: "notebookWeek"))
        let row = AppLaunch.element(AccessibilityID.Notebook.weekRow("figure"), in: app)
        XCTAssertTrue(row.waitForExistence(timeout: AppLaunch.timeout), "the person's row")
        AppLaunch.settle()
        let today = row.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5))
        today.tap()
        let reason = AppLaunch.element(AccessibilityID.Detail.figureAgeDayReason, in: app)
        XCTAssertTrue(reason.waitForExistence(timeout: AppLaunch.timeout), "why the person looked so that day")
        today.tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: reason), "a second tap takes it away")
    }

    /// The card at the foot of Details for somebody without one of the widgets (D-UI-25, 25 December 2026): a tap unfolds the steps, the
    /// close mark takes the card away, and it is not there when Details opens again.
    @MainActor
    func testTheWidgetCardSaysHowAndGoesForGood() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeCalibrated, screen: "widgetOffer"))
        let hub = AppLaunch.element(AccessibilityID.Notebook.sheet, in: app)
        XCTAssertTrue(hub.waitForExistence(timeout: AppLaunch.timeout), "Details opens")
        let card = AppLaunch.reveal(AccessibilityID.Notebook.widgetCard, in: app)
        XCTAssertTrue(card.exists && card.isHittable, "the card at the foot of Today")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Notebook.widgetSteps, in: app).exists, "the steps are asked for")
        card.tap()
        XCTAssertTrue(
            AppLaunch.element(AccessibilityID.Notebook.widgetSteps, in: app).waitForExistence(timeout: AppLaunch.timeout), "a tap says how"
        )
        AppLaunch.reveal(AccessibilityID.Notebook.widgetCardClose, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: card), "the close mark takes it away")

        AppLaunch.element(AccessibilityID.Notebook.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: hub))
        AppLaunch.element(AccessibilityID.Scene.notebookButton, in: app).tap()
        XCTAssertTrue(hub.waitForExistence(timeout: AppLaunch.timeout), "Details again")
        XCTAssertTrue(AppLaunch.reveal(AccessibilityID.Notebook.card("bodyAge"), in: app).exists, "its last card")
        XCTAssertFalse(card.exists, "for good")
    }

    /// The scene Home on an ordinary day is a picture (D-UI-30, 26 December 2026; `docs/plans/2026-12-26-picture-alone-and-living-widget.md`,
    /// 2): no sentence, no card at its foot and no Settings on it, but two marks a finger can hit, one for Details and one for the quick note.
    /// What it said until then is in Details (`testDetailsHoldsWhatLeftTheSceneHome`); the quick note is `CheckInTests`', and what a touch on
    /// the picture opens `HomeTouchTests`'.
    @MainActor
    func testTheSceneHomeIsAPicture() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeCalibrated).sceneHome())
        let note = AppLaunch.element(LaunchScenario.sceneSettledAnchor, in: app)
        XCTAssertTrue(note.waitForExistence(timeout: AppLaunch.timeout), "a settled picture")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).exists, "the picture")
        for identifier in [
            AccessibilityID.Scene.chromeLine, AccessibilityID.Scene.dayVerdict, AccessibilityID.Scene.summary, AccessibilityID.Scene.bottomLinks,
            AccessibilityID.Scene.settingsButton, AccessibilityID.Scene.startFocusButton,
        ] {
            XCTAssertFalse(AppLaunch.element(identifier, in: app).exists, "no \(identifier) on an ordinary day")
        }
        let details = AppLaunch.element(AccessibilityID.Scene.notebookButton, in: app)
        for (name, mark) in [("Details", details), ("the quick note", note)] {
            XCTAssertTrue(mark.isHittable, name)
            XCTAssertFalse(mark.label.isEmpty, "\(name) says what it is to VoiceOver")
            XCTAssertGreaterThanOrEqual(min(mark.frame.width, mark.frame.height), Self.leastTarget, "\(name) at \(mark.frame) is as large as a finger")
        }
        XCTAssertEqual(details.frame.midX, note.frame.midX, accuracy: 1, "one under the other")
    }

    /// What left the scene Home stands in Details: the day in one sentence as its title, Settings beside the close button, and the focus timer
    /// at the end of Today. Settings rises over Details and goes back there; the timer closes Details, and Home tells of the session.
    @MainActor
    func testDetailsHoldsWhatLeftTheSceneHome() {
        continueAfterFailure = false
        // The second day asks for nothing, as somebody new has it for six weeks: the person tells of it.
        for scenario in [LaunchScenario.Scenario.homeCalibrated, .homeNoAdvice] {
            let app = AppLaunch.launch(LaunchScenario(scenario).sceneHome())
            let details = Self.openDetails(in: app)
            let sentence = AppLaunch.element(AccessibilityID.Notebook.headline, in: app)
            XCTAssertTrue(sentence.waitForExistence(timeout: AppLaunch.timeout), "\(scenario): the day in one sentence")
            XCTAssertFalse(sentence.label.isEmpty, "\(scenario): in words")
            let today = AppLaunch.element(AccessibilityID.Notebook.tab("today"), in: app)
            XCTAssertLessThanOrEqual(sentence.frame.maxY, today.frame.minY + 1, "\(scenario): over the tabs")

            AppLaunch.element(AccessibilityID.Notebook.settings, in: app).tap()
            let settings = AppLaunch.element(AccessibilityID.Settings.screen, in: app)
            XCTAssertTrue(settings.waitForExistence(timeout: AppLaunch.timeout), "\(scenario): Settings over Details")
            AppLaunch.element(AccessibilityID.Settings.doneButton, in: app).tap()
            XCTAssertTrue(AppLaunch.waitForDisappearance(of: settings), "\(scenario): Settings closes")
            XCTAssertTrue(details.exists && sentence.exists, "\(scenario): back in Details")

            let timer = AppLaunch.reveal(AccessibilityID.Notebook.focusTimer, in: app)
            XCTAssertTrue(timer.exists && timer.isHittable, "\(scenario): the focus timer")
            XCTAssertFalse((timer.value as? String ?? "").isEmpty, "\(scenario): how long it runs, for VoiceOver")
            XCTAssertGreaterThanOrEqual(
                timer.frame.minY, AppLaunch.element(AccessibilityID.Notebook.card("bodyAge"), in: app).frame.maxY, "\(scenario): the last thing on Today"
            )
            timer.tap()
            XCTAssertTrue(AppLaunch.waitForDisappearance(of: details), "\(scenario): Details closes")
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Focus.headline, in: app).waitForExistence(timeout: AppLaunch.timeout), "\(scenario): the session runs")
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Focus.endButton, in: app).isHittable, "\(scenario): and can be ended")

            // One session at a time: while it runs there is no second one to start.
            _ = Self.openDetails(in: app)
            XCTAssertTrue(AppLaunch.reveal(AccessibilityID.Notebook.card("bodyAge"), in: app).exists)
            XCTAssertFalse(AppLaunch.element(AccessibilityID.Notebook.focusTimer, in: app).exists, "\(scenario): no second session")
            app.terminate()
        }
    }

    /// Opens Details by Home's mark, once it is there.
    @MainActor
    private static func openDetails(in app: XCUIApplication, line: UInt = #line) -> XCUIElement {
        let button = AppLaunch.element(AccessibilityID.Scene.notebookButton, in: app)
        XCTAssertTrue(button.waitForExistence(timeout: AppLaunch.timeout), "the way to Details", line: line)
        button.tap()
        let details = AppLaunch.element(AccessibilityID.Notebook.sheet, in: app)
        XCTAssertTrue(details.waitForExistence(timeout: AppLaunch.timeout), "Details", line: line)
        return details
    }

    /// The platform's least target, less half a point for the frames' rounding.
    private static let leastTarget: CGFloat = 43.5

    /// The scene Home's first run: until the person's own first picture a painted sample day stands there, with a sentence on where
    /// their own day is and the quick note, which is their own (D-UI-25, 25 December 2026, `docs/plans/2026-12-24-clear-first-minute.md`, 3.2;
    /// until then a blank page with the first-run words, "What comes when" and "See an example", which is what this test held). Here the
    /// person's nights come from WHOOP, as they can in the Internal build; what new people meet in every build they get is `SampleDayTests`.
    @MainActor
    func testSceneFirstRunIsTheSampleDay() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeFirstRun).sceneHome())
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Sample.status, in: app).waitForExistence(timeout: AppLaunch.timeout), "where their own day is")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Sample.stamp, in: app).exists, "whose day this is")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).exists, "the picture")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Scene.dayVerdict, in: app).exists, "no day's sentence before the first picture")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Sample.choice("rested"), in: app).exists, "one day, and nothing to choose")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Scene.exampleLink, in: app).exists, "the picture is the example")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.checkInLink, in: app).isHittable, "the quick note at the foot")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Scene.bottomLinks, in: app).exists, "and no card")
        AppLaunch.element(AccessibilityID.Scene.notebookButton, in: app).tap()
        let hub = AppLaunch.element(AccessibilityID.Notebook.sheet, in: app)
        XCTAssertTrue(hub.waitForExistence(timeout: AppLaunch.timeout), "Details of the sample day")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Sample.detailsStamp, in: app).exists, "which says whose day it is too")
        AppLaunch.element(AccessibilityID.Notebook.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: hub))
    }

    /// No word is laid over the figure (Roger, 26 November 2026: the notes covered the figure and spoiled the reading; the notes
    /// left the scene Home on 1 December 2026, D-UI-23, and the rule holds for the text that stays). In the scene Home's tour states
    /// (the standard phone, a steep rainy day, an old-timer's day, a Go morning's downhill, a Care morning's uphill with the
    /// grown-up, the smallest phone's layout, the largest text size), with DEBUG's marks of where the figure's frames reach
    /// (`-DVSceneMarks YES`). An ordinary day has the date alone and, as on a new phone (`-DVTouchHint YES`), the line that says the picture
    /// can be touched, on the grass over the grabber: it keeps off him, and out of the grabber's own touches.
    ///
    /// The tallest words are a focus session's: at the largest text size in the smallest phone's layout they are too tall to stand above the
    /// figure, and their scroll view ends above him. The column is measured on its first frame and moves into the scroll view on the next,
    /// so each case lets the page settle before it measures.
    @MainActor
    func testSceneWordsNeverCoverTheFigure() {
        let marks: [String] = LaunchScenario.sceneMarksArguments + LaunchScenario.touchHintArguments
        var small: LaunchScenario = LaunchScenario(.homeSteepRain).sceneHome()
        small.extraArguments += LaunchScenario.smallestPhoneLayout + marks
        let largestSize: String = LaunchScenario.ContentSize.accessibility5
        var smallLargest: LaunchScenario = LaunchScenario(.homeCalibrated, contentSize: largestSize).sceneHome()
        smallLargest.extraArguments += LaunchScenario.smallestPhoneLayout + marks
        var cases: [(name: String, scenario: LaunchScenario)] = [("375x667", small), ("375x667 largest text", smallLargest)]
        for (name, size) in [("a session", nil), ("a session, largest text", largestSize)] as [(String, String?)] {
            var session: LaunchScenario = LaunchScenario(.homeCalibrated, contentSize: size, screen: "firstFocus").sceneHome()
            session.extraArguments += LaunchScenario.smallestPhoneLayout + marks
            cases.append((name: name, scenario: session))
        }
        for (name, scenario) in [
            ("standard", LaunchScenario(.homeCalibrated).sceneHome()), ("steep rain", LaunchScenario(.homeSteepRain).sceneHome()),
            ("old-timer", LaunchScenario(.homeOldTimer).sceneHome()),
            ("largest text", LaunchScenario(.homeCalibrated, contentSize: largestSize).sceneHome()),
            // Go's downhill (D-UI-24): early on, the figure stands near the road's high left end, higher than on any other tier.
            ("go downhill", LaunchScenario(.homeGoDownhill).sceneHome()),
            // Care's uphill (D-UI-24) on a grown-up's day: the tallest body, so the reach the words keep off is his.
            ("care uphill", LaunchScenario(.homeCareUphill).sceneHome()),
            // The seated days (`homeCareUphillSeat`, `homeGoDownhillSeat`, `homeSteepRainSeat`) are not here: on this layout
            // each seat reaches no higher than its day's walking case above, so the words that clear the walk clear the seat.
            // Since 17 December 2026 `FigureReachTests.seatsNoHigherThanWalks` holds it for every body and slope (the older man's
            // seated row as high as his walking one, the grown-up's and the child's lower).
        ] {
            var marked: LaunchScenario = scenario
            marked.extraArguments += marks
            cases.append((name: name, scenario: marked))
        }
        for one in cases {
            let app = AppLaunch.launch(one.scenario)
            let isSession: Bool = one.scenario.screen != nil
            let anchor: String = isSession ? AccessibilityID.Focus.headline : LaunchScenario.sceneSettledAnchor
            XCTAssertTrue(AppLaunch.element(anchor, in: app).waitForExistence(timeout: AppLaunch.timeout), "\(one.name): a settled picture")
            let zones: [CGRect] = AppLaunch.figureZones(in: app, one.name)
            let line = AppLaunch.element(AccessibilityID.Scene.touchCaption, in: app)
            if isSession {
                AppLaunch.expectWords([AccessibilityID.Focus.headline, AccessibilityID.Focus.remindMe], offTheFigure: zones, one.name, in: app)
                XCTAssertFalse(line.exists, "\(one.name): nothing asks for a touch during a session")
            } else {
                XCTAssertFalse(AppLaunch.element(AccessibilityID.Scene.chromeLine, in: app).exists, "\(one.name): no sentence")
                // At the default text size the line has the room on every screen (`SceneNotebookHandleTests`); at the largest it may be left out.
                if one.scenario.contentSize != largestSize { XCTAssertTrue(line.exists, "\(one.name): the line that says what can be touched") }
                if line.exists {
                    AppLaunch.expectWords([AccessibilityID.Scene.touchCaption], offTheFigure: zones, one.name, in: app)
                    let grabber: CGRect = AppLaunch.element(AccessibilityID.Scene.handleMark, in: app).frame
                    XCTAssertLessThanOrEqual(line.frame.maxY, grabber.minY + 1, "\(one.name): the line at \(line.frame) over the grabber at \(grabber)")
                }
            }
            app.terminate()
        }
    }

    /// The Notebook's handle on the scene Home (21 November 2026, `SceneNotebookHandleView`): a tap on it opens the Notebook, and so
    /// does a pull up that starts on it (26 November 2026: the handle takes its own taps and pulls, `NotebookPull`; a pull let go
    /// past 96 pt opens the Notebook, one let go short of it falls back).
    ///
    /// Finding the handle: it is hidden from VoiceOver, so no query sees it, and working out its place here would copy the composition into the
    /// test. So the test asks DEBUG to mark the handle's target (`-DVSceneMarks YES`: `AccessibilityID.Scene.handleMark`, an invisible
    /// element over the handle that takes no touch) and touches the middle of that mark, which lands on the handle itself.
    ///
    /// At the largest text size in the smallest phone's layout the words over the picture, here a focus session's, scroll where they would
    /// reach the figure; a pull up from the picture under them opens the Notebook there too: the scroll view keeps its own scrolling, the
    /// rest of the page pulls (Roger, on his phone, 26 November 2026: a swipe under the notes' list did nothing).
    @MainActor
    func testNotebookHandleOpensTheNotebook() {
        continueAfterFailure = false
        var marked: LaunchScenario = LaunchScenario(.homeCalibrated).sceneHome()
        marked.extraArguments += LaunchScenario.sceneMarksArguments
        let app = AppLaunch.launch(marked)
        XCTAssertTrue(AppLaunch.element(LaunchScenario.sceneSettledAnchor, in: app).waitForExistence(timeout: AppLaunch.timeout), "a settled picture")
        let hub = AppLaunch.element(AccessibilityID.Notebook.sheet, in: app)

        Self.notebookHandle(in: app).tap()
        XCTAssertTrue(hub.waitForExistence(timeout: AppLaunch.timeout), "a tap on the handle opens the Notebook")
        AppLaunch.element(AccessibilityID.Notebook.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: hub), "the hub's close key folds it")

        // Let go short of the distance: the paper falls back, nothing opens.
        let start: XCUICoordinate = Self.notebookHandle(in: app)
        start.press(forDuration: 0.3, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -Self.shortPull)), withVelocity: .slow, thenHoldForDuration: 0.3)
        XCTAssertFalse(hub.waitForExistence(timeout: 2), "a pull let go short of 96 pt does not open the Notebook")

        let from: XCUICoordinate = Self.notebookHandle(in: app)
        let to: XCUICoordinate = from.withOffset(CGVector(dx: 0, dy: -Self.handleSwipe))
        from.press(forDuration: 0.05, thenDragTo: to)
        XCTAssertTrue(hub.waitForExistence(timeout: AppLaunch.timeout), "a pull up that starts on the handle opens the Notebook")
        AppLaunch.element(AccessibilityID.Notebook.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: hub))
        app.terminate()

        // The text in its scroll view: a pull up from the picture under it. The column is measured on its first frame and moves
        // into the scroll view on the next; were it to stand on the picture after all, the pull starts under the words.
        let largestSize: String = LaunchScenario.ContentSize.accessibility5
        var largestScenario: LaunchScenario = LaunchScenario(.homeCalibrated, contentSize: largestSize, screen: "firstFocus").sceneHome()
        largestScenario.extraArguments += LaunchScenario.smallestPhoneLayout
        let largest = AppLaunch.launch(largestScenario)
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Focus.headline, in: largest).waitForExistence(timeout: AppLaunch.timeout), "the session's words at the largest text size")
        let scroll = AppLaunch.element(AccessibilityID.Scene.textScroll, in: largest)
        let text: XCUIElement = scroll.waitForExistence(timeout: 2) ? scroll : AppLaunch.element(AccessibilityID.Scene.chromeLine, in: largest)
        let origin: XCUICoordinate = largest.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        let below: XCUICoordinate = origin.withOffset(CGVector(dx: text.frame.midX, dy: text.frame.maxY + 40))
        below.press(forDuration: 0.05, thenDragTo: below.withOffset(CGVector(dx: 0, dy: -Self.handleSwipe)))
        let largestHub = AppLaunch.element(AccessibilityID.Notebook.sheet, in: largest)
        XCTAssertTrue(largestHub.waitForExistence(timeout: AppLaunch.timeout), "a pull up from the picture under the text opens the Notebook")
    }

    /// Where the Notebook's handle takes its touches: the middle of DEBUG's mark of its target (`-DVSceneMarks YES`; the doc
    /// comment of `testNotebookHandleOpensTheNotebook` says why), which takes no touch itself, so a touch there lands on the
    /// handle. The mark stands on the grass, on one line with the quick note's.
    @MainActor
    private static func notebookHandle(in app: XCUIApplication) -> XCUICoordinate {
        let mark = AppLaunch.element(AccessibilityID.Scene.handleMark, in: app)
        XCTAssertTrue(mark.waitForExistence(timeout: AppLaunch.timeout), "the handle stands on the grass")
        let note = AppLaunch.element(AccessibilityID.Scene.checkInLink, in: app)
        XCTAssertTrue(note.waitForExistence(timeout: AppLaunch.timeout), "the quick note's mark")
        XCTAssertEqual(mark.frame.midY, note.frame.midY, accuracy: 1, "the handle at \(mark.frame), the note's mark at \(note.frame)")
        let origin: XCUICoordinate = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        return origin.withOffset(CGVector(dx: mark.frame.midX, dy: mark.frame.midY))
    }

    /// How far the pull from the handle travels up (the Notebook opens past 96 pt, `NotebookMotion.Pull.openDistance`).
    private static let handleSwipe: CGFloat = 200
    /// A pull let go well short of that, slowly, so that its throw does not carry it there.
    private static let shortPull: CGFloat = 40

    /// Opens the Notes section once the readouts are read (the summary line is there then; before, the rows would say "Not yet").
    @MainActor
    private static func openNotes(in app: XCUIApplication) {
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.summary, in: app).waitForExistence(timeout: AppLaunch.timeout), "读数读到了")
        let toggle = Self.revealNotesToggle(in: app)
        XCTAssertTrue(toggle.exists && toggle.isHittable, "Home has the Notes toggle")
        toggle.tap()
    }

    /// 点条目的上半（标签与那一句）：the part of a row at the page's lower edge that stands clear of the footer first (`revealEntry`).
    @MainActor
    private static func tapUpperHalf(of row: XCUIElement) {
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: upperQuarter)).tap()
    }

    /// Where `tapUpperHalf` taps, as a fraction of the row's height from its top.
    private static let upperQuarter: CGFloat = 0.25

    /// Brings an entry row into view (`AppLaunch.reveal`) and makes sure the tap that follows lands on it. Two things on Home can
    /// make `reveal`'s answer misleading for that tap (Mac close-out of 22 October 2026: "road", the last row and the only one
    /// that starts under the footer, was reported hittable, but tapping it opened no detail page):
    /// - The footer ("Start focus", "How do you feel?") sits below the scrolling page (since D-UI-15 v3; it used to float over
    ///   it). A row counts as hittable once its centre is, so a row lying mostly at the page's lower edge can pass while its
    ///   upper quarter, where the test taps, is not clear of the footer: the tap then misses the row.
    /// - The swipe that brings a lower row up flings the page, and the picture above animates without pause, so the test may
    ///   not wait for the page to come to rest: a tap on a page that is still scrolling only stops the scroll.
    /// So: wait until the row stops moving, and swipe on while the point to tap is not above the footer.
    @MainActor
    private static func revealEntry(_ entry: String, in app: XCUIApplication) -> XCUIElement {
        revealAboveFooter(AccessibilityID.Scene.entry(entry), clearFraction: upperQuarter, in: app)
    }

    /// The Notes toggle, brought wholly above the footer before it is tapped (`revealEntry`'s reasoning): with a verdict of
    /// three lines or a smaller simulator it starts under the footer, which `reveal` alone would report as hittable.
    @MainActor
    private static func revealNotesToggle(in app: XCUIApplication) -> XCUIElement {
        revealAboveFooter(AccessibilityID.Scene.notesToggle, clearFraction: 1, in: app)
    }

    /// Reveals an element and swipes on until the part of it down to `clearFraction` of its height (from its top) is above the
    /// footer, waiting for the page to rest before each check.
    @MainActor
    private static func revealAboveFooter(_ identifier: String, clearFraction: CGFloat, in app: XCUIApplication) -> XCUIElement {
        let element = AppLaunch.reveal(identifier, in: app)
        let footer = AppLaunch.element(AccessibilityID.Scene.bottomLinks, in: app)
        for _ in 0..<AppLaunch.maxSwipes {
            guard element.exists else { break }
            waitUntilStill(element)
            let frame: CGRect = element.frame
            let clearY: CGFloat = frame.minY + frame.height * clearFraction
            guard footer.exists, clearY >= footer.frame.minY else { break }
            app.swipeUp()
        }
        return element
    }

    /// Waits until the element's frame is the same twice in a row a quarter of a second apart (at most about two seconds).
    @MainActor
    private static func waitUntilStill(_ element: XCUIElement) {
        var last: CGRect = element.frame
        for _ in 0..<8 {
            AppLaunch.settle(0.25)
            guard element.exists else { return }
            let current: CGRect = element.frame
            if current == last { return }
            last = current
        }
    }
}
