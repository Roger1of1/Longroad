import XCTest

/// 付费墙与锁定（阶段 6 Task 4；裁定 R-P6-8，指南 3.1.1；Field Notebook D-UI-10 第 11 条、A6）：锁定首页 → 恢复购买 → 锁定卡消失；
/// 锁定时整幅画是一个按钮（「What's included in Longroad」）开付费墙；锁定卡的解锁先开付费墙；试用条款在试用按钮之上。
/// 只按 `AccessibilityID` 定位（第 8 节），双语都能跑。
final class PaywallRestoreTests: XCTestCase {

    /// 试用已结束（`lockedExpired`，恢复购买脚本给一笔已验证的解锁交易）：锁定卡 → Restore purchases → 锁定卡消失、画与设置还在。
    @MainActor
    func testLockedUserRestoresPurchase() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.lockedExpired))
        let overlay = AppLaunch.element(AccessibilityID.Locked.overlay, in: app)
        XCTAssertTrue(overlay.waitForExistence(timeout: AppLaunch.timeout))
        AppLaunch.element(AccessibilityID.Locked.restoreButton, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: overlay), "恢复到解锁后锁定卡应消失")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).exists)
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.settingsButton, in: app).exists)
    }

    /// 锁定时点画（线稿；整幅画是一个按钮「What's included in Longroad」）→ 付费墙（不开会话）。锁定首页没有读数与「Start focus」。
    @MainActor
    func testLockedTapOnSceneOpensPaywall() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.lockedExpired))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Locked.overlay, in: app).waitForExistence(timeout: AppLaunch.timeout))
        // The readouts live under "Notes" since D-UI-14: a locked Home has neither the toggle nor the summary line.
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Scene.notesToggle, in: app).exists, "锁定时没有读数（R-P5-B6）")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Scene.summary, in: app).exists, "锁定时没有读数（R-P5-B6）")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Scene.startFocusButton, in: app).exists, "锁定时没有「Start focus」")
        AppLaunch.element(AccessibilityID.Scene.canvas, in: app).tap()
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Paywall.sheet, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Paywall.restoreButton, in: app).waitForExistence(timeout: AppLaunch.timeout))
    }

    /// 锁定卡的主按钮（试用已结束：「See plans」）先开付费墙（A6，R-P6-8），不直接买。
    @MainActor
    func testLockedUnlockOpensPaywall() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.lockedExpired))
        let primary = AppLaunch.element(AccessibilityID.Locked.primaryButton, in: app)
        XCTAssertTrue(primary.waitForExistence(timeout: AppLaunch.timeout))
        primary.tap()
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Paywall.sheet, in: app).waitForExistence(timeout: AppLaunch.timeout))
    }

    /// 从没买过（`fresh`，经 `-DVScreen paywall` 直达; three tiers, 20 November 2026）：the three plans, yearly selected with its trial;
    /// the selected plan's terms 在试用按钮之上、同屏可见；试用按钮在条款下面的正文里，不在固定底栏（D-UI-10 第 12 条）。引导的试用步由
    /// `OnboardingFlowTests` 核对。
    @MainActor
    func testPaywallShowsTermsAboveTrialButton() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.fresh, screen: "paywall"))
        let trialButton = AppLaunch.element(AccessibilityID.Paywall.trialButton, in: app)
        XCTAssertTrue(trialButton.waitForExistence(timeout: AppLaunch.timeout))
        let terms = AppLaunch.element(AccessibilityID.Paywall.terms, in: app)
        XCTAssertTrue(terms.exists)
        let yearly = AppLaunch.element(AccessibilityID.Paywall.plan("yearly"), in: app)
        XCTAssertTrue(yearly.exists)
        XCTAssertTrue(yearly.isSelected, "the yearly plan is selected by default")
        for plan in ["monthly", "lifetime"] {
            let row = AppLaunch.element(AccessibilityID.Paywall.plan(plan), in: app)
            XCTAssertTrue(row.exists, plan)
            XCTAssertFalse(row.isSelected, plan)
        }
        let screen = app.windows.firstMatch.frame
        XCTAssertGreaterThanOrEqual(terms.frame.minY, screen.minY)
        XCTAssertLessThanOrEqual(yearly.frame.maxY, terms.frame.minY, "the plans above the terms")
        XCTAssertLessThanOrEqual(terms.frame.maxY, trialButton.frame.minY, "条款在试用按钮之上")
        XCTAssertLessThanOrEqual(trialButton.frame.maxY, screen.maxY, "试用按钮与条款同屏可见（不用滚动）")
        XCTAssertTrue(trialButton.isHittable)
        for link in [AccessibilityID.Paywall.restoreButton, AccessibilityID.Paywall.termsLink, AccessibilityID.Paywall.privacyLink] {
            XCTAssertTrue(AppLaunch.element(link, in: app).exists, "\(link) on the paywall (guideline 3.1.2)")
        }
    }

    /// Choosing another plan (`lockedExpired`, the lock card's See plans): no trial (it was used); Monthly and Lifetime select their
    /// rows; Lifetime's purchase button (scripted) closes the sheet and Home unlocks.
    @MainActor
    func testChoosingLifetimeBuysIt() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.lockedExpired))
        let primary = AppLaunch.element(AccessibilityID.Locked.primaryButton, in: app)
        XCTAssertTrue(primary.waitForExistence(timeout: AppLaunch.timeout))
        primary.tap()
        let monthly = AppLaunch.element(AccessibilityID.Paywall.plan("monthly"), in: app)
        XCTAssertTrue(monthly.waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Paywall.trialButton, in: app).exists, "the trial was used: no trial button")
        monthly.tap()
        XCTAssertTrue(monthly.isSelected)
        let lifetime = AppLaunch.element(AccessibilityID.Paywall.plan("lifetime"), in: app)
        lifetime.tap()
        XCTAssertTrue(lifetime.isSelected)
        let buy = AppLaunch.element(AccessibilityID.Paywall.purchaseButton, in: app)
        XCTAssertTrue(buy.waitForExistence(timeout: AppLaunch.timeout))
        buy.tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: AppLaunch.element(AccessibilityID.Paywall.sheet, in: app)), "bought: the sheet closes")
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: AppLaunch.element(AccessibilityID.Locked.overlay, in: app)), "and Home unlocks")
    }

    /// A subscriber in the yearly plan's trial (`subscribedTrial`, Settings): the plan row, Manage subscription, Restore purchases
    /// and See other plans; the paywall from there marks the yearly plan as current and selects another one.
    @MainActor
    func testSubscriberSeesPlanAndOtherPlans() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.subscribedTrial, screen: "settings"))
        let section = AppLaunch.reveal(AccessibilityID.Paywall.purchaseSection, in: app)
        XCTAssertTrue(section.waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Paywall.manageButton, in: app).exists, "Manage subscription for a subscriber")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Paywall.restoreButton, in: app).exists)
        let plans = AppLaunch.element(AccessibilityID.Paywall.plansButton, in: app)
        XCTAssertTrue(plans.exists, "See other plans")
        plans.tap()
        let yearly = AppLaunch.element(AccessibilityID.Paywall.plan("yearly"), in: app)
        XCTAssertTrue(yearly.waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertFalse(yearly.isSelected, "the current plan is not selected")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Paywall.plan("monthly"), in: app).isSelected, "the next plan is")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Paywall.trialButton, in: app).exists, "no second trial")
    }
}

