import XCTest

/// 专注的关键流程（阶段 6 Task 10，第 8 节；Field Notebook A1、例外 E1）：已解锁（`unlocked`）时首页页脚的「Start focus」→ 按下即开始
///（没有 1.5 秒的取消窗，D-UI-10 第 2 条；桩里识别不是运动，开的是读书）、会话条目出现、同一颗按钮原地变「End focus」→ 结束弹层
///（事实行 + 五个自评小人；no cost sentence since 28 November 2026, L14）→ 点第四个小人 → 弹层收起、会话条目不在、按钮变回「Start focus」。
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
        XCTAssertTrue(sheet.waitForExistence(timeout: AppLaunch.timeout), "结束弹层（事实 + 自评）")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Focus.skipButton, in: app).exists, "自评开着（缺省）：有 Skip，没有 OK")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Focus.okButton, in: app).exists)

        let fourth = AppLaunch.element(AccessibilityID.Focus.ratingFace(4), in: app)
        XCTAssertTrue(fourth.waitForExistence(timeout: AppLaunch.timeout))
        fourth.tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet), "点一个小人即收起")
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

}
