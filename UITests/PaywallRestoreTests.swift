import XCTest

/// 付费墙与锁定（阶段 6 Task 4；裁定 R-P6-8，指南 3.1.1）：锁定 → 恢复购买 → 叠层消失；锁定时单击场景开付费墙；试用条款在试用按钮之上。
/// 只按 `AccessibilityID` 定位（第 8 节），双语都能跑。
final class PaywallRestoreTests: XCTestCase {

    /// 试用已结束（`lockedExpired`，恢复购买脚本给一笔已验证的解锁交易）：叠层 → Restore Purchases → 叠层消失、场景还在。
    @MainActor
    func testLockedUserRestoresPurchase() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.lockedExpired))
        let overlay = AppLaunch.element(AccessibilityID.Locked.overlay, in: app)
        XCTAssertTrue(overlay.waitForExistence(timeout: AppLaunch.timeout))
        AppLaunch.element(AccessibilityID.Locked.restoreButton, in: app).tap()
        XCTAssertTrue(waitForDisappearance(of: overlay), "恢复到解锁后锁定叠层应消失")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).exists)
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.settingsButton, in: app).exists)
    }

    /// 锁定时单击场景（卡片之外的画面）→ 付费墙（不开会话）。T9 重建场景屏后由收口任务复跑。
    @MainActor
    func testLockedTapOnSceneOpensPaywall() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.lockedExpired))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Locked.overlay, in: app).waitForExistence(timeout: AppLaunch.timeout))
        // 叠层的卡片居中：点画面上部（左上设置按钮之下、卡片之上）。
        AppLaunch.element(AccessibilityID.Scene.canvas, in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Paywall.sheet, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Paywall.restoreButton, in: app).waitForExistence(timeout: AppLaunch.timeout))
    }

    /// 从没试用过（`fresh`）：付费墙上试用条款在试用按钮之上、同屏可见，价格在条款里。T5 之前经 `-DVScreen paywall` 直达付费墙；
    /// 引导的试用步（T5）嵌同一个 `TrialTermsView`，由 T5 的流程测试走到。
    @MainActor
    func testPaywallShowsTermsAboveTrialButton() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.fresh, screen: "paywall"))
        let trialButton = AppLaunch.element(AccessibilityID.Paywall.trialButton, in: app)
        XCTAssertTrue(trialButton.waitForExistence(timeout: AppLaunch.timeout))
        let terms = AppLaunch.element(AccessibilityID.Paywall.terms, in: app)
        XCTAssertTrue(terms.exists)
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Paywall.price, in: app).exists, "条款里有之后的一次性价格")
        let screen = app.windows.firstMatch.frame
        XCTAssertGreaterThanOrEqual(terms.frame.minY, screen.minY)
        XCTAssertLessThanOrEqual(terms.frame.maxY, trialButton.frame.minY, "条款在试用按钮之上")
        XCTAssertLessThanOrEqual(trialButton.frame.maxY, screen.maxY, "试用按钮与条款同屏可见（不用滚动）")
        XCTAssertTrue(trialButton.isHittable)
    }

    /// 元素消失（等到超时为止）。
    @MainActor
    private func waitForDisappearance(of element: XCUIElement) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        return XCTWaiter().wait(for: [gone], timeout: AppLaunch.timeout) == .completed
    }
}
