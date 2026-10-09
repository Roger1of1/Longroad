import XCTest

/// 专注的关键流程（阶段 6 Task 10，第 8 节）：已解锁（`unlocked`）时单击场景 → 1.5 秒取消窗之后真开始读书、会话面板出现 → End →
/// 结束弹层（成本句 + 五个自评小人）→ 点第四个小人 → 弹层收起、会话面板不在。只按 `AccessibilityID` 定位（第 8 节），双语都能跑。
final class FocusSessionTests: XCTestCase {

    @MainActor
    func testTapSceneStartsReadingThenEndAndRate() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.unlocked))
        let canvas = AppLaunch.element(AccessibilityID.Scene.canvas, in: app)
        XCTAssertTrue(canvas.waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Focus.panel, in: app).exists, "还没开始：没有会话面板")

        // 单击画面上部（左上设置按钮之下、小人与底部入口之外）= 开始读书；双击窗过了才认单击，再等 1.5 秒取消窗。
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        let panel = AppLaunch.element(AccessibilityID.Focus.panel, in: app)
        XCTAssertTrue(panel.waitForExistence(timeout: AppLaunch.timeout), "单击场景后开始读书，会话面板出现")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Focus.segmentRatingStrip, in: app).exists, "读段里没有分段自评条")

        let end = AppLaunch.element(AccessibilityID.Focus.endButton, in: app)
        XCTAssertTrue(end.waitForExistence(timeout: AppLaunch.timeout))
        end.tap()

        let sheet = AppLaunch.element(AccessibilityID.Focus.endSheet, in: app)
        XCTAssertTrue(sheet.waitForExistence(timeout: AppLaunch.timeout), "结束弹层（成本句 + 自评）")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Focus.skipButton, in: app).exists, "自评开着（缺省）：有 Skip，没有 OK")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Focus.okButton, in: app).exists)

        let fourth = AppLaunch.element(AccessibilityID.Focus.ratingFace(4), in: app)
        XCTAssertTrue(fourth.waitForExistence(timeout: AppLaunch.timeout))
        fourth.tap()
        XCTAssertTrue(waitForDisappearance(of: sheet), "点一个小人即收起")
        XCTAssertFalse(panel.exists, "会话已结束：会话面板不在")
    }

    /// 元素消失（等到超时为止）。
    @MainActor
    private func waitForDisappearance(of element: XCUIElement) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        return XCTWaiter().wait(for: [gone], timeout: AppLaunch.timeout) == .completed
    }
}
