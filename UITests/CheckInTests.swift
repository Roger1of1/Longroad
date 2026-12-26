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

    /// The scene Home's quick note (D-UI-30, 26 December 2026): one touch on a face keeps it and closes the slip, which is as high as what is
    /// written on it and leaves the person in sight. Opened again it rings that face; another touch is another note. "Not feeling well today"
    /// sets the mark and takes it back, and keeps the slip open.
    @MainActor
    func testTheQuickNoteIsOneTouch() {
        continueAfterFailure = false
        var home: LaunchScenario = LaunchScenario(.homeCalibrated).sceneHome()
        home.extraArguments += LaunchScenario.sceneMarksArguments
        let app = AppLaunch.launch(home)
        let mark = AppLaunch.element(AccessibilityID.Scene.checkInLink, in: app)
        XCTAssertTrue(mark.waitForExistence(timeout: AppLaunch.timeout), "the quick note's mark")
        mark.tap()
        let note = AppLaunch.element(AccessibilityID.CheckIn.quickNote, in: app)
        XCTAssertTrue(note.waitForExistence(timeout: AppLaunch.timeout), "the slip")
        let good = AppLaunch.element(AccessibilityID.CheckIn.feel + ".4", in: app)
        XCTAssertTrue(good.waitForExistence(timeout: AppLaunch.timeout) && good.isHittable, "its faces")
        AppLaunch.settle()
        let head: CGRect = AppLaunch.element(AccessibilityID.Scene.figureReach(0), in: app).frame
        XCTAssertLessThan(head.maxY, note.frame.minY, "his head at \(head) over the slip at \(note.frame)")
        for identifier in [AccessibilityID.CheckIn.save, AccessibilityID.CheckIn.energy + ".3"] {
            XCTAssertFalse(AppLaunch.element(identifier, in: app).exists, "no \(identifier) on it")
        }
        XCTAssertFalse(good.isSelected, "nothing was said today")
        good.tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: note), "one touch keeps it and closes the slip")

        mark.tap()
        XCTAssertTrue(note.waitForExistence(timeout: AppLaunch.timeout), "opened again")
        let isRinged = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == true"), object: good)
        XCTAssertEqual(XCTWaiter().wait(for: [isRinged], timeout: AppLaunch.timeout), .completed, "the face of before is ringed")
        AppLaunch.element(AccessibilityID.CheckIn.unwellBegin, in: app).tap()
        let better = AppLaunch.element(AccessibilityID.CheckIn.unwellBetter, in: app)
        XCTAssertTrue(better.waitForExistence(timeout: AppLaunch.timeout), "not feeling well today")
        AppLaunch.settle()
        XCTAssertTrue(AppLaunch.element(AccessibilityID.CheckIn.unwellRemove, in: app).isHittable, "with the way to take it back, in sight")
        XCTAssertTrue(wait(for: better, enabled: true))
        better.tap()
        XCTAssertTrue(AppLaunch.element(AccessibilityID.CheckIn.unwellBegin, in: app).waitForExistence(timeout: AppLaunch.timeout), "feeling better")
        AppLaunch.element(AccessibilityID.CheckIn.feel + ".2", in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: note), "another note")
    }

    /// The Energy page on a morning whose night has not come in (D-UI-28, 25 December 2026) has nothing to go by but the person's own answer:
    /// "How do you feel?" stands on it and opens the same sheet over the page. A page with a forecast asks for nothing.
    @MainActor
    func testTheEnergyPageAsksWhenItHasNothingToGoBy() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.homeAppleWatchOnly, screen: "detailWeather"))
        let page = AppLaunch.element(AccessibilityID.Detail.page("weather"), in: app)
        XCTAssertTrue(page.waitForExistence(timeout: AppLaunch.timeout), "the Energy page")
        let ask = AppLaunch.reveal(AccessibilityID.Detail.checkIn, in: app)
        XCTAssertTrue(ask.exists && ask.isHittable, "the button on the page")
        ask.tap()
        let sheet = AppLaunch.element(AccessibilityID.CheckIn.sheet, in: app)
        XCTAssertTrue(sheet.waitForExistence(timeout: AppLaunch.timeout), "the check-in over the page")
        AppLaunch.element(AccessibilityID.CheckIn.feel + ".4", in: app).tap()
        XCTAssertTrue(wait(for: AppLaunch.reveal(AccessibilityID.CheckIn.save, in: app), enabled: true), "it takes an answer")
        AppLaunch.element(AccessibilityID.CheckIn.save, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet), "kept, and closed")
        XCTAssertTrue(page.exists, "the page again")
        app.terminate()

        let known = AppLaunch.launch(LaunchScenario(.homeCalibrated, screen: "detailWeather"))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Detail.advice, in: known).waitForExistence(timeout: AppLaunch.timeout), "what to do")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Detail.checkIn, in: known).exists, "nothing to ask where there is a forecast")
    }

    /// 元素变成可点 / 不可点（等到超时为止）。
    @MainActor
    private func wait(for element: XCUIElement, enabled: Bool) -> Bool {
        let state = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == %@", NSNumber(value: enabled)), object: element)
        return XCTWaiter().wait(for: [state], timeout: AppLaunch.timeout) == .completed
    }
}
