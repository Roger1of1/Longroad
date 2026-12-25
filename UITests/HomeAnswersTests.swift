import XCTest

/// The scene Home's answers (D-UI-25, 25 December 2026; `docs/plans/2026-12-24-clear-first-minute.md`, sections 3.3, 3.4 and 3.10): the
/// first touch on a part of the picture, or on its cell in the key row, answers at the top in the place of the day's sentence; the
/// second one opens the part's page.
///
/// - The parts of the picture have no element of their own (one clear layer hears all three, hidden from VoiceOver, which has the key
///   row), so the tests touch the middle of DEBUG's marks of their places (`-DVSceneMarks YES`), which take no touch themselves.
/// - An answer goes away by itself after eight seconds, but not in the UI tests' still mode (`LaunchScenario.motionPin`), where no
///   page changes by itself: the test of the time asks for the motion.
/// - The time does not run under VoiceOver or Switch Control. Neither can be switched on from here: `SceneTouchTests` holds that rule
///   (`SceneTouch.hold`). The accessibility text sizes share it and are tested here.
/// - Words that keep off the figure while an answer stands: `HomeTests.testSceneWordsNeverCoverTheFigure`.
final class HomeAnswersTests: XCTestCase {

    /// The parts, in the key row's order; the raw values are the app's (`ScenePart`).
    private enum Part: String, CaseIterable {
        case sky
        case hill
        case you

        var cell: String { AccessibilityID.Scene.keyCell(rawValue) }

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

    /// An old-timer's day, so that the person's answer has a reason and two numbers behind it.
    @MainActor
    func testTouchingThePictureAnswers() {
        continueAfterFailure = false
        let app = Self.open(.homeOldTimer)
        for part in Part.allCases {
            Self.place(of: part.mark, in: app).tap()
            Self.expectAnswer(of: part, in: app)
            Self.place(of: part.mark, in: app).tap()
            Self.expectPage(of: part, in: app)
            // Closing the page comes back to the answer.
            Self.expectAnswer(of: part, in: app)
        }
        Self.emptySky(in: app).tap()
        Self.expectTheDaysSentence(in: app, "the sky beside the pieces puts the answer away")
    }

    @MainActor
    func testTheKeyRowAnswersAndOpensThePages() {
        continueAfterFailure = false
        let app = Self.open(.homeCalibrated)
        let frames: [CGRect] = Part.allCases.map { AppLaunch.element($0.cell, in: app).frame }
        for frame in frames {
            XCTAssertGreaterThanOrEqual(min(frame.width, frame.height), Self.leastTarget, "a cell is as large as a finger: \(frame)")
        }
        for (left, right) in zip(frames, frames.dropFirst()) {
            XCTAssertLessThanOrEqual(left.maxX, right.minX, "Energy, Recovery, You today stand beside one another")
        }

        for part in Part.allCases {
            AppLaunch.element(part.cell, in: app).tap()
            Self.expectAnswer(of: part, in: app)
        }
        // The words are the same button as the cell that answers.
        AppLaunch.element(AccessibilityID.Scene.answer, in: app).tap()
        Self.expectPage(of: .you, in: app)

        AppLaunch.element(Part.hill.cell, in: app).tap()
        Self.expectAnswer(of: .hill, in: app)
        AppLaunch.element(Part.hill.cell, in: app).tap()
        Self.expectPage(of: .hill, in: app)
    }

    /// A day that asks for nothing, as somebody new has it for six weeks: the person tells of it, a touch on the words is a touch on
    /// the person, and the fact comes in under words that stay as they are.
    @MainActor
    func testADayWithoutASentenceIsToldByThePerson() {
        continueAfterFailure = false
        let app = Self.open(.homeNoAdvice, arguments: LaunchScenario.touchHintArguments)
        let words: String = AppLaunch.element(LaunchScenario.sceneSettledAnchor, in: app).label
        let answer: String? = AppLaunch.element(Part.you.cell, in: app).value as? String
        XCTAssertFalse(words.isEmpty, "Home is not without a word")
        XCTAssertEqual(answer?.hasPrefix(words), true, "the words are the person's answer: \(words)")

        AppLaunch.element(LaunchScenario.sceneSettledAnchor, in: app).tap()
        Self.expectAnswer(of: .you, in: app)
        XCTAssertEqual(AppLaunch.element(AccessibilityID.Scene.answer, in: app).label, words, "the same words, with the fact under them")
        AppLaunch.element(AccessibilityID.Scene.answer, in: app).tap()
        Self.expectPage(of: .you, in: app)
    }

    /// The road is a tap only: a finger that goes on belongs to the page, as everywhere else on the picture (`NotebookPull`).
    @MainActor
    func testAPullUpFromTheRoadOpensDetailsAndAsksNothing() {
        continueAfterFailure = false
        let app = Self.open(.homeCalibrated)
        let road: XCUICoordinate = Self.place(of: Part.hill.mark, in: app)
        road.press(forDuration: 0.05, thenDragTo: road.withOffset(CGVector(dx: 0, dy: -Self.pull)))
        let details = AppLaunch.element(AccessibilityID.Notebook.sheet, in: app)
        XCTAssertTrue(details.waitForExistence(timeout: AppLaunch.timeout), "a pull up that starts on the road opens Details")
        AppLaunch.element(AccessibilityID.Notebook.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: details))
        Self.expectTheDaysSentence(in: app, "the finger that pulled asked nothing")

        // Toward the middle: the mark stands beside him, near the screen's edge.
        let isLeft: Bool = AppLaunch.element(Part.hill.mark, in: app).frame.midX < app.frame.midX
        road.press(forDuration: 0.05, thenDragTo: road.withOffset(CGVector(dx: isLeft ? Self.slide : -Self.slide, dy: 0)))
        AppLaunch.settle()
        Self.expectTheDaysSentence(in: app, "a finger that slides along the road asks nothing")
    }

    @MainActor
    func testAnAnswerGoesAwayByItselfUnlessTheTextIsVeryLarge() {
        continueAfterFailure = false
        let app = Self.open(.homeCalibrated, arguments: Self.withMotion)
        let cell = AppLaunch.element(Part.hill.cell, in: app)
        cell.tap()
        Self.expectAnswer(of: .hill, in: app)
        // Well inside the eight seconds, for a slow simulator's sake.
        AppLaunch.settle(3)
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.answer, in: app).exists, "an answer stands for eight seconds")
        Self.expectTheDaysSentence(in: app, within: 12, "the day's sentence comes back by itself")

        // The time stands still while the part's page is open, and starts afresh when it closes.
        cell.tap()
        Self.expectAnswer(of: .hill, in: app)
        cell.tap()
        Self.expectPage(of: .hill, in: app, staysOpenFor: 9)
        Self.expectAnswer(of: .hill, in: app)
        app.terminate()

        let large = Self.open(.homeCalibrated, contentSize: LaunchScenario.ContentSize.accessibility3, arguments: Self.withMotion)
        AppLaunch.element(Part.hill.cell, in: large).tap()
        Self.expectAnswer(of: .hill, in: large)
        AppLaunch.settle(11)
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.answer, in: large).exists, "no limit at an accessibility text size")
    }

    /// At the largest text size the words stand in a scroll view that lies over the sky, and an answer has no limit of its own: a tap
    /// beside the words is a tap on the picture under them.
    @MainActor
    func testTheSkyUnderScrollingWordsHearsATap() {
        continueAfterFailure = false
        let app = Self.open(
            .homeCalibrated, contentSize: LaunchScenario.ContentSize.accessibility5, arguments: LaunchScenario.smallestPhoneLayout
        )
        AppLaunch.element(Part.hill.cell, in: app).tap()
        Self.expectAnswer(of: .hill, in: app)
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.textScroll, in: app).waitForExistence(timeout: AppLaunch.timeout), "the words scroll")
        // Beside the words, on the side away from the sky's piece: the empty sky.
        let words: CGRect = AppLaunch.element(AccessibilityID.Scene.chromeLine, in: app).frame
        let piece: CGRect = AppLaunch.element(Part.sky.mark, in: app).frame
        let x: CGFloat = piece.midX > words.midX ? words.minX - Self.beside : words.maxX + Self.beside
        Self.point(x, words.minY + Self.beside, in: app).tap()
        Self.expectTheDaysSentence(in: app, "the empty sky under the scroll view puts the answer away")
    }

    /// The line "Tap the road, the sky or the person" is part of the words over the picture, so the test sees it by their height.
    @MainActor
    func testTheHintStandsUntilTheFirstTouch() {
        continueAfterFailure = false
        let app = Self.open(.homeCalibrated, arguments: LaunchScenario.touchHintArguments)
        AppLaunch.settle()
        let words = AppLaunch.element(LaunchScenario.sceneSettledAnchor, in: app)
        let withTheHint: CGFloat = words.frame.height
        AppLaunch.element(Part.hill.cell, in: app).tap()
        Self.expectAnswer(of: .hill, in: app)
        Self.emptySky(in: app).tap()
        Self.expectTheDaysSentence(in: app, "the answer is put away")
        AppLaunch.settle()
        XCTAssertLessThan(words.frame.height, withTheHint - 12, "the line has done its work with the first touch")
    }

    // MARK: - Reaching and checking

    /// The launch argument that lets the notebook's motion run, and the answer's time with it.
    private static let withMotion: [String] = ["-DVMotion", "full"]
    /// The platform's least target, less half a point for the frames' rounding.
    private static let leastTarget: CGFloat = 43.5
    /// How far beside the words a tap is on the picture: inside their margins (22 pt on the left, 28 on the right).
    private static let beside: CGFloat = 10
    /// A pull that opens Details (past 96 pt, `NotebookMotion.Pull.openDistance`), and a slide along the road.
    private static let pull: CGFloat = 200
    private static let slide: CGFloat = 60
    /// How long an answer may take to show. It is there within a tenth of a second; the rest is for a slow simulator.
    private static let answerTimeout: TimeInterval = 5

    /// The scene Home on a settled day, its readings read (the cells are there then) and its places marked.
    @MainActor
    private static func open(
        _ scenario: LaunchScenario.Scenario, contentSize: String? = nil, arguments: [String] = []
    ) -> XCUIApplication {
        var home: LaunchScenario = LaunchScenario(scenario, contentSize: contentSize).sceneHome()
        home.extraArguments += LaunchScenario.sceneMarksArguments + arguments
        let app = AppLaunch.launch(home)
        XCTAssertTrue(AppLaunch.element(LaunchScenario.sceneSettledAnchor, in: app).waitForExistence(timeout: AppLaunch.timeout), "the day's sentence")
        for part in Part.allCases {
            XCTAssertTrue(AppLaunch.element(part.cell, in: app).waitForExistence(timeout: AppLaunch.timeout), "the key row's cell \(part)")
        }
        return app
    }

    /// The middle of a mark, on the screen.
    @MainActor
    private static func place(of mark: String, in app: XCUIApplication) -> XCUICoordinate {
        let element = AppLaunch.element(mark, in: app)
        XCTAssertTrue(element.waitForExistence(timeout: AppLaunch.timeout), "\(mark) is marked")
        return point(element.frame.midX, element.frame.midY, in: app)
    }

    /// The sky under its piece, well over the road: nothing answers there.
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

    /// The part answers: the words at the top are the ones its cell tells VoiceOver, and its cell is the chosen one, alone.
    @MainActor
    private static func expectAnswer(of part: Part, in app: XCUIApplication, line: UInt = #line) {
        let answer = AppLaunch.element(AccessibilityID.Scene.answer, in: app)
        let cell = AppLaunch.element(part.cell, in: app)
        let answers: Bool = comesTrue(within: answerTimeout) {
            guard answer.exists, cell.isSelected, let spoken = cell.value as? String else { return false }
            return !answer.label.isEmpty && spoken.hasPrefix(answer.label)
        }
        XCTAssertTrue(answers, "\(part) answers at the top, as its cell says it", line: line)
        for other in Part.allCases where other != part {
            XCTAssertFalse(AppLaunch.element(other.cell, in: app).isSelected, "one part answers at a time, not \(other) too", line: line)
        }
    }

    /// The day's own sentence stands at the top, and no part answers.
    @MainActor
    private static func expectTheDaysSentence(
        in app: XCUIApplication, within seconds: TimeInterval = answerTimeout, _ message: String, line: UInt = #line
    ) {
        let day = AppLaunch.element(LaunchScenario.sceneSettledAnchor, in: app)
        XCTAssertTrue(day.waitForExistence(timeout: seconds), message, line: line)
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Scene.answer, in: app).exists, message, line: line)
        for part in Part.allCases {
            XCTAssertFalse(AppLaunch.element(part.cell, in: app).isSelected, "\(message): \(part)", line: line)
        }
    }

    /// The part's page opens; its close key folds it after `seconds`.
    @MainActor
    private static func expectPage(of part: Part, in app: XCUIApplication, staysOpenFor seconds: TimeInterval = 0, line: UInt = #line) {
        let sheet = AppLaunch.element(AccessibilityID.Detail.sheet, in: app)
        XCTAssertTrue(sheet.waitForExistence(timeout: AppLaunch.timeout), "the second touch on \(part) opens a page", line: line)
        XCTAssertTrue(AppLaunch.element(part.page, in: app).waitForExistence(timeout: AppLaunch.timeout), "\(part)'s own page", line: line)
        if seconds > 0 { AppLaunch.settle(seconds) }
        AppLaunch.element(AccessibilityID.Detail.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet), "its close key folds it", line: line)
    }

    /// Whether `condition` comes true within `seconds`, looking five times a second.
    @MainActor
    private static func comesTrue(within seconds: TimeInterval, _ condition: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while !condition() {
            guard Date() < end else { return false }
            AppLaunch.settle(0.2)
        }
        return true
    }
}
