import XCTest

/// Field Notebook 的首页（计划第 5 节第 2 步；D-UI-8、D-UI-10 第 3 条）：四条读数点开同一个详情弹层、关闭键收起；身体年龄每次进入首页
/// 默认遮住，「Tap to show」原地显出、详情页「Hide on Home again」再遮上。数据由 DEBUG 的样例来源答（`homeCalibrated`，D-UI-10 第 22 条）。
/// 只按 `AccessibilityID` 定位（第 8 节），双语都能跑。
///
/// Since D-UI-14 (26 October 2026) the four entries sit in the Notes section under the summary line, closed whenever Home is
/// entered: the tests tap "Notes" (`scene.notesToggle`) before they look for a row.
final class HomeTests: XCTestCase {

    /// The public Home shows the summary line and the toggle, not the rows; "Notes" unfolds them in place (no sheet) and folds
    /// them again, and the section is closed after the app has been in the background, as the body-age veil is.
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
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.bodyAgeReveal, in: app).waitForExistence(timeout: AppLaunch.timeout), "读数读到了")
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

    /// 身体年龄默认遮住：「Tap to show」原地显出（不开弹层）；详情页「Hide on Home again」再遮上，回到首页又是「Tap to show」。
    @MainActor
    func testBodyAgeIsVeiledUntilShown() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeCalibrated))
        Self.openNotes(in: app)
        // 读数读到之前身体年龄是「还没有」（没有遮罩）：先等遮罩出现，再滑到能点。
        XCTAssertTrue(
            AppLaunch.element(AccessibilityID.Scene.bodyAgeReveal, in: app).waitForExistence(timeout: AppLaunch.timeout), "每次进入首页默认遮住"
        )
        let reveal = AppLaunch.reveal(AccessibilityID.Scene.bodyAgeReveal, in: app)
        reveal.tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: reveal), "原地显出")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Detail.sheet, in: app).exists, "显出不开弹层")

        Self.tapUpperHalf(of: AppLaunch.reveal(AccessibilityID.Scene.entry("bodyAge"), in: app))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.page("bodyAge"), in: app).waitForExistence(timeout: AppLaunch.timeout))
        // The screen after each swipe is kept if this fails (Mac round on 477ff45c: the page did not move for six swipes; the
        // charts' scrub no longer takes a vertical drag, `ChartScrubbing.swift`).
        let hide = AppLaunch.reveal(AccessibilityID.Detail.bodyAgeHide, in: app, evidence: self)
        XCTAssertTrue(hide.exists && hide.isHittable, "显出时详情页有「Hide on Home again」")
        hide.tap()
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.bodyAgeShow, in: app).waitForExistence(timeout: AppLaunch.timeout), "再遮上：详情页换成「Show」")
        let sheet = AppLaunch.element(AccessibilityID.Detail.sheet, in: app)
        AppLaunch.element(AccessibilityID.Detail.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet))
        XCTAssertTrue(AppLaunch.reveal(AccessibilityID.Scene.bodyAgeReveal, in: app).exists, "回到首页又是遮着的")
    }

    /// An old-timer's day (the figure's daily age, phase 2): Notes lists "Today's age", which opens its page with the week strip of
    /// seven days, today last.
    @MainActor
    func testTodaysAgeOpensItsPage() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeOldTimer))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).waitForExistence(timeout: AppLaunch.timeout))
        Self.openNotes(in: app)
        let row = Self.revealEntry("figureAge", in: app)
        XCTAssertTrue(row.exists && row.isHittable, "Notes lists today's age")
        Self.tapUpperHalf(of: row)
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.page("figureAge"), in: app).waitForExistence(timeout: AppLaunch.timeout))
        let week = AppLaunch.reveal(AccessibilityID.Detail.figureAgeWeek, in: app)
        XCTAssertTrue(week.exists, "the week strip")
        for index in 0..<7 {
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.figureAgeDay(index), in: app).exists, "day \(index)")
        }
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

    /// The scene Home (product v3, `-DVHome scene`): each annotation on the picture is a button that opens its entry's page (the sky's piece and
    /// the figure open the same pages by touch, with no element of their own for VoiceOver: the annotations are the way in). The calm
    /// sample day has no age; the old-timer's day has one.
    @MainActor
    func testSceneAnnotationsOpenTheirPages() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeCalibrated).sceneHome())
        XCTAssertTrue(AppLaunch.element(LaunchScenario.sceneReadoutsAnchor, in: app).waitForExistence(timeout: AppLaunch.timeout), "a note is there once the readouts are read")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).exists, "the picture")
        // Roger, 28 November 2026 (the UI text audit's L1): no line under the verdict says why; the notes say it.
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.chromeLine, in: app).exists, "the verdict")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Scene.summary, in: app).exists, "no why line under the verdict")
        for entry in ["weather", "slope", "road"] {
            let annotation = AppLaunch.element(AccessibilityID.Scene.annotation(entry), in: app)
            XCTAssertTrue(annotation.waitForExistence(timeout: AppLaunch.timeout) && annotation.isHittable, "the picture names the part: \(entry)")
            annotation.tap()
            let sheet = AppLaunch.element(AccessibilityID.Detail.sheet, in: app)
            XCTAssertTrue(sheet.waitForExistence(timeout: AppLaunch.timeout), "the annotation opens its page: \(entry)")
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.page(entry), in: app).waitForExistence(timeout: AppLaunch.timeout))
            AppLaunch.element(AccessibilityID.Detail.close, in: app).tap()
            XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet), "the close key folds the page: \(entry)")
        }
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
    /// quiet links, and nothing that would be empty yet: no note on the picture. "What comes when" opens the first-run page as a
    /// sheet, as an entry does; "See an example" is there as on the classic Home. The Notebook handle is hidden from accessibility
    /// on every page, so no query here could see it: its absence on the first run is held by the pure plan
    /// (`SceneHomeSketchTests`) and seen in the `home-scene-firstRun` screenshots.
    @MainActor
    func testSceneFirstRunHasItsWordsAndLinks() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeFirstRun).sceneHome())
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.chromeLine, in: app).waitForExistence(timeout: AppLaunch.timeout), "the first-run words")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).exists, "the picture, a sketch on the page")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.exampleLink, in: app).isHittable, "See an example")
        for entry in ["weather", "slope", "road", "figureAge"] {
            XCTAssertFalse(AppLaunch.element(AccessibilityID.Scene.annotation(entry), in: app).exists, "no note before the first picture: \(entry)")
        }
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

    /// No note is ever laid over the verdict or the strip (outside review A-1, 20 November 2026): on the standard phone, in the
    /// smallest phone's layout (375 x 667) on a steep rainy day, and at the largest text size, where the notes are a list under
    /// the verdict. Each note that is there is a hittable button whose frame meets none of the text block's. (The why line under
    /// the verdict is gone since 28 November 2026, L1; the notes now have its height.)
    @MainActor
    func testSceneNotesNeverOverlapTheText() {
        var small: LaunchScenario = LaunchScenario(.homeSteepRain).sceneHome()
        small.extraArguments += LaunchScenario.smallestPhoneLayout
        let largest: LaunchScenario = LaunchScenario(.homeCalibrated, contentSize: LaunchScenario.ContentSize.accessibility5).sceneHome()
        var cases: [(name: String, scenario: LaunchScenario, list: Bool?)] = []
        cases.append((name: "standard", scenario: LaunchScenario(.homeCalibrated).sceneHome(), list: false))
        cases.append((name: "375x667", scenario: small, list: nil))
        cases.append((name: "largest text", scenario: largest, list: true))
        for one in cases {
            let app = AppLaunch.launch(one.scenario)
            let anchor = AppLaunch.element(LaunchScenario.sceneReadoutsAnchor, in: app)
            XCTAssertTrue(anchor.waitForExistence(timeout: AppLaunch.timeout), "\(one.name): the readouts are read")
            XCTAssertFalse(AppLaunch.element(AccessibilityID.Scene.summary, in: app).exists, "\(one.name): no why line")
            let list = AppLaunch.element(AccessibilityID.Scene.notesList, in: app)
            if let expectsList = one.list {
                XCTAssertEqual(list.waitForExistence(timeout: 2), expectsList, "\(one.name): the notes as a list or on the picture")
            }
            let text: [XCUIElement] = [AppLaunch.element(AccessibilityID.Scene.chromeLine, in: app)]
            var blocks: [CGRect] = []
            for element in text where element.exists {
                blocks.append(element.frame.insetBy(dx: 0, dy: 1))
            }
            let strip = AppLaunch.element(AccessibilityID.Scene.startFocusButton, in: app)
            for entry in ["weather", "slope", "road"] {
                let note = AppLaunch.element(AccessibilityID.Scene.annotation(entry), in: app)
                XCTAssertTrue(note.waitForExistence(timeout: AppLaunch.timeout), "\(one.name): the note \(entry)")
                let frame: CGRect = note.frame.insetBy(dx: 0, dy: 1)
                for block in blocks {
                    XCTAssertFalse(frame.intersects(block), "\(one.name): \(entry) at \(note.frame) meets the text at \(block)")
                }
                if !list.exists, strip.exists {
                    XCTAssertFalse(frame.intersects(strip.frame), "\(one.name): \(entry) meets the strip")
                }
            }
            app.terminate()
        }
    }

    /// No word is laid over the figure (Roger, 26 November 2026: the notes covered the figure and spoiled the reading). In the
    /// scene Home's tour states (the standard phone, a steep rainy day, an old-timer's day with "You, today", the smallest phone's
    /// layout, the largest text size), with DEBUG's marks of where the figure's frames reach (`-DVFigureReach YES`): every note on
    /// the picture keeps its words (its button less the padding, `SceneAnnotationLayout.words(of:)`) and the verdict off every
    /// zone, with the layout's 8 pt of clearance less a point for rounding; with the notes as a list, the list ends above the
    /// figure. Without the why line (28 November 2026, L1) the notes stand higher where they can; they still keep off the figure.
    @MainActor
    func testSceneWordsNeverCoverTheFigure() {
        let marks: [String] = ["-DVFigureReach", "YES"]
        var small: LaunchScenario = LaunchScenario(.homeSteepRain).sceneHome()
        small.extraArguments += LaunchScenario.smallestPhoneLayout + marks
        var cases: [(name: String, scenario: LaunchScenario)] = [("375x667", small)]
        for (name, scenario) in [
            ("standard", LaunchScenario(.homeCalibrated).sceneHome()), ("steep rain", LaunchScenario(.homeSteepRain).sceneHome()),
            ("old-timer", LaunchScenario(.homeOldTimer).sceneHome()),
            ("largest text", LaunchScenario(.homeCalibrated, contentSize: LaunchScenario.ContentSize.accessibility5).sceneHome()),
        ] {
            var marked: LaunchScenario = scenario
            marked.extraArguments += marks
            cases.append((name: name, scenario: marked))
        }
        for one in cases {
            let app = AppLaunch.launch(one.scenario)
            XCTAssertTrue(AppLaunch.element(LaunchScenario.sceneReadoutsAnchor, in: app).waitForExistence(timeout: AppLaunch.timeout), "\(one.name): the readouts are read")
            let first = AppLaunch.element(AccessibilityID.Scene.figureReach(0), in: app)
            XCTAssertTrue(first.waitForExistence(timeout: AppLaunch.timeout), "\(one.name): the figure's reach is marked")
            var zones: [CGRect] = []
            while true {
                let zone = AppLaunch.element(AccessibilityID.Scene.figureReach(zones.count), in: app)
                guard zone.exists else { break }
                zones.append(zone.frame.insetBy(dx: -Self.figureClearance, dy: -Self.figureClearance))
            }
            XCTAssertFalse(zones.isEmpty, "\(one.name): zones")
            let list = AppLaunch.element(AccessibilityID.Scene.notesList, in: app)
            if list.exists {
                let top: CGFloat = zones.map(\.minY).min() ?? .infinity
                XCTAssertLessThanOrEqual(list.frame.maxY, top, "\(one.name): the notes' list at \(list.frame) runs down onto the figure")
            } else {
                var words: [(String, CGRect)] = []
                let verdict = AppLaunch.element(AccessibilityID.Scene.chromeLine, in: app)
                if verdict.exists { words.append((AccessibilityID.Scene.chromeLine, verdict.frame)) }
                for entry in ["weather", "figureAge", "slope", "road"] {
                    let note = AppLaunch.element(AccessibilityID.Scene.annotation(entry), in: app)
                    guard note.exists else { continue }
                    let frame: CGRect = note.frame
                    let dy: CGFloat = min(Self.notePaddingY, max((frame.height - 20) / 2, 0))
                    words.append((entry, frame.insetBy(dx: Self.notePaddingX, dy: dy)))
                }
                for (name, frame) in words {
                    for zone in zones {
                        XCTAssertFalse(frame.intersects(zone), "\(one.name): \(name) at \(frame) meets the figure's reach at \(zone)")
                    }
                }
            }
            app.terminate()
        }
    }

    /// The layout's least air between words and the figure's reach (`SceneAnnotationLayout.figureClearance`, 8 pt), less a point
    /// for the frames' rounding.
    private static let figureClearance: CGFloat = 7
    /// A note's button keeps this much round its words at the sides (`SceneAnnotationLayout.paddingX`).
    private static let notePaddingX: CGFloat = 8

    /// On an old-timer's day the picture also names the figure: "You, today" opens today's age page.
    @MainActor
    func testSceneNamesTheFigure() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeOldTimer).sceneHome())
        XCTAssertTrue(AppLaunch.element(LaunchScenario.sceneReadoutsAnchor, in: app).waitForExistence(timeout: AppLaunch.timeout))
        let annotation = AppLaunch.element(AccessibilityID.Scene.annotation("figureAge"), in: app)
        XCTAssertTrue(annotation.waitForExistence(timeout: AppLaunch.timeout) && annotation.isHittable, "the picture names the figure")
        annotation.tap()
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.page("figureAge"), in: app).waitForExistence(timeout: AppLaunch.timeout))
        AppLaunch.element(AccessibilityID.Detail.close, in: app).tap()
    }

    /// The Notebook's handle on the scene Home (21 November 2026, `SceneNotebookHandleView`): a tap on it opens the Notebook, and so
    /// does a pull up that starts on it (26 November 2026: the handle takes its own taps and pulls, `NotebookPull`; a pull let go
    /// past 96 pt opens the Notebook, one let go short of it falls back). The handle is hidden from VoiceOver, so the test finds
    /// its point from what is visible: the middle of the band between the lowest ground note's words and the strip, at the
    /// screen's centre. With the notes as a list (the largest text size), a pull up from the picture under the list opens it
    /// too: the list keeps its own scrolling, the rest of the page pulls (Roger, on his phone: a swipe there did nothing).
    @MainActor
    func testNotebookHandleOpensTheNotebook() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeCalibrated).sceneHome())
        XCTAssertTrue(AppLaunch.element(LaunchScenario.sceneReadoutsAnchor, in: app).waitForExistence(timeout: AppLaunch.timeout), "the readouts are read")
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

        // The notes as a list: a pull up from the picture under it.
        let largest = AppLaunch.launch(LaunchScenario(.homeCalibrated, contentSize: LaunchScenario.ContentSize.accessibility5).sceneHome())
        let list = AppLaunch.element(AccessibilityID.Scene.notesList, in: largest)
        XCTAssertTrue(list.waitForExistence(timeout: AppLaunch.timeout), "the notes are a list at the largest text size")
        let origin: XCUICoordinate = largest.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        let below: XCUICoordinate = origin.withOffset(CGVector(dx: list.frame.midX, dy: list.frame.maxY + 40))
        below.press(forDuration: 0.05, thenDragTo: below.withOffset(CGVector(dx: 0, dy: -Self.handleSwipe)))
        let largestHub = AppLaunch.element(AccessibilityID.Notebook.sheet, in: largest)
        XCTAssertTrue(largestHub.waitForExistence(timeout: AppLaunch.timeout), "with the notes as a list, a pull up under it opens the Notebook")
    }

    /// Where the Notebook's handle stands: the middle of the band from the lowest ground note's words (the note's button keeps
    /// `notePaddingY` round them) to the strip's top, at the screen's centre (`SceneNotebookHandle.place`).
    @MainActor
    private static func notebookHandle(in app: XCUIApplication) -> XCUICoordinate {
        var bandTop: CGFloat = 0
        for entry in ["slope", "road"] {
            let note = AppLaunch.element(AccessibilityID.Scene.annotation(entry), in: app)
            XCTAssertTrue(note.waitForExistence(timeout: AppLaunch.timeout), "the ground note \(entry)")
            bandTop = max(bandTop, note.frame.maxY - notePaddingY)
        }
        let strip = AppLaunch.element(AccessibilityID.Scene.bottomLinks, in: app)
        XCTAssertTrue(strip.waitForExistence(timeout: AppLaunch.timeout), "the strip")
        let middle: CGFloat = (bandTop + strip.frame.minY) / 2
        XCTAssertTrue(strip.frame.minY - bandTop > 29, "the band holds at least the grabber: \(bandTop) to \(strip.frame.minY)")
        let screen: CGRect = app.windows.firstMatch.frame
        let origin: XCUICoordinate = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        return origin.withOffset(CGVector(dx: screen.midX, dy: middle))
    }

    /// A note's button keeps this much round its words, above and below (`SceneAnnotationLayout.paddingY`).
    private static let notePaddingY: CGFloat = 12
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

    /// 点条目的上半（标签与那一句）：遮着的身体年龄那一条，量值行里叠着单独可点的「Tap to show」，点正中可能点到它。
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
