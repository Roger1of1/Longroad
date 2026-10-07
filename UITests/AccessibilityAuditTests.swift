import XCTest

/// 无障碍审计（阶段 6 Task 13）：每个屏一条，`performAccessibilityAudit` 两遍——英文全部审计类型一遍，双倍长度伪语言
///（`-NSDoubleLocalizedStrings YES`）只查文字截断一遍（「伪语言下任何按钮不许截断」）。
///
/// 豁免只有两条，都是对比度、都是占位美术：场景画布（`Scene.canvas`）与引导价值说明页的示例场景（`Onboarding.tourExample`，同一个渲染器）。
/// 场景屏（场景、锁定、专注中）另外不跑 Dynamic Type 一项：叠层行与会话面板按第 4 节封顶在 AX2（`ChromeMetrics.sceneChromeDynamicTypeLimit`，
/// 不让字盖掉整幅画），审计会把封顶记成「部分不支持」；那里的大字号由截图巡览的 AX3 与实机第 46 项（AX5 全程）核对。其余问题一律修。
final class AccessibilityAuditTests: XCTestCase {

    @MainActor
    func testOnboarding() throws {
        try audit(LaunchScenario(.fresh, screen: "onboarding", step: "tour"), anchor: AccessibilityID.Onboarding.step("tour"))
    }

    @MainActor
    func testScene() throws {
        try audit(LaunchScenario(.unlockedWithHistory), anchor: AccessibilityID.Scene.canvas, sceneScreen: true)
    }

    @MainActor
    func testLocked() throws {
        try audit(LaunchScenario(.lockedExpired), anchor: AccessibilityID.Locked.overlay, sceneScreen: true)
    }

    @MainActor
    func testFocus() throws {
        try audit(LaunchScenario(.unlockedWithHistory, screen: "focus"), anchor: AccessibilityID.Focus.panel, sceneScreen: true)
    }

    @MainActor
    func testSessionEnd() throws {
        try audit(LaunchScenario(.unlockedWithHistory, screen: "sessionEnd"), anchor: AccessibilityID.Focus.endSheet)
    }

    @MainActor
    func testPaywall() throws {
        try audit(LaunchScenario(.fresh, screen: "paywall"), anchor: AccessibilityID.Paywall.sheet)
    }

    @MainActor
    func testSettings() throws {
        try audit(LaunchScenario(.unlockedWithHistory, screen: "settings"), anchor: AccessibilityID.Settings.screen)
    }

    @MainActor
    func testMethods() throws {
        try audit(LaunchScenario(.unlockedWithHistory, screen: "methods"), anchor: AccessibilityID.Methods.screen)
    }

    // MARK: - 私有

    /// 对比度豁免的两个元素（占位美术）。
    private static let placeholderArt: Set<String> = [AccessibilityID.Scene.canvas, AccessibilityID.Onboarding.tourExample]

    @MainActor
    private func audit(_ scenario: LaunchScenario, anchor: String, sceneScreen: Bool = false) throws {
        continueAfterFailure = true
        var english = scenario
        english.language = "en"
        let types: XCUIAccessibilityAuditType = sceneScreen ? XCUIAccessibilityAuditType.all.subtracting(.dynamicType) : .all
        try run(english, pass: "en", anchor: anchor, types: types)

        var pseudo = english
        pseudo.extraArguments = ["-NSDoubleLocalizedStrings", "YES"]
        try run(pseudo, pass: "pseudo", anchor: anchor, types: .textClipped)
    }

    /// 每个问题记一条失败，写清是哪个元素（审计自带的失败只有问题类型——收口脚本把失败行带回云端，要能据此改）。
    @MainActor
    private func run(_ scenario: LaunchScenario, pass: String, anchor: String, types: XCUIAccessibilityAuditType) throws {
        let app = AppLaunch.launch(scenario)
        defer { app.terminate() }
        XCTAssertTrue(AppLaunch.element(anchor, in: app).waitForExistence(timeout: AppLaunch.timeout), "屏没打开：\(anchor)")
        AppLaunch.settle()
        var findings: [String] = []
        try app.performAccessibilityAudit(for: types) { issue in
            if issue.auditType == .contrast, Self.placeholderArt.contains(issue.element?.identifier ?? "") { return true }
            findings.append(Self.describe(issue))
            return true
        }
        for finding in findings {
            XCTFail("[\(pass)] " + finding)
        }
    }

    /// 问题 + 元素（类型的 rawValue、标识符、旁白标签、位置与大小）+ 审计的详细说明，一行。
    @MainActor
    private static func describe(_ issue: XCUIAccessibilityAuditIssue) -> String {
        var line = issue.compactDescription
        if let element = issue.element {
            let frame = element.frame
            line += "｜type=\(element.elementType.rawValue) id=\(element.identifier) label=\"\(element.label)\""
            line += " frame=(\(Int(frame.minX)),\(Int(frame.minY)) \(Int(frame.width))×\(Int(frame.height)))"
        } else {
            line += "｜（没有元素）"
        }
        return line + "｜" + issue.detailedDescription.replacingOccurrences(of: "\n", with: " ")
    }
}
