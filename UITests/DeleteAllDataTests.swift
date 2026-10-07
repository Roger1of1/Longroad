import XCTest

/// 数据与删除（阶段 6 Task 8；裁定 R-P5-B11、R-P6-9）：删除全部数据 → 同一进程回到引导；锁定时数据页照常可达、删除可用。
/// 只按 `AccessibilityID` 定位（第 8 节），双语都能跑。
///
/// 隔离（裁定 R-P6-17、R-P6-30）：UI 测试组合（`AppEnvironment.uiTest`）的库在 `temporaryDirectory/uitest-<UUID>/`、App Group 那一份
/// defaults 与墓碑是这次运行独有的易失域、凭据在内存、系统清理是空操作——这里点「全部删除」只删这些，碰不到 App Group 真数据与真钥匙串。
final class DeleteAllDataTests: XCTestCase {

    /// 表单的行是懒加载的，屏外的行还不在无障碍树里：最多往上滑这么多次去找。
    private static let maxSwipes = 6

    /// 已解锁（`unlocked`）：设置 → Data → Delete All Data → 先取消（什么也不删，还在数据页）→ 再来一次并确认 → 回到引导（同一进程，
    /// 根路由按 `onboardingCompleted`）。引导的第一步（Task 5 起是价值说明）由 T5 自己的测试认；这里认引导屏本身（裁定 R-P6-32）。
    @MainActor
    func testDeleteAllReturnsToOnboarding() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.unlocked))
        let settingsButton = AppLaunch.element(AccessibilityID.Scene.settingsButton, in: app)
        XCTAssertTrue(settingsButton.waitForExistence(timeout: AppLaunch.timeout))
        settingsButton.tap()
        openDataPage(in: app)

        // 先取消：确认页收起，还在数据页，场景屏没换成引导。
        reveal(AccessibilityID.Settings.deleteAllButton, in: app).tap()
        let cancel = AppLaunch.element(AccessibilityID.Settings.deleteAllCancel, in: app)
        XCTAssertTrue(cancel.waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Settings.deleteAllConfirm, in: app).exists)
        cancel.tap()
        XCTAssertTrue(waitForDisappearance(of: cancel), "取消之后确认页收起")
        XCTAssertTrue(reveal(AccessibilityID.Settings.deleteAllButton, in: app).exists, "取消之后还在数据页")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Onboarding.screen, in: app).exists, "取消什么也不删")

        // 再来一次并确认。
        reveal(AccessibilityID.Settings.deleteAllButton, in: app).tap()
        let confirm = AppLaunch.element(AccessibilityID.Settings.deleteAllConfirm, in: app)
        XCTAssertTrue(confirm.waitForExistence(timeout: AppLaunch.timeout))
        confirm.tap()
        // 删除先等在飞的流水线交还（上限 `AppCoreConstants.Pipeline.handoverTimeout`，桩数据下通常立即交还），多给一倍的时间。
        XCTAssertTrue(
            AppLaunch.element(AccessibilityID.Onboarding.screen, in: app).waitForExistence(timeout: AppLaunch.timeout * 2),
            "删完回到引导"
        )
        XCTAssertTrue(waitForDisappearance(of: AppLaunch.element(AccessibilityID.Scene.canvas, in: app)), "场景屏换成了引导")
        XCTAssertTrue(waitForDisappearance(of: AppLaunch.element(AccessibilityID.Settings.screen, in: app)), "设置随场景屏一起收起")
    }

    /// 试用已结束（`lockedExpired`）：锁定叠层的 Settings → Data → 导出、导入、journal、运行报告、删除都在且可用；运行报告先预览全文；
    /// 删除只开确认页（取消，什么也不删）。
    @MainActor
    func testLockedUserCanReachDataRights() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.lockedExpired))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Locked.overlay, in: app).waitForExistence(timeout: AppLaunch.timeout))
        AppLaunch.element(AccessibilityID.Locked.settingsButton, in: app).tap()
        openDataPage(in: app)

        for identifier in [
            AccessibilityID.Settings.exportButton, AccessibilityID.Settings.importBackupButton,
            AccessibilityID.Settings.importJournalButton, AccessibilityID.Settings.diagnosticsButton,
            AccessibilityID.Settings.deleteAllButton,
        ] {
            let button = reveal(identifier, in: app)
            XCTAssertTrue(button.exists, "\(identifier) 锁定时可见（R-P6-9）")
            XCTAssertTrue(button.isEnabled, "\(identifier) 锁定时可用（R-P6-9）")
        }

        // 运行报告：点按才生成，先给全文预览，关掉即丢弃。
        reveal(AccessibilityID.Settings.diagnosticsButton, in: app).tap()
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Settings.diagnosticsPreview, in: app).waitForExistence(timeout: AppLaunch.timeout))
        let close = AppLaunch.element(AccessibilityID.Settings.diagnosticsClose, in: app)
        close.tap()
        XCTAssertTrue(waitForDisappearance(of: close))

        // 删除：只开确认页；取消之后什么也没删（还在数据页，锁定叠层还在后面）。
        reveal(AccessibilityID.Settings.deleteAllButton, in: app).tap()
        let cancel = AppLaunch.element(AccessibilityID.Settings.deleteAllCancel, in: app)
        XCTAssertTrue(cancel.waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Settings.deleteAllConfirm, in: app).isEnabled)
        cancel.tap()
        XCTAssertTrue(waitForDisappearance(of: cancel))
        XCTAssertTrue(reveal(AccessibilityID.Settings.deleteAllButton, in: app).exists)
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Onboarding.screen, in: app).exists)
    }

    // MARK: - 私有

    /// 设置根 → Data。
    @MainActor
    private func openDataPage(in app: XCUIApplication) {
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Settings.screen, in: app).waitForExistence(timeout: AppLaunch.timeout))
        let dataLink = reveal(AccessibilityID.Settings.dataPage, in: app)
        XCTAssertTrue(dataLink.exists, "设置根有 Data 入口")
        dataLink.tap()
        XCTAssertTrue(
            AppLaunch.element(AccessibilityID.Settings.exportButton, in: app).waitForExistence(timeout: AppLaunch.timeout),
            "进了数据页"
        )
    }

    /// 往上滑到元素出现且可点为止（最多 `maxSwipes` 次）。
    @MainActor
    @discardableResult
    private func reveal(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        let element = AppLaunch.element(identifier, in: app)
        var swipes = 0
        while !(element.exists && element.isHittable), swipes < Self.maxSwipes {
            app.swipeUp()
            swipes += 1
        }
        return element
    }

    /// 元素消失（等到超时为止）。
    @MainActor
    private func waitForDisappearance(of element: XCUIElement) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        return XCTWaiter().wait(for: [gone], timeout: AppLaunch.timeout) == .completed
    }
}
