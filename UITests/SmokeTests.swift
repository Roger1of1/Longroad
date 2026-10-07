import XCTest

/// 工装冒烟（阶段 6 Task 3）：三种启动场景各落到该落的那一屏。只认屏级标识符（裁定 R-P6-32）：引导屏、场景画布、锁定叠层——
/// 车道重建这些屏时保留它们；各屏自己的元素由车道的 UI 测试核对。
final class SmokeTests: XCTestCase {

    /// 新装：引导的第一步是价值说明（Task 5 起；收口时从「只认引导屏」收紧到认这一步）。
    @MainActor
    func testFreshLaunchShowsTour() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.fresh))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Onboarding.screen, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Onboarding.step("tour"), in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).exists)
    }

    /// 已解锁：场景屏，没有锁定叠层。
    @MainActor
    func testUnlockedLaunchShowsScene() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.unlocked))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.settingsButton, in: app).exists)
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Locked.overlay, in: app).exists)
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Onboarding.screen, in: app).exists)
    }

    /// 试用已结束：锁定叠层（此时是 Task 1 的桩，只认标识符）。
    @MainActor
    func testLockedLaunchShowsLockedOverlay() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.lockedExpired))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Locked.overlay, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.settingsButton, in: app).exists, "锁定时设置照常可达（R-P6-9）")
    }
}
