import XCTest

/// 首启引导的关键流程（阶段 6 Task 5；第 3.2 节、裁定 R-P6-20；附录 C R-P6-34）：新装 → 价值说明（one page）→ 夜间数据（连 WHOOP 的桩，或改用
/// Apple Watch）→ 健康（桩）with 「About you」 on the same page → 通知 Not now → 开始免费试用（脚本购买）→ Get started → 场景、没有锁定叠层。
/// 引导的试用一步里条款在试用按钮之上。只按 `AccessibilityID` 定位（第 8 节），双语都能跑。Pages since 23 October 2026 (Roger: onboarding
/// cut to 5–6 pages): the picture, night data, Apple Health and you, notifications, the trial, the first weeks.
///
/// Field Notebook（D-UI-10 第 17 条）：每一步是一页，主按钮在每页同一个位置的页脚里（Connect WHOOP、Allow access 也是）；试用一页没有页脚，
/// 「Start free trial」与「Not now」在条款下面的正文里（第 12 条）。翻页时离开的那一页不接点击、读屏不读，主按钮的标识不会同时出现两个。
final class OnboardingFlowTests: XCTestCase {

    /// `fresh`：价值说明（一页）→ 填假 Client ID → Connect WHOOP（桩授权即存假令牌）→ Continue → Allow access（桩）→ Continue（健康与档案）
    /// → Not now（通知）→ Start free trial → Get started → 场景画布可见、无锁定叠层。
    @MainActor
    func testFreshInstallReachesSceneWithTrial() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.fresh))
        XCTAssertTrue(step("tour", in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Onboarding.tourExample, in: app).exists, "价值说明有示例场景")
        for row in ["slope", "weather"] {
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Onboarding.tourPage(row), in: app).exists, "价值说明一页有两排：\(row)")
        }
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Onboarding.tourPage("focus"), in: app).exists, "U-10: no focus row in the tour")
        tapPrimary(in: app)

        XCTAssertTrue(step("whoop", in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Onboarding.notNowButton, in: app).exists, "夜间数据一步没有 Not Now（R-P6-34）")
        let clientID = AppLaunch.element(AccessibilityID.Onboarding.credentialClientID, in: app)
        XCTAssertTrue(clientID.waitForExistence(timeout: AppLaunch.timeout))
        clientID.tap()
        clientID.typeText("uitest-client\n")
        AppLaunch.element(AccessibilityID.Onboarding.connectButton, in: app).tap()
        tapPrimary(in: app)

        passHealthAndProfile(in: app)
        finishWithTrial(in: app)
    }

    /// `fresh`、从夜间数据一步开始：Use Apple Watch at night instead → 同一页里的说明 → Continue（写夜间来源）→ 健康与档案 → 通知 → 试用 → 场景。
    @MainActor
    func testAppleWatchPathReachesScene() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.fresh, step: "whoop"))
        XCTAssertTrue(step("whoop", in: app).waitForExistence(timeout: AppLaunch.timeout))
        AppLaunch.element(AccessibilityID.Onboarding.useAppleWatchButton, in: app).tap()
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Onboarding.appleWatchExplainer, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(step("whoop", in: app).exists, "说明在同一步里")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Onboarding.whoopConnect, in: app).exists)
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Onboarding.useWhoopButton, in: app).exists, "可以换回 WHOOP")
        tapPrimary(in: app)

        passHealthAndProfile(in: app)
        finishWithTrial(in: app)
    }

    /// 引导的试用一步（`fresh`、`-DVStep trial`）：the yearly plan's trial terms 在试用按钮之上，the billed price 在条款里，restore, Terms of Use
    /// and Privacy Policy links under the buttons.
    @MainActor
    func testOnboardingTrialTermsAboveTrialButton() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.fresh, step: "trial"))
        XCTAssertTrue(step("trial", in: app).waitForExistence(timeout: AppLaunch.timeout))
        let trialButton = AppLaunch.element(AccessibilityID.Paywall.trialButton, in: app)
        XCTAssertTrue(trialButton.waitForExistence(timeout: AppLaunch.timeout))
        let terms = AppLaunch.element(AccessibilityID.Paywall.terms, in: app)
        XCTAssertTrue(terms.exists)
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Paywall.price, in: app).exists, "the yearly price the trial renews into, in the terms")
        XCTAssertLessThanOrEqual(terms.frame.maxY, trialButton.frame.minY, "条款在试用按钮之上")
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Onboarding.notNowButton, in: app).exists, "试用一步有 Not Now")
        for link in [AccessibilityID.Paywall.restoreButton, AccessibilityID.Paywall.termsLink, AccessibilityID.Paywall.privacyLink] {
            XCTAssertTrue(AppLaunch.element(link, in: app).exists, "\(link) on the trial page (guideline 3.1.2)")
        }
    }

    // MARK: - 共用的几步

    /// 健康与档案（一页：「About you」 is on it; Allow access → Continue）→ 通知（Not now）。
    @MainActor
    private func passHealthAndProfile(in app: XCUIApplication) {
        XCTAssertTrue(step("health", in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertTrue(step("profile", in: app).exists, "「About you」 is a section of the Health page")
        let allow = AppLaunch.element(AccessibilityID.Onboarding.healthAllowButton, in: app)
        XCTAssertTrue(allow.waitForExistence(timeout: AppLaunch.timeout))
        allow.tap()
        tapPrimary(in: app)

        XCTAssertTrue(step("notifications", in: app).waitForExistence(timeout: AppLaunch.timeout))
        AppLaunch.element(AccessibilityID.Onboarding.notNowButton, in: app).tap()
    }

    /// 试用（Start free trial，脚本购买）→ 收尾（Get started）→ 场景画布可见、无锁定叠层、引导屏不在了。
    @MainActor
    private func finishWithTrial(in app: XCUIApplication) {
        XCTAssertTrue(step("trial", in: app).waitForExistence(timeout: AppLaunch.timeout))
        let trialButton = AppLaunch.element(AccessibilityID.Paywall.trialButton, in: app)
        XCTAssertTrue(trialButton.waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertLessThanOrEqual(
            AppLaunch.element(AccessibilityID.Paywall.terms, in: app).frame.maxY, trialButton.frame.minY, "条款在试用按钮之上"
        )
        trialButton.tap()

        XCTAssertTrue(step("finale", in: app).waitForExistence(timeout: AppLaunch.timeout))
        tapPrimary(in: app)

        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).waitForExistence(timeout: AppLaunch.timeout))
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Locked.overlay, in: app).exists, "开始试用之后没有锁定叠层")
        XCTAssertFalse(AppLaunch.element(AccessibilityID.Onboarding.screen, in: app).exists)
    }

    /// 页脚的主按钮（等它出现、可点再点：连上 WHOOP、请求过健康之后才出现；翻页的动画走完之前不点；`AppLaunch.tapOnboardingPrimary`）。
    @MainActor
    private func tapPrimary(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        AppLaunch.tapOnboardingPrimary(in: app, file: file, line: line)
    }

    /// 引导某一步的容器（`OnboardingStep` 的 rawValue）。
    /// The header's back key (8 November 2026, UI review U8: no test pressed it): from Apple Health back to night data, then to
    /// the picture, the first page, which has none.
    @MainActor
    func testBackReturnsToThePreviousPage() {
        continueAfterFailure = false
        let app = AppLaunch.launch(LaunchScenario(.fresh, step: "health"))
        XCTAssertTrue(step("health", in: app).waitForExistence(timeout: AppLaunch.timeout))
        let back = AppLaunch.element(AccessibilityID.Onboarding.backButton, in: app)
        back.tap()
        XCTAssertTrue(step("whoop", in: app).waitForExistence(timeout: AppLaunch.timeout), "back from Apple Health is night data")
        back.tap()
        XCTAssertTrue(step("tour", in: app).waitForExistence(timeout: AppLaunch.timeout), "and then the picture")
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: back), "the first page has no back key")
    }

    @MainActor
    private func step(_ rawValue: String, in app: XCUIApplication) -> XCUIElement {
        AppLaunch.onboardingStep(rawValue, in: app)
    }

    // MARK: - U-10 and the first day (UI plan lane 3)

    /// The tour's picture page is one screen (U-10): both rows and Continue are on it without scrolling, on this simulator and in
    /// the smallest phone's layout (375 x 667, `-DVLayoutWidth 375x667`); the focus row is gone.
    @MainActor
    func testTourFitsOneScreen() {
        var small: LaunchScenario = LaunchScenario(.fresh, step: "tour")
        small.extraArguments += LaunchScenario.smallestPhoneLayout
        for (name, scenario) in [("standard", LaunchScenario(.fresh, step: "tour")), ("375x667", small)] {
            let app = AppLaunch.launch(scenario)
            XCTAssertTrue(step("tour", in: app).waitForExistence(timeout: AppLaunch.timeout), "\(name): the tour")
            let primary = AppLaunch.element(AccessibilityID.Onboarding.primaryButton, in: app)
            XCTAssertTrue(primary.waitForExistence(timeout: AppLaunch.timeout) && primary.isHittable, "\(name): Continue")
            let example = AppLaunch.element(AccessibilityID.Onboarding.tourExample, in: app)
            XCTAssertTrue(example.exists && example.isHittable, "\(name): the example picture is on screen")
            for row in ["slope", "weather"] {
                let cells = AppLaunch.element(AccessibilityID.Onboarding.tourPage(row), in: app)
                XCTAssertTrue(cells.exists, "\(name): the \(row) row")
                XCTAssertTrue(cells.frame.maxY <= primary.frame.minY, "\(name): the \(row) row ends above Continue, unscrolled (\(cells.frame))")
            }
            XCTAssertFalse(AppLaunch.element(AccessibilityID.Onboarding.tourPage("focus"), in: app).exists, "\(name): no focus row")
            app.terminate()
        }
    }

    /// The last page follows the first day's outlook (`-DVFirstPicture`, DEBUG): today's page without a history, checking, the
    /// history read today (reading and read), and a history without last night; Get started is there in every form.
    @MainActor
    func testFinaleFollowsTheFirstPicture() {
        let cases: [(canned: String, form: String)] = [
            ("none", "noHistory"), ("checking", "checking"), ("reading", "today"), ("done", "today"), ("own", "today"),
            ("stale", "tomorrow"), ("incomplete", "incomplete"),
        ]
        for one in cases {
            var scenario: LaunchScenario = LaunchScenario(.fresh, step: "finale")
            scenario.extraArguments += ["-DVFirstPicture", one.canned]
            let app = AppLaunch.launch(scenario)
            XCTAssertTrue(step("finale", in: app).waitForExistence(timeout: AppLaunch.timeout), "\(one.canned): the last page")
            let form = AppLaunch.element(AccessibilityID.Onboarding.finaleForm(one.form), in: app)
            XCTAssertTrue(form.waitForExistence(timeout: AppLaunch.timeout), "\(one.canned): the \(one.form) form")
            XCTAssertTrue(AppLaunch.element(AccessibilityID.Onboarding.primaryButton, in: app).exists, "\(one.canned): Get started")
            app.terminate()
        }
    }

}
