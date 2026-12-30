import CoreGraphics
import Foundation
import UIKit
import XCTest

/// 无障碍审计（阶段 6 Task 13）：每个屏一条，`performAccessibilityAudit` 两遍——英文一遍（Dynamic Type 之外的全部类型），双倍长度伪语言
///（`-NSDoubleLocalizedStrings YES`）只查文字截断一遍（「伪语言下任何按钮不许截断」）。每条问题记一条失败、写出元素。
/// An issue the audit names no element for is not exempt (contrast aside, below): its failure line points at the accessibility
/// tree attached for that pass (`attachAccessibilityTree`). When the "Text clipped" check fires for our fonts and layouts is probed
/// separately, on a DEBUG lab screen (`AuditLabTests`). A pass with "Text clipped" findings also photographs its screen at the
/// largest standard and the largest accessibility text size (`attachLargeTextShots`), since the check steps the text size and its
/// default-size evidence shows nothing cut.
///
/// 不算问题的只有下面几类，都是量不准或不归我们排版的（Mac 第三到九轮的审计结果逐条核过）：
/// - **对比度**：占位美术（场景画布 `Scene.canvas`、引导示例场景 `Onboarding.tourExample`，同一个渲染器）；没有元素的（指不到是谁，
///   改不了）；不可用（灰掉）的控件——WCAG 1.4.3 对不可用的界面组件不作要求，系统按惯例把它画淡（「我的感觉」没选感觉时的「记下」，2026-10-08）；
///   审计量不准的——文字元素（staticText）报对比度不够、但元素截图里字芯与底色的实测对比 ≥ 4.5:1 的（锁定卡片：第七到九轮每改一处
///   就换一个元素报，第九轮黑字白底实测 21:1 照报），以及伸进屏幕底部 `bottomUnmeasurable` 的元素、不论类型（iOS 26 滚动边缘的渐隐与
///   Home 指示条一带，审计量不准；原先整条豁免，Field Notebook 把首页、引导各页与删除确认的动作都放进了这一条里的不透明页脚，
///   像素量得准，改成复核）。这两类按实测像素复核：≥ 4.5:1 留一条附件说明实测值，不算失败；真不够的照样失败、失败行带实测值。
///   Compact buttons get the same pixel re-check as text elements (Mac close-out of 22 October 2026: "Restore purchases" on the
///   paywall and "Disconnect WHOOP…" on the WHOOP page failed although their element screenshots show pen blue on paper): a link
///   or secondary button is text in one ink on paper and a primary button a solid fill with paper-coloured text, so the darkest
///   against the lightest pixel is still text against background. Row buttons (a ruled row with an action, a readout entry, a
///   tick-box row: 80 % of the window's width or more) keep the audit's verdict: they hold an ink title, icons and rules beside
///   secondary text and stamps, so their darkest pixel would hide a faint secondary piece. The re-check answers the audit's
///   measurement, not the colours: every text and button-text colour is a token whose contrast `NotebookColorTests` checks in
///   all four appearances. Elements are measured where the audit saw them; an element reaching into the bottom strip is
///   measured last, after it is scrolled up out of the strip (`ScrollIntoView`), so the pixels measured are its own and not
///   those of the opaque footer covering it (Mac close-out of 23 October 2026: a "—" under Home's "Start focus" measured
///   2.2:1, the button's fill). This is no exemption: an element that does not move is measured where it is, an element not
///   on screen when its turn comes keeps the audit's finding, and a real shortfall still fails.
/// - **Dynamic Type**：整项不跑。它对系统默认字体样式有已知误报（导航栏按钮、列表段头、`LabeledContent` 都报「部分不支持」）；
///   我们自己的写法由源码守门（`DynamicTypeSourceGuardTests`：不写死字号、不缩字、不封顶，例外带理由），样子由截图巡览的 AX5（30 November 2026 以前叫 AX3）与
///   实机第 46 项（AX5 全程）核对。
/// - **文字截断**：UIKit 画的系统字（导航栏标题、菜单式选择器的值——详细说明里写着 `UILabel`），按系统设计截断，全文由读屏与
///   大字查看器给出。中号高度的结束弹层不查这一项、改在整页上查（`testSessionEnd` / `testSessionEndMedium`）。
///   The quick note likewise (`testQuickNote`): it is as high as its words.
/// 其余问题一律修。
final class AccessibilityAuditTests: XCTestCase {

    @MainActor
    func testOnboarding() throws {
        try audit(LaunchScenario(.fresh, screen: "onboarding", step: "tour"), anchor: AccessibilityID.Onboarding.step("tour"))
    }

    /// 引导的几页（Field Notebook，D-UI-10 第 17 条）：夜间数据（新装：开发者凭据的字段、页脚的「Connect WHOOP」与长链接）、
    /// 「About you」（档案事实与地区一行）、试用（四行条款与正文里的按钮）、收尾（路的时间线、铅笔旁注、免责的页边注）。
    @MainActor
    func testOnboardingNightData() throws {
        try audit(LaunchScenario(.fresh, screen: "onboarding", step: "whoop"), anchor: AccessibilityID.Onboarding.step("whoop"))
    }

    @MainActor
    func testOnboardingProfile() throws {
        try audit(LaunchScenario(.fresh, screen: "onboarding", step: "profile"), anchor: AccessibilityID.Onboarding.step("profile"))
    }

    @MainActor
    func testOnboardingTrial() throws {
        try audit(LaunchScenario(.fresh, screen: "onboarding", step: "trial"), anchor: AccessibilityID.Paywall.trialButton)
    }

    @MainActor
    func testOnboardingFinale() throws {
        try audit(LaunchScenario(.fresh, screen: "onboarding", step: "finale"), anchor: AccessibilityID.Onboarding.step("finale"))
    }

    @MainActor
    func testScene() throws {
        try audit(LaunchScenario(.unlockedWithHistory), anchor: AccessibilityID.Scene.canvas)
    }

    /// Field Notebook 的首页（计划第 5 节第 2 步）：校准完的一天（DEBUG 样例来源，D-UI-10 第 22 条）。Since D-UI-14 the public Home
    /// (verdict, summary line, Notes toggle, footer) and Home with Notes open (`-DVScreen homeMore`: the four entries) are
    /// audited apart. The anchor waits until the readouts are read: the summary line.
    /// 深色另审一遍（D-UI-10 第 21 条：深色只由令牌推出，样稿外的值也要过对比度）。
    @MainActor
    func testHome() throws {
        try audit(LaunchScenario(.homeCalibrated), anchor: AccessibilityID.Scene.summary)
    }

    @MainActor
    func testHomeDark() throws {
        try audit(LaunchScenario(.homeCalibrated, appearance: .dark), anchor: AccessibilityID.Scene.summary)
    }

    @MainActor
    func testHomeMore() throws {
        try audit(LaunchScenario(.homeCalibrated, screen: "homeMore"), anchor: AccessibilityID.Scene.summary)
    }

    @MainActor
    func testHomeMoreDark() throws {
        try audit(LaunchScenario(.homeCalibrated, appearance: .dark, screen: "homeMore"), anchor: AccessibilityID.Scene.summary)
    }

    /// The scene Home (product v3, `-DVHome scene`): the picture over the whole screen with the date and its two marks, light and dark (the
    /// appearance only colours the sheets; what stands on the picture takes the time of day's ink). No notes since 1 December 2026
    /// (D-UI-23), and no sentence since 26 December (D-UI-30). The anchor is the quick note's mark, there once a settled picture is in
    /// (`LaunchScenario.sceneSettledAnchor`).
    @MainActor
    func testHomeScene() throws {
        try audit(LaunchScenario(.homeCalibrated).sceneHome(), anchor: LaunchScenario.sceneSettledAnchor)
    }

    @MainActor
    func testHomeSceneDark() throws {
        try audit(LaunchScenario(.homeCalibrated, appearance: .dark).sceneHome(), anchor: LaunchScenario.sceneSettledAnchor)
    }

    /// The two sheets the scene Home opens (D-UI-30, 26 December 2026), light and dark: the quick note on its slip, and Details with the day's
    /// sentence, Settings and the focus timer.
    @MainActor
    func testQuickNote() throws {
        // As the session's end (`testSessionEnd`, `testSessionEndMedium`): on a sheet lower than the screen the clipping check reports the words
        // whatever they do (six findings in the Mac's round of 29 December 2026, on words that wrap and a slip that grows with them), so it is
        // asked on a whole page, and everything else at the note's own height, day and night.
        var page: LaunchScenario = LaunchScenario(.homeCalibrated, screen: "checkIn").sceneHome()
        page.extraArguments += ["-DVQuickNoteLarge", "YES"]
        try audit(page, anchor: AccessibilityID.CheckIn.quickNote)
        for appearance in [nil, .dark] as [LaunchScenario.Appearance?] {
            try audit(
                LaunchScenario(.homeCalibrated, appearance: appearance, screen: "checkIn").sceneHome(),
                anchor: AccessibilityID.CheckIn.quickNote, checksClipping: false
            )
        }
    }

    @MainActor
    func testDetailsFromTheSceneHome() throws {
        for appearance in [nil, .dark] as [LaunchScenario.Appearance?] {
            try audit(LaunchScenario(.homeCalibrated, appearance: appearance, screen: "notebook").sceneHome(), anchor: AccessibilityID.Notebook.headline)
        }
    }

    /// The scene Home in a focus session (D-UI-25, 25 December 2026): the session's words and "Remind me then" over the picture, what runs in
    /// the foot card; then the sample walk, whose five faces stand there.
    @MainActor
    func testHomeSceneFocus() throws {
        try audit(LaunchScenario(.homeCalibrated, screen: "firstFocus").sceneHome(), anchor: AccessibilityID.Focus.remindMe)
    }

    @MainActor
    func testHomeSceneWalk() throws {
        try audit(LaunchScenario(.homeCalibrated, screen: "segmentRating").sceneHome(), anchor: AccessibilityID.Focus.segmentRatingStrip)
    }

    /// The scene Home as on a new phone (D-UI-29, 25 December 2026), on a steep rainy day: the line over the grabber that says what can be
    /// touched. The anchor is the quick note's mark: at twice its length the line has no room and is left out.
    @MainActor
    func testHomeSceneTouchLine() throws {
        var home: LaunchScenario = LaunchScenario(.homeSteepRain).sceneHome()
        home.extraArguments += LaunchScenario.touchHintArguments
        try audit(home, anchor: LaunchScenario.sceneSettledAnchor)
    }

    /// The sample day (D-UI-25 and D-UI-29, 25 December 2026): the first screen of a fresh install with its line over the foot card, light
    /// and dark (the card follows the appearance, the picture does not), Home after "Look around first", Home while the person's own day is
    /// on its way, there with "No nights found yet" and its link, and "How it works" with its three days to try.
    @MainActor
    func testSampleFirstScreen() throws {
        try audit(Self.firstScreen(LaunchScenario(.fresh)), anchor: AccessibilityID.Sample.lookAround)
    }

    @MainActor
    func testSampleFirstScreenDark() throws {
        try audit(Self.firstScreen(LaunchScenario(.fresh, appearance: .dark)), anchor: AccessibilityID.Sample.lookAround)
    }

    /// As a new phone draws it, with the line.
    private static func firstScreen(_ fresh: LaunchScenario) -> LaunchScenario {
        var scenario: LaunchScenario = fresh.sampleHome()
        scenario.extraArguments += LaunchScenario.touchHintArguments
        return scenario
    }

    @MainActor
    func testSampleLookingAround() throws {
        try audit(LaunchScenario(.homeLookingAround).sampleHome(), anchor: AccessibilityID.Sample.useMyData)
    }

    @MainActor
    func testHowItWorks() throws {
        try audit(LaunchScenario(.homeCalibrated, screen: "howItWorks").sampleHome(), anchor: AccessibilityID.Sample.close)
    }

    @MainActor
    func testSampleWhileWaiting() throws {
        var waiting: LaunchScenario = LaunchScenario(.homeFirstRun).sampleHome()
        waiting.extraArguments += ["-DVFirstPicture", "none"]
        try audit(waiting, anchor: AccessibilityID.Sample.needs)
    }

    /// The page before Apple's sheet, and "What do I need?".
    @MainActor
    func testUseMyData() throws {
        try audit(LaunchScenario(.fresh, screen: "onboarding", step: "health").sampleHome(), anchor: AccessibilityID.Onboarding.healthContinue)
    }

    @MainActor
    func testFirstRunNeeds() throws {
        try audit(LaunchScenario(.homeFirstRun, screen: "firstRunNeeds").sampleHome(), anchor: AccessibilityID.Sample.checkHealth)
    }

    /// The Notebook hub (product v3): Today's cards and the Last 7 days ledger, light and dark; the anchors wait until the readouts
    /// and the week are read (a card's identifier is there from the first frame, the ledger's only once it is loaded).
    @MainActor
    func testNotebook() throws {
        try audit(LaunchScenario(.homeCalibrated, screen: "notebook"), anchor: AccessibilityID.Notebook.card("slope"))
    }

    @MainActor
    func testNotebookDark() throws {
        try audit(LaunchScenario(.homeCalibrated, appearance: .dark, screen: "notebook"), anchor: AccessibilityID.Notebook.card("slope"))
    }

    @MainActor
    func testNotebookWeek() throws {
        // The old-timer's day: the ledger with all four rows (the calm day has no figure heads).
        try audit(LaunchScenario(.homeOldTimer, screen: "notebookWeek"), anchor: AccessibilityID.Notebook.week)
    }

    /// The card at the foot of Today that says how to add the widget, with its steps unfolded (D-UI-25, 25 December 2026).
    @MainActor
    func testNotebookWidgetCard() throws {
        try audit(
            LaunchScenario(.homeCalibrated, screen: "widgetOffer"), taps: [AccessibilityID.Notebook.widgetCard],
            from: AccessibilityID.Notebook.sheet, anchor: AccessibilityID.Notebook.widgetSteps
        )
    }

    /// "See an example" (31 October 2026) in the public build: the example's Home over Home's first-run state, with its marker
    /// (the anchor), the sample readouts and its own footer (the way out and the day switch).
    @MainActor
    func testExample() throws {
        try audit(LaunchScenario(.homeFirstRun, screen: "example").publicBuild(), anchor: AccessibilityID.Example.marker)
    }

    /// 一个详情页（Recovery, as it opens since D-UI-28: the road close up, the answer, the blue box, the road that gets steeper, "See the
    /// numbers" closed），浅色与深色。
    @MainActor
    func testHomeDetail() throws {
        try audit(LaunchScenario(.homeCalibrated, screen: "detailSlope"), anchor: AccessibilityID.Detail.page("slope"))
    }

    @MainActor
    func testHomeDetailDark() throws {
        try audit(LaunchScenario(.homeCalibrated, appearance: .dark, screen: "detailSlope"), anchor: AccessibilityID.Detail.page("slope"))
    }

    /// The same page with "See the numbers" open, its chart in view: every number, range and chart of the pages is behind such a row (D-UI-28).
    @MainActor
    func testHomeDetailNumbers() throws {
        try audit(
            LaunchScenario(.homeCalibrated, screen: "detailSlope"), taps: [AccessibilityID.Detail.numbers],
            from: AccessibilityID.Detail.page("slope"), anchor: AccessibilityID.Detail.slopeRangeGroup
        )
    }

    /// The Energy page, light: the page whose picture has words on it, the rest of the day over its own skies (`EnergySky`).
    @MainActor
    func testHomeDetailWeather() throws {
        try audit(LaunchScenario(.homeCalibrated, screen: "detailWeather"), anchor: AccessibilityID.Detail.page("weather"))
    }

    /// "You today" on the old-timer's day: seven nights side by side, a button each, with the head of its morning on the bar.
    @MainActor
    func testHomeDetailFigureAge() throws {
        try audit(LaunchScenario(.homeOldTimer, screen: "detailFigureAge"), anchor: AccessibilityID.Detail.figureAgeWeek)
    }

    @MainActor
    func testLocked() throws {
        try audit(LaunchScenario(.lockedExpired), anchor: AccessibilityID.Locked.overlay)
    }

    @MainActor
    func testFocus() throws {
        try audit(LaunchScenario(.unlockedWithHistory, screen: "focus"), anchor: AccessibilityID.Focus.panel)
    }

    /// 结束弹层分两条（Mac 第四到七轮：中号弹层上文字截断那一项把整张弹层的字都报成「大字号可能截断」，布局里没有定高、定行，整页可滚）：
    /// 整页（DEBUG 的 `-DVEndSheetLarge YES`）查全部、含伪语言下的截断；生产的中号高度查截断以外的全部（对比度、点击区……）。
    /// 都画样例会话（`-DVEndSheetSample`：那一句、五张脸与「See the numbers」）——UI 测试没有心率桶，真开真结束的那一场不到一分钟：没有那一句，也没有数字；
    /// 真路径由 `FocusSessionTests` 管。This one opens "See the numbers" first (25 December 2026, D-UI-28): it fails when the row does not open or its
    /// rows are not there, and audits them; the others audit the sheet as it opens, the row closed.
    @MainActor
    func testSessionEnd() throws {
        var large = LaunchScenario(.unlockedWithHistory, screen: "sessionEnd")
        large.extraArguments = ["-DVEndSheetLarge", "YES", "-DVEndSheetSample", "reading"]
        try audit(
            large, taps: [AccessibilityID.Detail.numbers], from: AccessibilityID.Focus.endSheet, anchor: AccessibilityID.Focus.endNumbers
        )
    }

    @MainActor
    func testSessionEndMedium() throws {
        var medium = LaunchScenario(.unlockedWithHistory, screen: "sessionEnd")
        medium.extraArguments = ["-DVEndSheetSample", "reading"]
        try audit(medium, anchor: AccessibilityID.Focus.endSheet, checksClipping: false)
    }

    /// 结束弹层的深色（D-UI-10 第 21 条）：整页、读书会话的样例，夜里的纸、墨、钢笔蓝与五个评分小人过一遍对比度与截断。
    @MainActor
    func testSessionEndDark() throws {
        var large = LaunchScenario(.unlockedWithHistory, appearance: .dark, screen: "sessionEnd")
        large.extraArguments = ["-DVEndSheetLarge", "YES", "-DVEndSheetSample", "reading"]
        try audit(large, anchor: AccessibilityID.Focus.endSheet)
    }

    /// 运动会话结束（“You worked out for 48 min”），整页查全部。
    @MainActor
    func testSessionEndExercise() throws {
        var large = LaunchScenario(.unlockedWithHistory, screen: "sessionEnd")
        large.extraArguments = ["-DVEndSheetLarge", "YES", "-DVEndSheetSample", "exercise"]
        try audit(large, anchor: AccessibilityID.Focus.endSheet)
    }

    @MainActor
    func testPaywall() throws {
        try audit(LaunchScenario(.fresh, screen: "paywall"), anchor: AccessibilityID.Paywall.sheet)
    }

    @MainActor
    func testSettings() throws {
        try audit(LaunchScenario(.unlockedWithHistory, screen: "settings"), anchor: AccessibilityID.Settings.screen)
    }

    /// 设置的子页与弹层（Field Notebook：索引页、印出来的开关与步进器、锈红只在删除，A5）。
    @MainActor
    func testSettingsProfile() throws {
        try audit(LaunchScenario(.unlockedWithHistory, screen: "profile"), anchor: AccessibilityID.Settings.profileScreen)
    }

    @MainActor
    func testSettingsWhoop() throws {
        try audit(LaunchScenario(.unlockedWithHistory, screen: "whoopPage"), anchor: AccessibilityID.Settings.whoopScreen)
    }

    @MainActor
    func testSettingsAppleHealth() throws {
        try audit(LaunchScenario(.unlockedWithHistory, screen: "appleHealth"), anchor: AccessibilityID.Settings.healthScreen)
    }

    /// 走动节奏表用首页样例场景：今天那一档有铅笔圈与「today」。
    @MainActor
    func testWalkRhythm() throws {
        try audit(LaunchScenario(.homeCalibrated, screen: "walkRhythm"), anchor: AccessibilityID.Settings.rhythmScreen)
    }

    @MainActor
    func testDataPage() throws {
        try audit(LaunchScenario(.unlockedWithHistory, screen: "dataPage"), anchor: AccessibilityID.Settings.dataScreen)
    }

    @MainActor
    func testDeleteAllSheet() throws {
        try audit(LaunchScenario(.unlockedWithHistory, screen: "deleteAll"), anchor: AccessibilityID.Settings.deleteAllSheet)
    }

    /// 删除确认的深色：夜里的锈红是推出来的值（`#D29389`，D-UI-10 第 20 条，样稿没有），实心按钮上的字与弹层上的字都要过 4.5:1。
    @MainActor
    func testDeleteAllSheetDark() throws {
        try audit(LaunchScenario(.unlockedWithHistory, appearance: .dark, screen: "deleteAll"), anchor: AccessibilityID.Settings.deleteAllSheet)
    }

    @MainActor
    func testMethods() throws {
        try audit(LaunchScenario(.unlockedWithHistory, screen: "methods"), anchor: AccessibilityID.Methods.screen)
    }

    /// 方法页滚到 § 10 记分卡（首页样例场景有记分卡：横条、结论）与 § 11。
    @MainActor
    func testMethodsScorecard() throws {
        try audit(LaunchScenario(.homeCalibrated, screen: "methodsScorecard"), anchor: AccessibilityID.Methods.forecastScorecard)
    }

    /// 打卡（Field Notebook 第 3 步：整页的详情页弹层，评分小人、精力的小方框、「身体不适」一行）。
    @MainActor
    func testCheckIn() throws {
        try audit(LaunchScenario(.unlockedWithHistory, screen: "checkIn"), anchor: AccessibilityID.CheckIn.sheet)
    }

    /// 打卡的深色（审计缺省只跑浅色；夜里的纸、墨与钢笔蓝在这一屏过一遍对比度与截断，地图 critique 第 6.1 节）。
    @MainActor
    func testCheckInDark() throws {
        try audit(LaunchScenario(.unlockedWithHistory, appearance: .dark, screen: "checkIn"), anchor: AccessibilityID.CheckIn.sheet)
    }

    /// 通知落点卡片（Field Notebook 第 3 步：放在首页上的索引卡，周报一张；`-DVScreen landing`）。
    @MainActor
    func testLanding() throws {
        try audit(LaunchScenario(.unlockedWithHistory, screen: "landing"), anchor: AccessibilityID.Scene.landingCard)
    }

    // MARK: - The screens the tour reached without an audit (8 November 2026, UI review U7)
    //
    // Each reuses its screenshot-tour stop's launch; none needs a tap. Not audited: the region sheet (onboarding and settings),
    // which opens only on a tap, and the screens in neither the tour nor the audit (UI review U8; see the progress entry).
    //
    // Roger's full check only ("全员检查"; Roger, 9 November 2026: "检查不用多检查，就是等我说全员检查的时候再去"): these 18 add
    // about 10 minutes to a Mac round, so they run only when the round is asked for them, `tools/mac-close-out.sh --full-audit`
    // (which sets `TEST_RUNNER_DV_FULL_AUDIT=1`; the test process sees `DV_FULL_AUDIT`). In every other round each one is
    // skipped with the reason (`fullAudit`).

    /// The Apple Health page with "About you" under it, before access is asked.
    @MainActor
    func testOnboardingHealth() throws {
        try fullAudit(LaunchScenario(.fresh, screen: "onboarding", step: "health"), anchor: AccessibilityID.Onboarding.step("health"))
    }

    @MainActor
    func testOnboardingNotifications() throws {
        try fullAudit(
            LaunchScenario(.fresh, screen: "onboarding", step: "notifications"), anchor: AccessibilityID.Onboarding.step("notifications")
        )
    }

    /// The duplicate-steps page (shown when Health reports WHOOP writing steps; `-DVStep` opens it directly).
    @MainActor
    func testOnboardingWhoopWrites() throws {
        try fullAudit(LaunchScenario(.fresh, screen: "onboarding", step: "whoopWrites"), anchor: AccessibilityID.Onboarding.step("whoopWrites"))
    }

    /// Home's session entry on a walk break, with its five rating faces (`-DVScreen segmentRating`), which are interactive.
    @MainActor
    func testSegmentRating() throws {
        try fullAudit(LaunchScenario(.unlockedWithHistory, screen: "segmentRating"), anchor: AccessibilityID.Focus.segmentRatingStrip)
    }

    /// The strain alert's card, with the check-in link under it (1 November 2026).
    @MainActor
    func testLandingAcute() throws {
        var scenario = LaunchScenario(.unlockedWithHistory, screen: "landing")
        scenario.extraArguments = ["-DVLanding", "acute"]
        try fullAudit(scenario, anchor: AccessibilityID.Scene.landingCard)
    }

    @MainActor
    func testHomeDetailRoad() throws {
        try fullAudit(LaunchScenario(.homeCalibrated, screen: "detailRoad"), anchor: AccessibilityID.Detail.page("road"))
    }

    @MainActor
    func testHomeDetailBodyAge() throws {
        try fullAudit(LaunchScenario(.homeCalibrated, screen: "detailBodyAge"), anchor: AccessibilityID.Detail.bodyAgeValue)
    }

    /// Body age while it calibrates: the number with "Early" beside it (until 25 December 2026 the four gates' tallies too).
    @MainActor
    func testHomeDetailBodyAgeCalibrating() throws {
        try fullAudit(LaunchScenario(.homeBodyAgeCalibrating, screen: "detailBodyAge"), anchor: AccessibilityID.Detail.bodyAgeValue)
    }

    /// The slope page before the first settled night.
    @MainActor
    func testHomeDetailFirstRun() throws {
        try fullAudit(LaunchScenario(.homeFirstRun, screen: "detailSlope"), anchor: AccessibilityID.Detail.page("slope"))
    }

    @MainActor
    func testSettingsAlertLayers() throws {
        try fullAudit(LaunchScenario(.unlockedWithHistory, screen: "alertLayers"), anchor: AccessibilityID.Settings.alertLayersScreen)
    }

    @MainActor
    func testSettingsHardwareChanges() throws {
        try fullAudit(LaunchScenario(.unlockedWithHistory, screen: "hardwareChanges"), anchor: AccessibilityID.Settings.hardwareChangesScreen)
    }

    @MainActor
    func testSettingsDiagnostics() throws {
        try fullAudit(LaunchScenario(.unlockedWithHistory, screen: "diagnostics"), anchor: AccessibilityID.Settings.diagnosticsPreview)
    }

    @MainActor
    func testSettingsPrivacyPolicy() throws {
        try fullAudit(LaunchScenario(.unlockedWithHistory, screen: "privacyPolicy"), anchor: AccessibilityID.Settings.privacyPolicyScreen)
    }

    /// Methods' experiment section (§ 23, the personal experiment's status).
    @MainActor
    func testExperiment() throws {
        try fullAudit(LaunchScenario(.unlockedWithHistory, screen: "experiment"), anchor: AccessibilityID.Methods.experimentStatus)
    }

    /// The public App Store build's Home and Settings (no WHOOP; `-DVPublicBuild`).
    @MainActor
    func testPublicHome() throws {
        try fullAudit(LaunchScenario(.homeCalibrated).publicBuild(), anchor: AccessibilityID.Scene.summary)
    }

    @MainActor
    func testPublicSettings() throws {
        try fullAudit(LaunchScenario(.unlockedWithHistory, screen: "settings").publicBuild(), anchor: AccessibilityID.Settings.screen)
    }

    /// The purchase-free Beta build's Home and Settings (no trial, lock, price or restore).
    @MainActor
    func testBetaHome() throws {
        try fullAudit(LaunchScenario(.homeCalibrated).betaBuild(), anchor: AccessibilityID.Scene.summary)
    }

    @MainActor
    func testBetaSettings() throws {
        try fullAudit(LaunchScenario(.unlockedWithHistory, screen: "settings").betaBuild(), anchor: AccessibilityID.Settings.screen)
    }

    // MARK: - 私有

    /// 对比度豁免的两个元素（占位美术）。
    private static let placeholderArt: Set<String> = [AccessibilityID.Scene.canvas, AccessibilityID.Onboarding.tourExample]
    /// The Notebook's cards (`AccessibilityID.Notebook.card(_:)`): disabled while "Not yet", read all the same.
    private static let readWhileDisabledPrefix: String = AccessibilityID.Notebook.card("")
    /// 屏幕底部审计量不准对比度的高度（pt）：iOS 26 滚动边缘渐隐 + Home 指示条。伸进这一条的元素按截图实测像素复核（类型注释）。
    private static let bottomUnmeasurable: CGFloat = 120

    /// 见类型注释「不算问题的」。
    @MainActor
    private static func isExempt(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        switch issue.auditType {
        case .contrast:
            guard let element = issue.element else { return true }
            // A disabled control is exempt, but not a card people read while it waits ("Not yet" on a Notebook card, which does not
            // open until there is a reading): its words are measured as any text is (outside review A-35, 20 November 2026).
            let readWhileDisabled: Bool = element.identifier.hasPrefix(Self.readWhileDisabledPrefix)
            return placeholderArt.contains(element.identifier) || (!element.isEnabled && !readWhileDisabled)
        case .textClipped:
            return issue.detailedDescription.contains("UILabel")
        default:
            return false
        }
    }

    /// Whether a contrast issue is re-checked on the element's rendered pixels (type comment, "审计量不准的"): text elements,
    /// compact buttons (narrower than `compactButtonShare` of the window: not a full-width row), and any element reaching into
    /// the bottom `bottomUnmeasurable` strip (`measurable` is the window without that strip).
    @MainActor
    private static func needsPixelCheck(_ issue: XCUIAccessibilityAuditIssue, measurable: CGRect) -> Bool {
        guard issue.auditType == .contrast, let element = issue.element else { return false }
        let type: XCUIElement.ElementType = element.elementType
        let frame: CGRect = element.frame
        let isCompactButton: Bool = type == .button && frame.width < measurable.width * compactButtonShare
        return type == .staticText || isCompactButton || !measurable.contains(frame)
    }

    /// The share of the window's width from which a button counts as a row, whose contrast issues keep the audit's verdict.
    private static let compactButtonShare: CGFloat = 0.8

    /// Whether this run is Roger's full check (`DV_FULL_AUDIT=1`, from `TEST_RUNNER_DV_FULL_AUDIT=1` that
    /// `tools/mac-close-out.sh --full-audit` exports; xcodebuild passes `TEST_RUNNER_` variables to the test process without the
    /// prefix, as `DV_SCREENSHOT_TOUR_FULL`).
    static var runsFullAudit: Bool {
        ProcessInfo.processInfo.environment["DV_FULL_AUDIT"] == "1"
    }

    /// One of the 18 cases that run only in Roger's full check (see their section): `audit` when the run is one, else skipped.
    @MainActor
    private func fullAudit(_ scenario: LaunchScenario, anchor: String) throws {
        guard Self.runsFullAudit else {
            throw XCTSkip(
                "Runs only in Roger's full check (全员检查): tools/mac-close-out.sh --full-audit, or TEST_RUNNER_DV_FULL_AUDIT=1"
            )
        }
        try audit(scenario, anchor: anchor)
    }

    /// `checksClipping == false`：文字截断那一项不查、伪语言那一遍不跑（只给中号结束弹层，见 `testSessionEndMedium`）。
    /// `taps`: what is tapped once `from` is there, in this order, to reach the state with `anchor`.
    @MainActor
    private func audit(
        _ scenario: LaunchScenario, taps: [String] = [], from start: String? = nil, anchor: String, checksClipping: Bool = true
    ) throws {
        let way = Way(taps: taps, start: start ?? anchor, anchor: anchor)
        continueAfterFailure = true
        var english = scenario
        english.language = "en"
        var types = XCUIAccessibilityAuditType.all.subtracting(.dynamicType)
        if !checksClipping { types.subtract(.textClipped) }
        let englishClipped: [ClippedText] = try run(english, pass: "en", way: way, types: types)
        if !englishClipped.isEmpty {
            attachLargeTextShots(english, pass: "en", way: way, clipped: englishClipped)
        }
        guard checksClipping else { return }

        var pseudo = english
        pseudo.extraArguments += ["-NSDoubleLocalizedStrings", "YES"]
        let pseudoClipped: [ClippedText] = try run(pseudo, pass: "pseudo", way: way, types: .textClipped)
        if !pseudoClipped.isEmpty {
            attachLargeTextShots(pseudo, pass: "pseudo", way: way, clipped: pseudoClipped)
        }
    }

    /// The way from a launch to the state that is audited: `taps` once `start` is there, then `anchor`.
    private struct Way {
        let taps: [String]
        let start: String
        let anchor: String

        /// Walks it, scrolling to what is tapped and to what the taps brought; false when `start`, something to tap or `anchor` never
        /// showed.
        @MainActor
        func walk(in app: XCUIApplication) -> Bool {
            guard AppLaunch.element(start, in: app).waitForExistence(timeout: AppLaunch.timeout) else { return false }
            for identifier in taps {
                guard AppLaunch.element(identifier, in: app).waitForExistence(timeout: AppLaunch.timeout) else { return false }
                AppLaunch.reveal(identifier, in: app).tap()
            }
            guard AppLaunch.element(anchor, in: app).waitForExistence(timeout: AppLaunch.timeout) else { return false }
            if !taps.isEmpty { AppLaunch.reveal(anchor, in: app) }
            return true
        }
    }

    /// A text the audit reported as "may be clipped at larger Dynamic Type sizes": what finds it again at a larger size.
    private struct ClippedText {
        let type: XCUIElement.ElementType
        let label: String
    }

    /// One reported issue: its failure line, its element (nil when the audit names none), the element's frame when the audit
    /// reported it, and whether its contrast is re-checked on pixels.
    private struct Finding {
        let line: String
        let element: XCUIElement?
        let frame: CGRect
        let pixelCheck: Bool
    }

    /// The text sizes a pass with "Text clipped" findings is also photographed at (`attachLargeTextShots`), with the suffix of
    /// the attachment name: the largest standard size and the largest accessibility size (AX5).
    private static let largeTextSizes: [(category: String, suffix: String)] = [
        ("UICTContentSizeCategoryXXXL", "xxxl"),
        ("UICTContentSizeCategoryAccessibilityXXXL", "ax5"),
    ]

    /// Evidence for "Text clipped" findings ("may be clipped at larger Dynamic Type sizes"): the audit steps the text size while
    /// it checks, but its findings come back with default-size frames and screenshots, which show nothing cut. So the pass's
    /// screen is launched again at each of `largeTextSizes` and photographed (`audit_<test>_<pass>_<size>`; the close-out script
    /// carries `audit_*` shots to `docs/ui-screenshots/`): what the larger sizes really draw, squeezed or whole.
    ///
    /// Then each reported text is looked up again at that size by its type and label, scrolled into view, and measured: one
    /// stdout line `[clip-check] <test> <pass> <size> "<label>" frame=… left=… right=… bottom=…` with how far its ink reaches
    /// past its own frame (`ScreenPixels.overflow`), and a crop around it (`audit_<test>_<pass>_<size>_clip<n>`). The
    /// close-out script copies the lines into the result commit message. They are evidence, not a verdict: the audit's
    /// findings stay the failures.
    @MainActor
    private func attachLargeTextShots(_ scenario: LaunchScenario, pass: String, way: Way, clipped: [ClippedText]) {
        var lines: [String] = []
        for size in Self.largeTextSizes {
            var large = scenario
            large.contentSize = size.category
            let app = AppLaunch.launch(large)
            if way.walk(in: app) {
                AppLaunch.settle()
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "audit_\(evidenceName)_\(pass)_\(size.suffix)"
                shot.lifetime = .keepAlways
                add(shot)
                lines += clipChecks(clipped, in: app, pass: pass, size: size.suffix)
            }
            app.terminate()
        }
        guard !lines.isEmpty else { return }
        print(lines.joined(separator: "\n"))
        let report = XCTAttachment(string: lines.joined(separator: "\n"))
        report.name = "audit_\(evidenceName)_\(pass)_clipcheck"
        report.lifetime = .keepAlways
        add(report)
    }

    /// The `[clip-check]` lines for one launch at a large size (see `attachLargeTextShots`), with a crop per text found.
    @MainActor
    private func clipChecks(_ clipped: [ClippedText], in app: XCUIApplication, pass: String, size: String) -> [String] {
        let window: CGRect = app.frame
        var lines: [String] = []
        for (offset, text) in clipped.enumerated() {
            let head: String = "\(Self.clipCheckPrefix) \(evidenceName) \(pass) \(size) \"\(text.label)\""
            let element: XCUIElement = app.descendants(matching: text.type).matching(NSPredicate(format: "label == %@", text.label)).firstMatch
            guard element.exists else {
                lines.append(head + " not found")
                continue
            }
            ScrollIntoView.reveal(element, in: app, area: Self.visibleArea(of: window))
            let frame: CGRect = element.frame
            guard window.contains(frame), let pixels = ScreenPixels(screenOf: app) else {
                lines.append(head + " frame=" + Self.rectangle(frame) + " not on screen")
                continue
            }
            let reach = pixels.overflow(beyond: frame, within: window)
            lines.append(head + " frame=" + Self.rectangle(frame) + " left=" + Self.points(reach.left) + " right="
                + Self.points(reach.right) + " bottom=" + Self.points(reach.bottom))
            if let crop = pixels.crop(frame.insetBy(dx: -Self.cropMargin, dy: -Self.cropMargin / 2)) {
                let attachment = XCTAttachment(image: UIImage(cgImage: crop))
                attachment.name = "audit_\(evidenceName)_\(pass)_\(size)_clip\(offset + 1)"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
        }
        return lines
    }

    /// What every clip-check line starts with (the close-out script greps for it).
    private static let clipCheckPrefix = "[clip-check]"
    /// How much paper a clip-check crop keeps around the text (points; half of it above and below).
    private static let cropMargin: CGFloat = 48

    /// The part of the window a text is scrolled into before it is measured: below the status bar and a sheet's header, above
    /// the bottom strip where the opaque footers sit (`bottomUnmeasurable`).
    private static func visibleArea(of window: CGRect) -> CGRect {
        CGRect(x: window.minX, y: window.minY + 100, width: window.width, height: window.height - 100 - bottomUnmeasurable)
    }

    /// 每个问题记一条失败，写清是哪个元素（审计自带的失败只有问题类型——收口脚本把失败行带回云端，要能据此改）。
    /// Returns the "Text clipped" findings with a label (the caller photographs and measures them at larger sizes).
    ///
    /// Contrast re-checks on pixels (type comment, "审计量不准的") run after the audit, in two steps. First every element where
    /// the audit saw it, without moving anything, and the evidence of the screen as the audit saw it. Then the elements that
    /// reach into the bottom strip, top to bottom, each scrolled up just far enough first (`ScrollIntoView`). Measuring in one
    /// pass in the audit's order let a swipe for a bottom element carry the elements after it off screen, and their shots came
    /// back black: 1.0:1 for the slope page's tier words, the settings rows and the methods paragraphs (Mac close-out of
    /// 23 October 2026). An element that is not on screen when its turn comes is not measured: the audit's finding stands, and
    /// the line says so.
    @MainActor
    @discardableResult
    private func run(_ scenario: LaunchScenario, pass: String, way: Way, types: XCUIAccessibilityAuditType) throws -> [ClippedText] {
        let app = AppLaunch.launch(scenario)
        defer { app.terminate() }
        XCTAssertTrue(way.walk(in: app), "屏没打开：\(way.anchor)")
        AppLaunch.settle()
        let window = app.frame
        let measurable = CGRect(x: window.minX, y: window.minY, width: window.width, height: window.height - Self.bottomUnmeasurable)
        var reported: [Finding] = []
        var clipped: [ClippedText] = []
        try app.performAccessibilityAudit(for: types) { issue in
            if !Self.isExempt(issue) {
                let frame: CGRect = issue.element?.frame ?? .null
                reported.append(Finding(line: Self.describe(issue), element: issue.element, frame: frame,
                                        pixelCheck: Self.needsPixelCheck(issue, measurable: measurable)))
                if issue.auditType == .textClipped, let element = issue.element, !element.label.isEmpty {
                    clipped.append(ClippedText(type: element.elementType, label: element.label))
                }
            }
            return true
        }
        var failures: [(line: String, element: XCUIElement?)] = []
        var scrolled: [Finding] = []
        for finding in reported {
            guard finding.pixelCheck, let element = finding.element else {
                failures.append((finding.line, finding.element))
                continue
            }
            guard measurable.contains(finding.frame) else {
                scrolled.append(finding)
                continue
            }
            if let line = recheckContrast(finding, element: element, app: app, window: window, pass: pass) {
                failures.append((line, element))
            }
        }
        // The screen as the audit saw it, before anything scrolls.
        attachEvidence(failures.map(\.element), app: app, pass: pass)
        var evidenceIndex: Int = min(failures.compactMap(\.element).count, Self.maximumElementShots)
        for finding in scrolled.sorted(by: { $0.frame.minY < $1.frame.minY }) {
            guard let element = finding.element else { continue }
            // What has scrolled off the top is brought below a sheet's header, and not to the window's edge, where no page lies.
            ScrollIntoView.reveal(element, in: app, area: Self.visibleArea(of: window))
            guard let line = recheckContrast(finding, element: element, app: app, window: window, pass: pass) else { continue }
            failures.append((line, element))
            evidenceIndex += 1
            attachElementShot(element, pass: pass, index: evidenceIndex)
        }
        // An issue without an element has no element screenshot: the pass attaches the accessibility tree instead, and the failure
        // line names that attachment.
        let tree: String = "audit_\(evidenceName)_\(pass)_tree"
        for failure in failures {
            let pointer: String = failure.element == nil ? "｜tree: " + tree : ""
            XCTFail("[\(pass)] " + failure.line + pointer)
        }
        if failures.contains(where: { $0.element == nil }) {
            attachAccessibilityTree(of: app, named: tree)
        }
        return clipped
    }

    /// The pixel re-check of one contrast finding (type comment, "审计量不准的"): nil when the element's pixels measure at least
    /// `minimumTextContrast` (a note is attached), else the failure line with the measured value, or with "not measured" when
    /// the element is not wholly on screen or its shot cannot be read (the audit's finding stands).
    @MainActor
    private func recheckContrast(
        _ finding: Finding, element: XCUIElement, app: XCUIApplication, window: CGRect, pass: String
    ) -> String? {
        guard let ratio = Self.renderedContrast(of: element, app: app, window: window) else {
            return finding.line + "｜实测像素：not measured (not on screen)"
        }
        let measured = String(format: "%.1f", ratio)
        guard ratio >= Self.minimumTextContrast else {
            return finding.line + "｜实测像素 \(measured):1"
        }
        let note = XCTAttachment(string: "[\(pass)] 审计报对比度不够，实测像素 \(measured):1，按误报算｜" + finding.line)
        note.name = "contrast_false_positive_\(pass)"
        note.lifetime = .keepAlways
        add(note)
        return nil
    }

    /// 正文的对比度下限（WCAG 2 AA，4.5:1）。
    private static let minimumTextContrast = 4.5

    /// 元素截图里最暗与最亮像素的对比度（WCAG 2 的相对亮度，sRGB）：文字元素里就是字芯对底色。元素不全在窗口里、或截不到图返回 nil
    ///（按审计的结论算）。
    /// For a compact button it is again text against background: a link or secondary button is text in one ink on the paper, a
    /// primary button a solid fill with paper-coloured text.
    ///
    /// A text taller than the part of the window it can be read in never fits on screen, however it is scrolled: the diagnostics
    /// report is one selectable text of about two screens (`testSettingsDiagnostics`, first run in the Mac round on `d270ccf7`,
    /// 9 November 2026). For such a text the part in view is measured instead, from a screen shot, between a sheet's header and
    /// the footer strip (`visibleArea(of:)`), when at least `minimumMeasuredHeight` of it is there.
    @MainActor
    private static func renderedContrast(of element: XCUIElement, app: XCUIApplication, window: CGRect) -> Double? {
        let frame: CGRect = element.frame
        guard element.exists, !frame.isEmpty else { return nil }
        if window.contains(frame) {
            guard let image = element.screenshot().image.cgImage, let pixels = ScreenPixels(image, pointWidth: frame.width) else {
                return nil
            }
            return pixels.contrast()
        }
        let visible: CGRect = visibleArea(of: window)
        let part: CGRect = frame.intersection(visible)
        guard frame.height > visible.height, !part.isNull, part.height >= minimumMeasuredHeight,
              let screen = ScreenPixels(screenOf: app), let crop = screen.crop(part),
              let pixels = ScreenPixels(crop, pointWidth: part.width) else { return nil }
        return pixels.contrast()
    }

    /// How much of a text taller than the screen must be in view to be measured (points): several lines.
    private static let minimumMeasuredHeight: CGFloat = 80

    /// Evidence for every pass with issues (8 October 2026: the owner does not want to send screenshots by hand each round): one
    /// full-screen shot and one element shot per issue that has an element (at most `maximumElementShots`), attachments
    /// `audit_<test>_<pass>` and `audit_<test>_<pass>_<n>`. The close-out script exports them and commits them to
    /// `docs/ui-screenshots/` on the work branch.
    @MainActor
    private func attachEvidence(_ elements: [XCUIElement?], app: XCUIApplication, pass: String) {
        guard !elements.isEmpty else { return }
        let screen = XCTAttachment(screenshot: app.screenshot())
        screen.name = "audit_\(evidenceName)_\(pass)"
        screen.lifetime = .keepAlways
        add(screen)
        var index = 0
        for element in elements.compactMap({ $0 }) where element.exists && !element.frame.isEmpty {
            index += 1
            guard index <= Self.maximumElementShots else { break }
            attachElementShot(element, pass: pass, index: index)
        }
    }

    /// The most element shots one pass attaches.
    private static let maximumElementShots = 12

    /// One element shot, `audit_<test>_<pass>_<n>` (none past `maximumElementShots`).
    @MainActor
    private func attachElementShot(_ element: XCUIElement, pass: String, index: Int) {
        guard index <= Self.maximumElementShots, element.exists, !element.frame.isEmpty else { return }
        let shot = XCTAttachment(screenshot: element.screenshot())
        shot.name = "audit_\(evidenceName)_\(pass)_\(index)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// The accessibility tree as the UI test sees it (`debugDescription`: every element's type, identifier, label and frame), for a
    /// pass with issues the audit names no element for. `XCUIAccessibilityAuditIssue` offers nothing beyond `element`, `auditType`,
    /// `compactDescription` and `detailedDescription` (all in the failure line), so the tree is what is left to go on: the candidates
    /// are texts that show in the full-screen shot but are not elements of their own in the tree (merged into a combined element,
    /// hidden, or under a container that ignores its children). The close-out script carries `audit_*_tree` to `docs/ui-screenshots/`.
    @MainActor
    private func attachAccessibilityTree(of app: XCUIApplication, named attachmentName: String) {
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = attachmentName
        tree.lifetime = .keepAlways
        add(tree)
    }

    /// The test's own name for attachment names (`testHome` from `-[AccessibilityAuditTests testHome]`).
    @MainActor
    private var evidenceName: String {
        name.components(separatedBy: " ").last?.trimmingCharacters(in: CharacterSet(charactersIn: "]")) ?? "audit"
    }

    /// `(x,y w×h)` with two decimals.
    private static func rectangle(_ frame: CGRect) -> String {
        String(format: "(%.2f,%.2f %.2f×%.2f)", Double(frame.minX), Double(frame.minY), Double(frame.width), Double(frame.height))
    }

    /// Points with one decimal.
    private static func points(_ value: CGFloat) -> String {
        String(format: "%.1f", Double(value))
    }

    /// 问题 + 元素（类型的 rawValue、标识符、旁白标签、位置与大小）+ 审计的详细说明，一行。
    @MainActor
    private static func describe(_ issue: XCUIAccessibilityAuditIssue) -> String {
        var line = issue.compactDescription
        if let element = issue.element {
            let frame = element.frame
            line += "｜type=\(element.elementType.rawValue) id=\(element.identifier) label=\"\(element.label)\""
            // Two decimals, not whole points: whether a "Text clipped" flag follows a sub-point position or size shows only here.
            let geometry: String = String(format: "%.2f,%.2f %.2f×%.2f",
                                          Double(frame.minX), Double(frame.minY), Double(frame.width), Double(frame.height))
            line += " frame=(" + geometry + ")"
        } else {
            line += "｜（没有元素）"
        }
        return line + "｜" + issue.detailedDescription.replacingOccurrences(of: "\n", with: " ")
    }
}
