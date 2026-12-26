import XCTest

/// 专注的关键流程（阶段 6 Task 10，第 8 节；Field Notebook A1、例外 E1）：已解锁（`unlocked`）时首页页脚的「Start focus」→ 按下即开始
///（没有 1.5 秒的取消窗，D-UI-10 第 2 条；桩里识别不是运动，开的是读书）、会话条目出现、同一颗按钮原地变「End focus」→ 结束弹层
///（五张自评的脸；a session ended at once has no sentence and no numbers, D-UI-28）→ 点第四张脸 → 弹层收起、会话条目不在、按钮变回「Start focus」。
/// 画上没有手势了（单击 / 双击画面开专注删了）。
/// 只按 `AccessibilityID` 定位（第 8 节），双语都能跑。
final class FocusSessionTests: XCTestCase {

    @MainActor
    func testStartFocusButtonStartsThenEndAndRate() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.unlocked))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).waitForExistence(timeout: AppLaunch.timeout))
        let start = AppLaunch.element(AccessibilityID.Scene.startFocusButton, in: app)
        XCTAssertTrue(start.waitForExistence(timeout: AppLaunch.timeout), "空闲时页脚是「Start focus」")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Focus.panel, in: app).exists, "还没开始：没有会话条目")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Focus.endButton, in: app).exists)

        start.tap()
        let panel = AppLaunch.element(AccessibilityID.Focus.panel, in: app)
        XCTAssertTrue(panel.waitForExistence(timeout: AppLaunch.timeout), "按下即开始，会话条目出现")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Focus.segmentRatingStrip, in: app).exists, "读段里没有分段自评")
        // U-10: focus is taught at its first use, on the reading stretch, until a walk has begun once.
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Focus.firstUse, in: app).waitForExistence(timeout: AppLaunch.timeout), "the first-use lines")
        // The progress word is not printed (Roger, 28 November 2026, the UI text audit's L13): the timer shape says it to
        // VoiceOver, one element with the stretch's name and the word as its value.
        let progress = AppLaunch.element(AccessibilityID.Focus.progress, in: app)
        XCTAssertTrue(progress.waitForExistence(timeout: AppLaunch.timeout), "the timer shape is one element")
        XCTAssertFalse(progress.label.isEmpty, "named for the stretch")
        XCTAssertFalse((progress.value as? String ?? "").isEmpty, "its value is the progress word")

        let end = AppLaunch.element(AccessibilityID.Focus.endButton, in: app)
        XCTAssertTrue(end.waitForExistence(timeout: AppLaunch.timeout), "同一颗按钮原地变「End focus」")
        XCTAssertFalse(start.exists, "会话中没有「Start focus」")
        end.tap()

        let sheet = AppLaunch.element(AccessibilityID.Focus.endSheet, in: app)
        XCTAssertTrue(sheet.waitForExistence(timeout: AppLaunch.timeout), "结束弹层（自评）")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Focus.skipButton, in: app).exists, "自评开着（缺省）：有 Skip，没有 OK")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Focus.okButton, in: app).exists)
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Detail.numbers, in: app).exists, "no numbers for a session ended at once")

        let fourth = AppLaunch.element(AccessibilityID.Focus.ratingFace(4), in: app)
        XCTAssertTrue(fourth.waitForExistence(timeout: AppLaunch.timeout))
        fourth.tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet), "点一张脸即收起")
        XCTAssertFalse(panel.exists, "会话已结束：会话条目不在")
        XCTAssertTrue(start.waitForExistence(timeout: AppLaunch.timeout), "按钮变回「Start focus」")
    }

    /// On a walk the first-use lines are not shown (the sample walk, `-DVScreen segmentRating`). That they stay gone on the
    /// reading stretches after a walk is the model's (`SceneScreenFocusTests.firstUseUntilTheFirstWalk`): a UI test cannot wait
    /// the 25 minutes to a walk.
    @MainActor
    func testFirstUseLinesAreNotOnAWalk() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.unlocked, screen: "segmentRating"))
        let panel = AppLaunch.element(AccessibilityID.Focus.panel, in: app)
        XCTAssertTrue(panel.waitForExistence(timeout: AppLaunch.timeout), "the sample walk's session entry")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Focus.firstUse, in: app).exists, "no first-use lines on a walk")
    }

    // MARK: - The scene Home (D-UI-25, 25 December 2026; `docs/plans/2026-12-24-clear-first-minute.md`, 3.10 j and 3.12 g)

    /// A session there has no card over the picture. Its words stand under the date, with "Remind me then" under them on a first session,
    /// both clear of the person, and what runs stands over "End focus" in the card at the foot, the only time one stands there (D-UI-30). The
    /// reminder is asked for once (a stub answers for the system). The road still opens its page, and the session's words are there behind
    /// it; the line that says what can be touched waits until the session is over. After the session Home is the picture alone again, and a
    /// second one starts from Details. On the standard phone and in the smallest one's layout.
    @MainActor
    func testAFirstSessionOnTheSceneHome() {
        continueAfterFailure = false
        for (name, layout) in [("standard", [String]()), ("375x667", LaunchScenario.smallestPhoneLayout)] {
            let app = Self.launchOnTheSceneHome(screen: "firstFocus", arguments: layout + LaunchScenario.touchHintArguments)
            let words = AppLaunch.element(AccessibilityID.Focus.headline, in: app)
            XCTAssertTrue(words.waitForExistence(timeout: AppLaunch.timeout), "\(name): the session's words")
            XCTAssertFalse((words.value as? String ?? "").isEmpty, "\(name): and what comes next")
            let note = AppLaunch.element(LaunchScenario.sceneSettledAnchor, in: app)
            XCTAssertFalse(note.exists, "\(name): the card stands where the quick note's mark does")
            let reminder = AppLaunch.element(AccessibilityID.Focus.remindMe, in: app)
            XCTAssertTrue(reminder.isHittable, "\(name): a first session offers a reminder of its walk")
            let row = AppLaunch.element(AccessibilityID.Focus.panel, in: app)
            XCTAssertTrue(row.exists, "\(name): what runs, in the card at the foot")
            let line = AppLaunch.element(AccessibilityID.Scene.touchCaption, in: app)
            XCTAssertFalse(line.exists, "\(name): nothing asks for a touch during a session")
            AppLaunch.expectWords(
                [AccessibilityID.Focus.headline, AccessibilityID.Focus.remindMe], offTheFigure: AppLaunch.figureZones(in: app, name), name, in: app
            )
            let end = AppLaunch.element(AccessibilityID.Focus.endButton, in: app)
            let button: CGRect = end.frame
            XCTAssertLessThanOrEqual(row.frame.maxY, button.minY + 1, "\(name): the row stands over the button")

            reminder.tap()
            XCTAssertTrue(AppLaunch.waitForDisappearance(of: reminder), "\(name): asked once, the offer has gone")
            XCTAssertTrue(words.exists, "\(name): and the session's words stay")

            end.tap()
            let sheet = AppLaunch.element(AccessibilityID.Focus.endSheet, in: app)
            XCTAssertTrue(sheet.waitForExistence(timeout: AppLaunch.timeout), "\(name): the session's end")
            AppLaunch.element(AccessibilityID.Focus.ratingFace(4), in: app).tap()
            XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet), "\(name): one tap rates it")
            XCTAssertTrue(note.waitForExistence(timeout: AppLaunch.timeout), "\(name): the quick note's mark is back")
            XCTAssertTrue(line.waitForExistence(timeout: AppLaunch.timeout), "\(name): and the line that says what can be touched")
            for identifier in [AccessibilityID.Scene.bottomLinks, AccessibilityID.Scene.chromeLine] {
                XCTAssertTrue(AppLaunch.waitForDisappearance(of: AppLaunch.element(identifier, in: app)), "\(name): the picture alone, no \(identifier)")
            }

            AppLaunch.element(AccessibilityID.Scene.notebookButton, in: app).tap()
            AppLaunch.reveal(AccessibilityID.Notebook.focusTimer, in: app).tap()
            XCTAssertTrue(words.waitForExistence(timeout: AppLaunch.timeout), "\(name): a second session")
            XCTAssertFalse(reminder.exists, "\(name): and does not ask again")
            Self.tapTheRoad(in: app)
            let page = AppLaunch.element(AccessibilityID.Detail.page("slope"), in: app)
            XCTAssertTrue(page.waitForExistence(timeout: AppLaunch.timeout), "\(name): the road opens its page during a session")
            AppLaunch.element(AccessibilityID.Detail.close, in: app).tap()
            XCTAssertTrue(AppLaunch.waitForDisappearance(of: page))
            XCTAssertTrue(words.waitForExistence(timeout: AppLaunch.timeout), "\(name): the session's words behind it")
            app.terminate()
        }
    }

    /// On a walk the foot card asks how the stretch before it felt, with five faces a finger can hit, and the words speak of the walk.
    @MainActor
    func testAWalkOnTheSceneHomeAsksInTheFootCard() {
        continueAfterFailure = false
        let app = Self.launchOnTheSceneHome(screen: "segmentRating")
        let strip = AppLaunch.element(AccessibilityID.Focus.segmentRatingStrip, in: app)
        XCTAssertTrue(strip.waitForExistence(timeout: AppLaunch.timeout), "the question about the stretch before the walk")
        let words = AppLaunch.element(AccessibilityID.Focus.headline, in: app)
        XCTAssertTrue(words.exists, "the walk's words")
        for value in 1...5 {
            let face = AppLaunch.element(AccessibilityID.Focus.ratingFace(value), in: app)
            XCTAssertTrue(face.isHittable, "face \(value)")
            XCTAssertGreaterThanOrEqual(min(face.frame.width, face.frame.height), Self.leastTarget, "face \(value) is as large as a finger")
        }
        let zones: [CGRect] = AppLaunch.figureZones(in: app, "on a walk")
        AppLaunch.expectWords([AccessibilityID.Focus.headline], offTheFigure: zones, "on a walk", in: app)
        // The foot card stands taller on a walk; his feet stay over it.
        let feet: CGFloat = (zones.map(\.maxY).max() ?? .infinity) - AppLaunch.figureClearance
        XCTAssertGreaterThanOrEqual(AppLaunch.element(AccessibilityID.Focus.panel, in: app).frame.minY, feet, "the foot card is under him")
    }

    /// The platform's least target, less half a point for the frames' rounding.
    private static let leastTarget: CGFloat = 43.5

    /// The scene Home on a settled day with DEBUG's marks of its places.
    @MainActor
    private static func launchOnTheSceneHome(screen: String, arguments: [String] = []) -> XCUIApplication {
        var home: LaunchScenario = LaunchScenario(.homeCalibrated, screen: screen).sceneHome()
        home.extraArguments += LaunchScenario.sceneMarksArguments + arguments
        return AppLaunch.launch(home)
    }

    /// Taps the middle of the road's mark beside him: the picture has no element of its own there.
    @MainActor
    private static func tapTheRoad(in app: XCUIApplication) {
        let mark = AppLaunch.element(AccessibilityID.Scene.hill, in: app)
        XCTAssertTrue(mark.waitForExistence(timeout: AppLaunch.timeout), "the road can be touched")
        let place = CGVector(dx: mark.frame.midX, dy: mark.frame.midY)
        app.coordinate(withNormalizedOffset: .zero).withOffset(place).tap()
    }
}
