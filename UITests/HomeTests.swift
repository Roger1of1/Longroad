import XCTest

/// Field Notebook 的首页（计划第 5 节第 2 步；D-UI-8、D-UI-10 第 3 条）：四条读数点开同一个详情弹层、关闭键收起；身体年龄每次进入首页
/// 默认遮住，「Tap to show」原地显出、详情页「Hide on Home again」再遮上。数据由 DEBUG 的样例来源答（`homeCalibrated`，D-UI-10 第 22 条）。
/// 只按 `AccessibilityID` 定位（第 8 节），双语都能跑。
final class HomeTests: XCTestCase {

    /// 四条读数各点开一次：弹层 `detail.sheet`、那一页 `detail.<条目>`，关闭键 `detail.close` 收起。
    @MainActor
    func testEntriesOpenTheirDetailPage() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeCalibrated))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.bodyAgeReveal, in: app).waitForExistence(timeout: AppLaunch.timeout), "读数读到了")
        for entry in ["slope", "weather", "bodyAge", "road"] {
            let row = AppLaunch.reveal(AccessibilityID.Scene.entry(entry), in: app)
            XCTAssertTrue(row.exists && row.isHittable, "首页有这一条：\(entry)")
            Self.tapUpperHalf(of: row)
            let sheet = AppLaunch.element(AccessibilityID.Detail.sheet, in: app)
            XCTAssertTrue(sheet.waitForExistence(timeout: AppLaunch.timeout), "点开详情：\(entry)")
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.page(entry), in: app).waitForExistence(timeout: AppLaunch.timeout))
            AppLaunch.element(AccessibilityID.Detail.close, in: app).tap()
            XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet), "关闭键收起：\(entry)")
        }
    }

    /// 身体年龄默认遮住：「Tap to show」原地显出（不开弹层）；详情页「Hide on Home again」再遮上，回到首页又是「Tap to show」。
    @MainActor
    func testBodyAgeIsVeiledUntilShown() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeCalibrated))
        // 读数读到之前身体年龄是「还没有」（没有遮罩）：先等遮罩出现，再滑到能点。
        XCTAssertTrue(
            AppLaunch.element(AccessibilityID.Scene.bodyAgeReveal, in: app).waitForExistence(timeout: AppLaunch.timeout), "每次进入首页默认遮住"
        )
        let reveal = AppLaunch.reveal(AccessibilityID.Scene.bodyAgeReveal, in: app)
        reveal.tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: reveal), "原地显出")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Detail.sheet, in: app).exists, "显出不开弹层")

        Self.tapUpperHalf(of: AppLaunch.reveal(AccessibilityID.Scene.entry("bodyAge"), in: app))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.page("bodyAge"), in: app).waitForExistence(timeout: AppLaunch.timeout))
        let hide = AppLaunch.reveal(AccessibilityID.Detail.bodyAgeHide, in: app)
        XCTAssertTrue(hide.exists && hide.isHittable, "显出时详情页有「Hide on Home again」")
        hide.tap()
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.bodyAgeShow, in: app).waitForExistence(timeout: AppLaunch.timeout), "再遮上：详情页换成「Show」")
        let sheet = AppLaunch.element(AccessibilityID.Detail.sheet, in: app)
        AppLaunch.element(AccessibilityID.Detail.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet))
        XCTAssertTrue(AppLaunch.reveal(AccessibilityID.Scene.bodyAgeReveal, in: app).exists, "回到首页又是遮着的")
    }

    /// 点条目的上半（标签与那一句）：遮着的身体年龄那一条，量值行里叠着单独可点的「Tap to show」，点正中可能点到它。
    @MainActor
    private static func tapUpperHalf(of row: XCUIElement) {
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)).tap()
    }
}
