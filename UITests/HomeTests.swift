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
            Self.tapUpperHalf(of: row)
            let sheet = AppLaunch.element(AccessibilityID.Detail.sheet, in: app)
            XCTAssertTrue(sheet.waitForExistence(timeout: AppLaunch.timeout), "点开详情：\(entry)")
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.page(entry), in: app).waitForExistence(timeout: AppLaunch.timeout))
            AppLaunch.element(AccessibilityID.Detail.close, in: app).tap()
            XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet), "关闭键收起：\(entry)")
        }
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
        let deadline = Date(timeIntervalSinceNow: AppLaunch.timeout)
        while Date() < deadline {
            if element.exists, element.label.rangeOfCharacter(from: .decimalDigits) != nil { return true }
            AppLaunch.settle(0.25)
        }
        return false
    }

    /// A day on which the person looks old (the figure's daily age, phase 2): Notes lists "You today", which opens its page with the week
    /// strip of seven days, today last, each of which says why (D-UI-25).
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
        XCTAssertTrue(week.exists, "the week strip")
        for index in 0..<7 {
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.figureAgeDay(index), in: app).exists, "day \(index)")
        }
        AppLaunch.element(AccessibilityID.Detail.figureAgeDay(6), in: app).tap()
        XCTAssertTrue(
            AppLaunch.element(AccessibilityID.Detail.figureAgeDayReason, in: app).waitForExistence(timeout: AppLaunch.timeout), "a tap on a day says why"
        )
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

    /// The scene Home (product v3, `-DVHome scene`): the picture, the day's verdict on it and nothing under the verdict; the header's
    /// Notebook and Settings buttons; the actions strip at the foot. Since 1 December 2026 no notes stand on the picture (Roger: they
    /// covered the figure; D-UI-23): the readings are the Notebook's Today cards, and the header's button is the way to them. What a
    /// touch on the picture and on the key row does (D-UI-25, 25 December 2026) is `HomeAnswersTests`'.
    @MainActor
    func testSceneHomeHasTheVerdictAndTheNotebook() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeCalibrated).sceneHome())
        XCTAssertTrue(AppLaunch.element(LaunchScenario.sceneSettledAnchor, in: app).waitForExistence(timeout: AppLaunch.timeout), "the day's verdict on a settled picture")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).exists, "the picture")
        // Roger, 28 November 2026 (the UI text audit's L1): no line under the verdict says why.
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.chromeLine, in: app).exists, "the verdict")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Scene.summary, in: app).exists, "no why line under the verdict")
        // The header's button opens the notebook, as a swipe up on the picture does.
        let button = AppLaunch.element(AccessibilityID.Scene.notebookButton, in: app)
        XCTAssertTrue(button.exists && button.isHittable, "the notebook button")
        button.tap()
        let hub = AppLaunch.element(AccessibilityID.Notebook.sheet, in: app)
        XCTAssertTrue(hub.waitForExistence(timeout: AppLaunch.timeout), "the button opens the notebook")
        AppLaunch.element(AccessibilityID.Notebook.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: hub))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.settingsButton, in: app).isHittable, "Settings keeps its button")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.startFocusButton, in: app).exists, "the actions strip is at the foot")
    }

    /// The scene Home's first run (UI plan lane 3 part 2, U-1 step 1): the page before the paint draws the first-run words and two
    /// quiet links, and nothing that would be empty yet. "What comes when" opens the first-run page as a sheet, as an entry does;
    /// "See an example" is there as on the classic Home. The first-run words are not the day's verdict (`dayVerdict`). The
    /// Notebook handle is hidden from accessibility on every page (DEBUG's mark of it is not asked for here), so no query here
    /// could see it: its absence on the first run is held by the pure plan (`SceneHomeSketchTests`) and seen in the
    /// `home-scene-firstRun` screenshots.
    @MainActor
    func testSceneFirstRunHasItsWordsAndLinks() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeFirstRun).sceneHome())
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.chromeLine, in: app).waitForExistence(timeout: AppLaunch.timeout), "the first-run words")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).exists, "the picture, a sketch on the page")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.exampleLink, in: app).isHittable, "See an example")
        XCTAssertFalse(AppLaunch.element(LaunchScenario.sceneSettledAnchor, in: app).exists, "no day's verdict before the first picture")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.startFocusButton, in: app).exists, "the actions strip is at the foot")
        let when = AppLaunch.element(AccessibilityID.Scene.firstRunWhenLink, in: app)
        XCTAssertTrue(when.exists && when.isHittable, "What comes when")
        when.tap()
        let sheet = AppLaunch.element(AccessibilityID.Detail.sheet, in: app)
        XCTAssertTrue(sheet.waitForExistence(timeout: AppLaunch.timeout), "the link opens a sheet")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.page("slope"), in: app).waitForExistence(timeout: AppLaunch.timeout), "the first-run page")
        AppLaunch.element(AccessibilityID.Detail.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet))
    }

    /// No word is laid over the figure (Roger, 26 November 2026: the notes covered the figure and spoiled the reading; the notes
    /// left the scene Home on 1 December 2026, D-UI-23, and the rule holds for the text that stays). In the scene Home's tour states
    /// (the standard phone, a steep rainy day, an old-timer's day, a Go morning's downhill, a Care morning's uphill with the
    /// grown-up, the smallest phone's layout, the largest text size) and in the smallest phone's layout at the largest text size,
    /// where the text column is too tall to stand above the figure, with DEBUG's marks of where the figure's frames reach
    /// (`-DVSceneMarks YES`): the verdict on the picture keeps off every zone, with the column's 8 pt of clearance less a point
    /// for rounding; with the column in its scroll view, the scroll view ends above the figure. The column is measured on its
    /// first frame and moves into the scroll view on the next, so each case lets the page settle before it measures.
    ///
    /// Then the same with each part's answer standing (D-UI-25, 25 December 2026): an answer takes the verdict's place with a line
    /// under it, and is often the longer of the two.
    @MainActor
    func testSceneWordsNeverCoverTheFigure() {
        let marks: [String] = LaunchScenario.sceneMarksArguments
        var small: LaunchScenario = LaunchScenario(.homeSteepRain).sceneHome()
        small.extraArguments += LaunchScenario.smallestPhoneLayout + marks
        let largestSize: String = LaunchScenario.ContentSize.accessibility5
        var smallLargest: LaunchScenario = LaunchScenario(.homeCalibrated, contentSize: largestSize).sceneHome()
        smallLargest.extraArguments += LaunchScenario.smallestPhoneLayout + marks
        var cases: [(name: String, scenario: LaunchScenario)] = [("375x667", small), ("375x667 largest text", smallLargest)]
        for (name, scenario) in [
            ("standard", LaunchScenario(.homeCalibrated).sceneHome()), ("steep rain", LaunchScenario(.homeSteepRain).sceneHome()),
            ("old-timer", LaunchScenario(.homeOldTimer).sceneHome()),
            ("largest text", LaunchScenario(.homeCalibrated, contentSize: largestSize).sceneHome()),
            // Go's downhill (D-UI-24): early on, the figure stands near the road's high left end, higher than on any other tier.
            ("go downhill", LaunchScenario(.homeGoDownhill).sceneHome()),
            // Care's uphill (D-UI-24) on a grown-up's day: the tallest body, so the reach the words keep off is his.
            ("care uphill", LaunchScenario(.homeCareUphill).sceneHome()),
            // The seated days (`homeCareUphillSeat`, `homeGoDownhillSeat`, `homeSteepRainSeat`) are not here: on this layout
            // each seat reaches no higher than its day's walking case above, under the same sentence, so the words that clear
            // the walk clear the seat. Since 17 December 2026 `FigureReachTests.seatsNoHigherThanWalks` holds it for every body
            // and slope (the older man's seated row as high as his walking one, the grown-up's and the child's lower).
        ] {
            var marked: LaunchScenario = scenario
            marked.extraArguments += marks
            cases.append((name: name, scenario: marked))
        }
        for one in cases {
            let app = AppLaunch.launch(one.scenario)
            XCTAssertTrue(AppLaunch.element(LaunchScenario.sceneSettledAnchor, in: app).waitForExistence(timeout: AppLaunch.timeout), "\(one.name): the day's verdict")
            let first = AppLaunch.element(AccessibilityID.Scene.figureReach(0), in: app)
            XCTAssertTrue(first.waitForExistence(timeout: AppLaunch.timeout), "\(one.name): the figure's reach is marked")
            AppLaunch.settle()
            var zones: [CGRect] = []
            while true {
                let zone = AppLaunch.element(AccessibilityID.Scene.figureReach(zones.count), in: app)
                guard zone.exists else { break }
                zones.append(zone.frame.insetBy(dx: -Self.figureClearance, dy: -Self.figureClearance))
            }
            XCTAssertFalse(zones.isEmpty, "\(one.name): zones")
            Self.expectWords(offTheFigure: zones, one.name, in: app)
            for part in ["sky", "hill", "you"] {
                let cell = AppLaunch.element(AccessibilityID.Scene.keyCell(part), in: app)
                XCTAssertTrue(cell.waitForExistence(timeout: AppLaunch.timeout), "\(one.name): the key row's cell \(part)")
                cell.tap()
                let answer = AppLaunch.element(AccessibilityID.Scene.answer, in: app)
                XCTAssertTrue(answer.waitForExistence(timeout: AppLaunch.timeout), "\(one.name): \(part) answers")
                AppLaunch.settle()
                Self.expectWords(offTheFigure: zones, "\(one.name), \(part) answering", in: app)
            }
            app.terminate()
        }
    }

    /// The words over the picture keep off every one of the figure's `zones`, where they stand on it; where they scroll, the scroll
    /// view ends above him.
    @MainActor
    private static func expectWords(offTheFigure zones: [CGRect], _ name: String, in app: XCUIApplication) {
        let scroll = AppLaunch.element(AccessibilityID.Scene.textScroll, in: app)
        if scroll.exists {
            let top: CGFloat = zones.map(\.minY).min() ?? .infinity
            XCTAssertLessThanOrEqual(scroll.frame.maxY, top, "\(name): the text's scroll view at \(scroll.frame) runs down onto the figure")
            return
        }
        let words = AppLaunch.element(AccessibilityID.Scene.chromeLine, in: app)
        XCTAssertTrue(words.exists, "\(name): the words")
        for zone in zones {
            XCTAssertFalse(words.frame.intersects(zone), "\(name): the words at \(words.frame) meet the figure's reach at \(zone)")
        }
    }

    /// The text column's least air over the figure's reach (`SceneTextColumn.figureClearance`, 8 pt), less a point for the frames'
    /// rounding.
    private static let figureClearance: CGFloat = 7

    /// The Notebook's handle on the scene Home (21 November 2026, `SceneNotebookHandleView`): a tap on it opens the Notebook, and so
    /// does a pull up that starts on it (26 November 2026: the handle takes its own taps and pulls, `NotebookPull`; a pull let go
    /// past 96 pt opens the Notebook, one let go short of it falls back).
    ///
    /// Finding the handle: it is hidden from VoiceOver, so no query sees it. Until 1 December 2026 the test placed it from the
    /// ground notes' frames (the middle of the band between the lowest note's words and the strip); the notes left the scene Home
    /// that day (D-UI-23). Its band now starts at the ground line's low end or the feet's lowest reach, which nothing on screen
    /// reports, and working them out here would copy the composition into the test. So the test asks DEBUG to mark the handle's
    /// target (`-DVSceneMarks YES`: `AccessibilityID.Scene.handleMark`, an invisible element over the handle that takes no touch)
    /// and touches the middle of that mark, which lands on the handle itself.
    ///
    /// At the largest text size in the smallest phone's layout the text column scrolls where it would reach the figure; a pull up
    /// from the picture under the text opens the Notebook there too: the scroll view keeps its own scrolling, the rest of the page
    /// pulls (Roger, on his phone, 26 November 2026: a swipe under the notes' list did nothing).
    @MainActor
    func testNotebookHandleOpensTheNotebook() {
        continueAfterFailure = false
        var marked: LaunchScenario = LaunchScenario(.homeCalibrated).sceneHome()
        marked.extraArguments += LaunchScenario.sceneMarksArguments
        let app = AppLaunch.launch(marked)
        XCTAssertTrue(AppLaunch.element(LaunchScenario.sceneSettledAnchor, in: app).waitForExistence(timeout: AppLaunch.timeout), "the day's verdict")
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
        // into the scroll view on the next; were it to stand on the picture after all, the pull starts under the verdict.
        var largestScenario: LaunchScenario = LaunchScenario(.homeCalibrated, contentSize: LaunchScenario.ContentSize.accessibility5).sceneHome()
        largestScenario.extraArguments += LaunchScenario.smallestPhoneLayout
        let largest = AppLaunch.launch(largestScenario)
        XCTAssertTrue(AppLaunch.element(LaunchScenario.sceneSettledAnchor, in: largest).waitForExistence(timeout: AppLaunch.timeout), "the day's verdict at the largest text size")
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
    /// handle. The mark stands on the sand, over the strip.
    @MainActor
    private static func notebookHandle(in app: XCUIApplication) -> XCUICoordinate {
        let mark = AppLaunch.element(AccessibilityID.Scene.handleMark, in: app)
        XCTAssertTrue(mark.waitForExistence(timeout: AppLaunch.timeout), "the handle stands on the sand")
        let strip = AppLaunch.element(AccessibilityID.Scene.bottomLinks, in: app)
        XCTAssertTrue(strip.waitForExistence(timeout: AppLaunch.timeout), "the strip")
        XCTAssertLessThanOrEqual(mark.frame.maxY, strip.frame.minY, "the handle at \(mark.frame) stands over the strip at \(strip.frame)")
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
