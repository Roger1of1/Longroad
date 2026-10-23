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
///   all four appearances. An element reaching into the bottom strip is first scrolled up out of it, at most two swipes
///   (`scrollIntoMeasurableArea`), so the pixels measured are its own and not those of the opaque footer covering it (Mac
///   close-out of 23 October 2026: a "—" under Home's "Start focus" measured 2.2:1, the button's fill). This is no exemption:
///   an element that does not move is measured where it is, and a real shortfall still fails.
/// - **Dynamic Type**：整项不跑。它对系统默认字体样式有已知误报（导航栏按钮、列表段头、`LabeledContent` 都报「部分不支持」）；
///   我们自己的写法由源码守门（`DynamicTypeSourceGuardTests`：不写死字号、不缩字、不封顶，例外带理由），样子由截图巡览的 AX3 与
///   实机第 46 项（AX5 全程）核对。
/// - **文字截断**：UIKit 画的系统字（导航栏标题、菜单式选择器的值——详细说明里写着 `UILabel`），按系统设计截断，全文由读屏与
///   大字查看器给出。中号高度的结束弹层不查这一项、改在整页上查（`testSessionEnd` / `testSessionEndMedium`）。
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

    /// Field Notebook 的首页（计划第 5 节第 2 步）：校准完的一天，四条读数齐（DEBUG 样例来源，D-UI-10 第 22 条）；锚点等到身体年龄的遮罩，
    /// 即读数已读到。深色另审一遍（D-UI-10 第 21 条：深色只由令牌推出，样稿外的值也要过对比度）。
    @MainActor
    func testHome() throws {
        try audit(LaunchScenario(.homeCalibrated), anchor: AccessibilityID.Scene.bodyAgeReveal)
    }

    @MainActor
    func testHomeDark() throws {
        try audit(LaunchScenario(.homeCalibrated, appearance: .dark), anchor: AccessibilityID.Scene.bodyAgeReveal)
    }

    /// 一个详情页（坡度：四档的铅笔圈、大读数与置信刻痕、事实行、28 夜的图、数据来源与「Data by WHOOP」），浅色与深色。
    @MainActor
    func testHomeDetail() throws {
        try audit(LaunchScenario(.homeCalibrated, screen: "detailSlope"), anchor: AccessibilityID.Detail.page("slope"))
    }

    @MainActor
    func testHomeDetailDark() throws {
        try audit(LaunchScenario(.homeCalibrated, appearance: .dark, screen: "detailSlope"), anchor: AccessibilityID.Detail.page("slope"))
    }

    /// The weather detail page, light. It bisects the slope page's "Hit area is too small" issue without an element (Mac close-out
    /// of 22 October 2026, light and dark): weather shares the sheet frame (header, title, close button), the hero figure, the fact
    /// cells, the detail sections, "How it's figured" and the data-source rows with the slope page, but has no tier scale, nights
    /// chart or confidence marks. If weather reports the same issue, the culprit is a shared block (the data-source rows' links
    /// only if the audit also checks below the fold: they are off screen in the slope page's evidence shot); if not, it is one of
    /// the slope-only blocks.
    @MainActor
    func testHomeDetailWeather() throws {
        try audit(LaunchScenario(.homeCalibrated, screen: "detailWeather"), anchor: AccessibilityID.Detail.page("weather"))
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
    /// 都画样例会话（`-DVEndSheetSample`：成本句与三格 / 两格事实行，样稿 p5）——UI 测试没有心率桶，真开真结束的那一场只有一格，
    /// 事实行的三栏与两栏要在这里过截断与对比度；真路径由 `FocusSessionTests` 管。
    @MainActor
    func testSessionEnd() throws {
        var large = LaunchScenario(.unlockedWithHistory, screen: "sessionEnd")
        large.extraArguments = ["-DVEndSheetLarge", "YES", "-DVEndSheetSample", "reading"]
        try audit(large, anchor: AccessibilityID.Focus.endSheet)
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

    /// 运动会话结束（两格事实：心率、这一场多长与怎么结束的），整页查全部。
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

    /// 方法页滚到 § 9 记分卡（首页样例场景有记分卡：横条、结论）与 § 10。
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

    // MARK: - 私有

    /// 对比度豁免的两个元素（占位美术）。
    private static let placeholderArt: Set<String> = [AccessibilityID.Scene.canvas, AccessibilityID.Onboarding.tourExample]
    /// 屏幕底部审计量不准对比度的高度（pt）：iOS 26 滚动边缘渐隐 + Home 指示条。伸进这一条的元素按截图实测像素复核（类型注释）。
    private static let bottomUnmeasurable: CGFloat = 120

    /// 见类型注释「不算问题的」。
    @MainActor
    private static func isExempt(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        switch issue.auditType {
        case .contrast:
            guard let element = issue.element else { return true }
            return placeholderArt.contains(element.identifier) || !element.isEnabled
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

    /// `checksClipping == false`：文字截断那一项不查、伪语言那一遍不跑（只给中号结束弹层，见 `testSessionEndMedium`）。
    @MainActor
    private func audit(_ scenario: LaunchScenario, anchor: String, checksClipping: Bool = true) throws {
        continueAfterFailure = true
        var english = scenario
        english.language = "en"
        var types = XCUIAccessibilityAuditType.all.subtracting(.dynamicType)
        if !checksClipping { types.subtract(.textClipped) }
        if try run(english, pass: "en", anchor: anchor, types: types) {
            attachLargeTextShots(english, pass: "en", anchor: anchor)
        }
        guard checksClipping else { return }

        var pseudo = english
        pseudo.extraArguments += ["-NSDoubleLocalizedStrings", "YES"]
        if try run(pseudo, pass: "pseudo", anchor: anchor, types: .textClipped) {
            attachLargeTextShots(pseudo, pass: "pseudo", anchor: anchor)
        }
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
    @MainActor
    private func attachLargeTextShots(_ scenario: LaunchScenario, pass: String, anchor: String) {
        for size in Self.largeTextSizes {
            var large = scenario
            large.contentSize = size.category
            let app = AppLaunch.launch(large)
            if AppLaunch.element(anchor, in: app).waitForExistence(timeout: AppLaunch.timeout) {
                AppLaunch.settle()
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "audit_\(evidenceName)_\(pass)_\(size.suffix)"
                shot.lifetime = .keepAlways
                add(shot)
            }
            app.terminate()
        }
    }

    /// Scrolls an element that reaches into the bottom strip (`bottomUnmeasurable`) up into the measurable part of the window
    /// before its pixels are measured, at most `revealSwipes` swipes; an element that does not move (a pinned footer's own
    /// button, a screen that does not scroll) is measured where it is. Behind the opaque footers the strip holds rows that the
    /// footer covers: the landing card pushed Home's readouts down and the audit reported a covered "—" with contrast 2.2:1,
    /// which was the "Start focus" button's fill measured through the dash's frame (Mac close-out of 23 October 2026,
    /// `audit_testLanding_en_1.png`).
    @MainActor
    private static func scrollIntoMeasurableArea(_ element: XCUIElement, app: XCUIApplication, measurable: CGRect) {
        var swipes = 0
        while element.exists, !measurable.contains(element.frame), swipes < revealSwipes {
            let before: CGRect = element.frame
            app.swipeUp()
            AppLaunch.settle()
            swipes += 1
            if element.frame == before { break }
        }
    }

    /// The most swipes `scrollIntoMeasurableArea` makes for one element.
    private static let revealSwipes = 2

    /// 每个问题记一条失败，写清是哪个元素（审计自带的失败只有问题类型——收口脚本把失败行带回云端，要能据此改）。
    /// Returns whether the pass had "Text clipped" findings (the caller then attaches the large-text shots).
    @MainActor
    @discardableResult
    private func run(_ scenario: LaunchScenario, pass: String, anchor: String, types: XCUIAccessibilityAuditType) throws -> Bool {
        let app = AppLaunch.launch(scenario)
        defer { app.terminate() }
        XCTAssertTrue(AppLaunch.element(anchor, in: app).waitForExistence(timeout: AppLaunch.timeout), "屏没打开：\(anchor)")
        AppLaunch.settle()
        let window = app.frame
        let measurable = CGRect(x: window.minX, y: window.minY, width: window.width, height: window.height - Self.bottomUnmeasurable)
        var reported: [(line: String, element: XCUIElement?, pixelCheck: Bool)] = []
        var clipped = false
        try app.performAccessibilityAudit(for: types) { issue in
            if !Self.isExempt(issue) {
                reported.append((Self.describe(issue), issue.element, Self.needsPixelCheck(issue, measurable: measurable)))
                if issue.auditType == .textClipped { clipped = true }
            }
            return true
        }
        // 文字与底部那一条的对比度按截图实测像素复核（类型注释「审计量不准的」）：审计结束之后再截图，不在审计的回调里动界面。
        var findings: [(line: String, element: XCUIElement?)] = []
        for finding in reported {
            if finding.pixelCheck, let element = finding.element {
                Self.scrollIntoMeasurableArea(element, app: app, measurable: measurable)
            }
            guard finding.pixelCheck, let element = finding.element, let ratio = Self.renderedContrast(of: element) else {
                findings.append((finding.line, finding.element))
                continue
            }
            let measured = String(format: "%.1f", ratio)
            if ratio >= Self.minimumTextContrast {
                let note = XCTAttachment(string: "[\(pass)] 审计报对比度不够，实测像素 \(measured):1，按误报算｜" + finding.line)
                note.name = "contrast_false_positive_\(pass)"
                note.lifetime = .keepAlways
                add(note)
            } else {
                findings.append((finding.line + "｜实测像素 \(measured):1", finding.element))
            }
        }
        // An issue without an element has no element screenshot: the pass attaches the accessibility tree instead, and the failure
        // line names that attachment.
        let tree: String = "audit_\(evidenceName)_\(pass)_tree"
        for finding in findings {
            let pointer: String = finding.element == nil ? "｜tree: " + tree : ""
            XCTFail("[\(pass)] " + finding.line + pointer)
        }
        attachEvidence(findings.map(\.element), app: app, pass: pass)
        if findings.contains(where: { $0.element == nil }) {
            attachAccessibilityTree(of: app, named: tree)
        }
        return clipped
    }

    /// 正文的对比度下限（WCAG 2 AA，4.5:1）。
    private static let minimumTextContrast = 4.5

    /// 元素截图里最暗与最亮像素的对比度（WCAG 2 的相对亮度，sRGB）：文字元素里就是字芯对底色。截不到图返回 nil（按审计的结论算）。
    /// For a compact button it is again text against background: a link or secondary button is text in one ink on the paper, a
    /// primary button a solid fill with paper-coloured text.
    @MainActor
    private static func renderedContrast(of element: XCUIElement) -> Double? {
        guard element.exists, !element.frame.isEmpty, let image = element.screenshot().image.cgImage,
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let width = image.width
        let height = image.height
        guard width > 0, height > 0 else { return nil }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        var darkest = 1.0
        var lightest = 0.0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            let value = relativeLuminance(red: pixels[index], green: pixels[index + 1], blue: pixels[index + 2])
            darkest = min(darkest, value)
            lightest = max(lightest, value)
        }
        return (lightest + 0.05) / (darkest + 0.05)
    }

    /// WCAG 2 的相对亮度（sRGB 的 8 位通道）。
    private static func relativeLuminance(red: UInt8, green: UInt8, blue: UInt8) -> Double {
        func linear(_ channel: UInt8) -> Double {
            let value = Double(channel) / 255
            return value <= 0.040_45 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.212_6 * linear(red) + 0.715_2 * linear(green) + 0.072_2 * linear(blue)
    }

    /// Evidence for every pass with issues (8 October 2026: the owner does not want to send screenshots by hand each round): one
    /// full-screen shot and one element shot per issue that has an element (at most 12), attachments `audit_<test>_<pass>` and
    /// `audit_<test>_<pass>_<n>`. The close-out script exports them and commits them to `docs/ui-screenshots/` on the work branch.
    @MainActor
    private func attachEvidence(_ elements: [XCUIElement?], app: XCUIApplication, pass: String) {
        guard !elements.isEmpty else { return }
        let test: String = evidenceName
        let screen = XCTAttachment(screenshot: app.screenshot())
        screen.name = "audit_\(test)_\(pass)"
        screen.lifetime = .keepAlways
        add(screen)
        var index = 0
        for element in elements.compactMap({ $0 }) where element.exists && !element.frame.isEmpty {
            index += 1
            guard index <= 12 else { break }
            let shot = XCTAttachment(screenshot: element.screenshot())
            shot.name = "audit_\(test)_\(pass)_\(index)"
            shot.lifetime = .keepAlways
            add(shot)
        }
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
