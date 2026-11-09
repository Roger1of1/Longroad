import XCTest

/// 「我的感觉」的关键流程（2026-10-08）：场景屏底部入口 → 弹层；没选感觉记不了，选第四档 → 记下 → 弹层收起；再打开有「今天」那一行
///（记下的读得回来）；身体不适从今天起标 → 出现「好些了」→ 点了回到「从今天起」。只按 `AccessibilityID` 定位，双语都能跑。
final class CheckInTests: XCTestCase {

    @MainActor
    func testRecordFeelThenMarkUnwellAndBetter() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.unlockedWithHistory))
        defer { app.terminate() }
        let link = AppLaunch.element(AccessibilityID.Scene.checkInLink, in: app)
        XCTAssertTrue(link.waitForExistence(timeout: AppLaunch.timeout), "场景屏底部有「我的感觉」")
        link.tap()

        let sheet = AppLaunch.element(AccessibilityID.CheckIn.sheet, in: app)
        XCTAssertTrue(sheet.waitForExistence(timeout: AppLaunch.timeout), "弹层打开")
        let save = AppLaunch.element(AccessibilityID.CheckIn.save, in: app)
        XCTAssertTrue(save.waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertFalse(save.isEnabled, "没选感觉：记不了")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.CheckIn.latest, in: app).exists, "今天还没记过")

        AppLaunch.element(AccessibilityID.CheckIn.feel + ".4", in: app).tap()
        XCTAssertTrue(wait(for: save, enabled: true), "选了感觉：能记")
        // The optional energy box too (8 November 2026, UI review U8: no test ticked one).
        let energy = AppLaunch.reveal(AccessibilityID.CheckIn.energy + ".3", in: app)
        XCTAssertTrue(energy.exists && energy.isHittable, "the energy boxes are on the sheet")
        energy.tap()
        XCTAssertTrue(wait(for: AppLaunch.reveal(AccessibilityID.CheckIn.save, in: app), enabled: true), "energy is optional: still recordable")
        save.tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet), "记下即收起")

        link.tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: AppLaunch.timeout), "再打开")
        XCTAssertTrue(
            AppLaunch.element(AccessibilityID.CheckIn.latest, in: app).waitForExistence(timeout: AppLaunch.timeout),
            "刚记的那条读得回来（今天的那一行）"
        )

        let begin = AppLaunch.reveal(AccessibilityID.CheckIn.unwellBegin, in: app)
        XCTAssertTrue(begin.exists && begin.isHittable, "没有进行中的身体不适：有「从今天起」")
        begin.tap()
        let better = AppLaunch.element(AccessibilityID.CheckIn.unwellBetter, in: app)
        XCTAssertTrue(better.waitForExistence(timeout: AppLaunch.timeout), "标上之后：有「好些了」")
        XCTAssertTrue(AppLaunch.reveal(AccessibilityID.CheckIn.unwellRemove, in: app).exists, "标错了可以删")
        XCTAssertTrue(wait(for: better, enabled: true), "标签改完不等引擎续跑：按钮马上可点")
        better.tap()
        XCTAssertTrue(
            AppLaunch.element(AccessibilityID.CheckIn.unwellBegin, in: app).waitForExistence(timeout: AppLaunch.timeout),
            "好些了：那一段结束，回到「从今天起」"
        )
        XCTAssertFalse(better.exists)
    }

    /// 元素变成可点 / 不可点（等到超时为止）。
    @MainActor
    private func wait(for element: XCUIElement, enabled: Bool) -> Bool {
        let state = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == %@", NSNumber(value: enabled)), object: element)
        return XCTWaiter().wait(for: [state], timeout: AppLaunch.timeout) == .completed
    }
}
