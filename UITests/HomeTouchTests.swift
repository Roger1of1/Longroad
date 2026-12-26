import XCTest

/// One touch on the scene Home's picture (D-UI-29, 25 December 2026; `docs/plans/2026-12-25-coast-and-pages.md`, section 8): the road, the
/// sky's piece and the person each open the page that explains them, and Home stays as it was behind it. For a part of that day the first
/// touch was answered in the headline's place and the second opened the page (D-UI-25), which is what these tests held.
///
/// - The parts of the picture have no element of their own (one clear layer hears all three, hidden from VoiceOver, which has the
///   picture's actions for the same pages), so the tests touch the middle of DEBUG's marks of their places (`-DVSceneMarks YES`). The marks
///   take no touch themselves, and a part's is there once a touch on it opens its page.
/// - VoiceOver's actions cannot be performed from here: `SceneTouchTests` holds their names, and the round on the phone tries them.
/// - Words that keep off the figure: `HomeTests.testSceneWordsNeverCoverTheFigure`. The sample day's touches: `SampleDayTests`.
final class HomeTouchTests: XCTestCase {

    private enum Part: String, CaseIterable {
        case sky
        case hill
        case you

        /// DEBUG's mark of its place on the picture.
        var mark: String {
            switch self {
            case .sky: AccessibilityID.Scene.skyPiece
            case .hill: AccessibilityID.Scene.hill
            case .you: AccessibilityID.Scene.figure
            }
        }

        /// Its page (`HomeLayout.Entry`'s raw values).
        var page: String {
            switch self {
            case .sky: AccessibilityID.Detail.page("weather")
            case .hill: AccessibilityID.Detail.page("slope")
            case .you: AccessibilityID.Detail.page("figureAge")
            }
        }
    }

    /// Each part opens its page at the first touch, and closing the page leads back to the same sentence. What explains nothing opens
    /// nothing: the sky beside its piece, and the sentence itself.
    @MainActor
    func testATouchOnThePictureOpensItsPage() {
        continueAfterFailure = false
        let app = Self.open(.homeOldTimer)
        let words: String = Self.sentence(in: app).label
        for part in Part.allCases {
            Self.place(of: part, in: app).tap()
            Self.expectPage(of: part, in: app)
            XCTAssertEqual(Self.sentence(in: app).label, words, "Home says what it said before \(part)'s page")
        }
        Self.emptySky(in: app).tap()
        Self.expectNoPage(in: app, "the sky beside its piece")
        Self.sentence(in: app).tap()
        Self.expectNoPage(in: app, "the day's sentence")
    }

    /// A day that asks for nothing, as somebody new has it for six weeks: the person tells of it at the top, and his page is a touch on
    /// him away, not on the words.
    @MainActor
    func testADayWithoutASentenceIsToldByThePerson() {
        continueAfterFailure = false
        let app = Self.open(.homeNoAdvice)
        XCTAssertFalse(Self.sentence(in: app).label.isEmpty, "Home is not without a word")
        Self.sentence(in: app).tap()
        Self.expectNoPage(in: app, "the person's sentence")
        Self.place(of: .you, in: app).tap()
        Self.expectPage(of: .you, in: app)
    }

    /// The road is a tap only: a finger that goes on belongs to the page, as everywhere else on the picture (`NotebookPull`).
    @MainActor
    func testAPullUpFromTheRoadOpensDetailsAndNoPage() {
        continueAfterFailure = false
        let app = Self.open(.homeCalibrated)
        let road: XCUICoordinate = Self.place(of: .hill, in: app)
        road.press(forDuration: 0.05, thenDragTo: road.withOffset(CGVector(dx: 0, dy: -Self.pull)))
        let details = AppLaunch.element(AccessibilityID.Notebook.sheet, in: app)
        XCTAssertTrue(details.waitForExistence(timeout: AppLaunch.timeout), "a pull up that starts on the road opens Details")
        AppLaunch.element(AccessibilityID.Notebook.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: details))
        Self.expectNoPage(in: app, "the finger that pulled")

        // Toward the middle: the mark stands beside him, near the screen's edge.
        let isLeft: Bool = AppLaunch.element(Part.hill.mark, in: app).frame.midX < app.frame.midX
        road.press(forDuration: 0.05, thenDragTo: road.withOffset(CGVector(dx: isLeft ? Self.slide : -Self.slide, dy: 0)))
        Self.expectNoPage(in: app, "a finger that slides along the road")
    }

    /// "Tap the road, the sky or the person" stands under the grabber and over the foot card. A finger on its words means the road they lie
    /// on; and once the picture has been touched the line has done its work.
    @MainActor
    func testTheLineUnderTheGrabberStandsUntilTheFirstTouch() {
        continueAfterFailure = false
        let app = Self.open(.homeCalibrated, arguments: LaunchScenario.touchHintArguments)
        let line = AppLaunch.element(AccessibilityID.Scene.touchCaption, in: app)
        XCTAssertTrue(line.waitForExistence(timeout: AppLaunch.timeout), "the line that says what can be touched")
        XCTAssertFalse(line.label.isEmpty, "in words")
        AppLaunch.settle()
        let grabber: CGRect = AppLaunch.element(AccessibilityID.Scene.handleMark, in: app).frame
        let foot: CGRect = AppLaunch.element(AccessibilityID.Scene.bottomLinks, in: app).frame
        XCTAssertGreaterThanOrEqual(line.frame.minY, grabber.maxY - 1, "under the grabber's target")
        XCTAssertLessThanOrEqual(line.frame.maxY, foot.minY - Self.air, "over the foot card")

        Self.point(line.frame.midX, line.frame.midY, in: app).tap()
        Self.expectPage(of: .hill, in: app)
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: line), "gone with the first touch")
    }

    /// At the largest text size the words over the picture scroll, in a view of their own over the sky. The person and the road under it
    /// are touched as ever.
    @MainActor
    func testTheRoadAndThePersonAtTheLargestTextSize() {
        continueAfterFailure = false
        let app = Self.open(
            .homeCalibrated, contentSize: LaunchScenario.ContentSize.accessibility5, arguments: LaunchScenario.smallestPhoneLayout
        )
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.textScroll, in: app).waitForExistence(timeout: AppLaunch.timeout), "the words scroll")
        for part in [Part.you, .hill] {
            Self.place(of: part, in: app).tap()
            Self.expectPage(of: part, in: app)
        }
    }

    /// The widget's link names what the widget's line was about, and its page opens over Home (`longroad://scene?answer=…`); the plain link
    /// opens Home and nothing more. The link reaches the app as the system would hand it over (`-DVLink`, `DebugLaunchScreen.link`).
    @MainActor
    func testTheWidgetsLinkOpensThePageOfItsLine() {
        continueAfterFailure = false
        for (name, part) in [("person", Part.you), ("recovery", .hill), ("energy", .sky)] {
            let app = Self.open(.homeCalibrated, arguments: LaunchScenario.linkArguments("longroad://scene?answer=" + name))
            Self.expectPage(of: part, in: app)
            XCTAssertTrue(Self.sentence(in: app).exists, "Home under it")
            app.terminate()
        }
        let plain = Self.open(.homeCalibrated, arguments: LaunchScenario.linkArguments("longroad://scene"))
        Self.expectNoPage(in: plain, "a line that is Home's own sentence")
    }

    // MARK: - Reaching and checking

    /// A pull that opens Details (past 96 pt, `NotebookMotion.Pull.openDistance`), and a slide along the road.
    private static let pull: CGFloat = 200
    private static let slide: CGFloat = 60
    /// The line's least air over the foot card (`SceneNotebookHandle.air`, 15 pt), less a point for the frames' rounding.
    private static let air: CGFloat = 14
    /// How long nothing may come up before a touch counts as one that opens nothing.
    private static let quiet: TimeInterval = 2

    /// The scene Home on a settled day, its places marked; the marks of its parts are there once its readings are read.
    @MainActor
    private static func open(
        _ scenario: LaunchScenario.Scenario, contentSize: String? = nil, arguments: [String] = []
    ) -> XCUIApplication {
        var home: LaunchScenario = LaunchScenario(scenario, contentSize: contentSize).sceneHome()
        home.extraArguments += LaunchScenario.sceneMarksArguments + arguments
        let app = AppLaunch.launch(home)
        XCTAssertTrue(sentence(in: app).waitForExistence(timeout: AppLaunch.timeout), "the day's sentence")
        return app
    }

    /// The sentence at the top of the picture.
    @MainActor
    private static func sentence(in app: XCUIApplication) -> XCUIElement {
        AppLaunch.element(LaunchScenario.sceneSettledAnchor, in: app)
    }

    /// The middle of a part of the picture, on the screen.
    @MainActor
    private static func place(of part: Part, in app: XCUIApplication, line: UInt = #line) -> XCUICoordinate {
        let mark = AppLaunch.element(part.mark, in: app)
        XCTAssertTrue(mark.waitForExistence(timeout: AppLaunch.timeout), "\(part) can be touched", line: line)
        return point(mark.frame.midX, mark.frame.midY, in: app)
    }

    /// The sky under its piece, well over the road.
    @MainActor
    private static func emptySky(in app: XCUIApplication) -> XCUICoordinate {
        let piece = AppLaunch.element(Part.sky.mark, in: app)
        XCTAssertTrue(piece.waitForExistence(timeout: AppLaunch.timeout), "the sky's piece is marked")
        return point(piece.frame.midX, piece.frame.maxY + 40, in: app)
    }

    @MainActor
    private static func point(_ x: CGFloat, _ y: CGFloat, in app: XCUIApplication) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: x, dy: y))
    }

    /// The part's own page opens, and its close key folds it.
    @MainActor
    private static func expectPage(of part: Part, in app: XCUIApplication, line: UInt = #line) {
        let sheet = AppLaunch.element(AccessibilityID.Detail.sheet, in: app)
        XCTAssertTrue(sheet.waitForExistence(timeout: AppLaunch.timeout), "a page opens for \(part)", line: line)
        XCTAssertTrue(AppLaunch.element(part.page, in: app).waitForExistence(timeout: AppLaunch.timeout), "\(part)'s own page", line: line)
        AppLaunch.element(AccessibilityID.Detail.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet), "its close key folds it", line: line)
        XCTAssertTrue(sentence(in: app).waitForExistence(timeout: AppLaunch.timeout), "back on Home", line: line)
    }

    /// Neither a page nor Details comes up.
    @MainActor
    private static func expectNoPage(in app: XCUIApplication, _ what: String, line: UInt = #line) {
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Detail.sheet, in: app).waitForExistence(timeout: quiet), "\(what) opens no page", line: line)
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Notebook.sheet, in: app).exists, "\(what) opens no Details", line: line)
    }
}
