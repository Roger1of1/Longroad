import XCTest

/// 工装冒烟（阶段 6 Task 3）：各启动场景落到该落的那一屏。只认屏级标识符（裁定 R-P6-32）：引导屏、首页的画、锁定卡；
/// 各屏自己的元素由各自的 UI 测试核对。
final class SmokeTests: XCTestCase {

    /// 新装：引导的第一步是价值说明。
    @MainActor
    func testFreshLaunchShowsTour() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.fresh))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Onboarding.screen, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Onboarding.step("tour"), in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).exists)
    }

    /// 已解锁：首页，没有锁定卡。
    @MainActor
    func testUnlockedLaunchShowsScene() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.unlocked))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.settingsButton, in: app).exists)
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Locked.overlay, in: app).exists)
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Onboarding.screen, in: app).exists)
    }

    /// Field Notebook 的首页场景（D-UI-10 第 22 条）：装上 DEBUG 样例来源后照常落到首页，已解锁、没有锁定卡与引导。
    /// 样例在组合根建好时就组装（`UITestReadouts.make`），哪一个场景的样例组装出错，这里在首页出现之前就失败。
    @MainActor
    func testHomeScenariosLaunchScene() {
        continueAfterFailure = false
        let scenarios: [LaunchScenario.Scenario] = [
            .homeCalibrated, .homeBodyAgeCalibrating, .homeFirstRun, .homeAppleWatchOnly, .homeSteepRain, .homeLongValues, .homeOldTimer,
            .homeGoDownhill,
        ]
        for scenario in scenarios {
            let app = AppLaunch.launch(LaunchScenario(scenario))
            let canvas = AppLaunch.element(AccessibilityID.Scene.canvas, in: app)
            XCTAssertTrue(canvas.waitForExistence(timeout: AppLaunch.timeout), scenario.rawValue)
            XCTAssertFalse(AppLaunch.element(AccessibilityID.Locked.overlay, in: app).exists, scenario.rawValue)
            XCTAssertFalse(AppLaunch.element(AccessibilityID.Onboarding.screen, in: app).exists, scenario.rawValue)
            app.terminate()
        }
    }

    /// In the yearly plan's free trial (`subscribedTrial`, three tiers, 20 November 2026): Home is not locked.
    @MainActor
    func testSubscribedTrialIsNotLocked() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.subscribedTrial))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Locked.overlay, in: app).exists, "a subscriber in the trial is admitted")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Onboarding.screen, in: app).exists)
    }

    /// 试用已结束：锁定首页（线稿 + 锁定卡），设置按钮照常可达（R-P6-9）。
    @MainActor
    func testLockedLaunchShowsLockedOverlay() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.lockedExpired))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Locked.overlay, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.settingsButton, in: app).exists, "锁定时设置照常可达（R-P6-9）")
    }
}
