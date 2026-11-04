import Foundation

/// 一次 UI 测试启动的参数（阶段 6 第 8 节）：场景（`-DVUITest`，app 里的 `UITestScenario`）、语言（`-AppleLanguages`）、
/// 字号（`-UIPreferredContentSizeCategoryName`）、深浅（`-DVColorScheme`）与 DEBUG 直达（`-DVScreen`、`-DVStep`、`-DVWhoopConnect`）。
/// UI 测试 target 不编 app 的代码（除了 `AccessibilityID`），场景名在这里按原始值再写一遍。
struct LaunchScenario {

    enum Scenario: String {
        case fresh
        case lockedExpired
        case unlocked
        case unlockedWithHistory
        /// Field Notebook 的五个首页场景（D-UI-10 第 22 条；app 里 DEBUG 的样例来源答读数）。
        case homeCalibrated
        case homeBodyAgeCalibrating
        case homeFirstRun
        case homeAppleWatchOnly
        case homeSteepRain
    }

    enum Appearance: String {
        case light
        case dark
    }

    var scenario: Scenario
    /// `en`、`zh-Hans`；nil = 跟随模拟器。
    var language: String?
    /// `UIContentSizeCategory` 的原始值，如 `UICTContentSizeCategoryAccessibilityXXXL`（AX3）；nil = 默认。
    var contentSize: String?
    var appearance: Appearance?
    /// `DebugLaunchScreen` 的原始值（`-DVScreen`）。
    var screen: String?
    /// `OnboardingStep` 的原始值（`-DVStep`）。
    var step: String?
    /// `WhoopConnectMethod` 的原始值（`-DVWhoopConnect`）。
    var whoopConnect: String?
    /// 其余启动参数（如双倍长度伪语言 `-NSDoubleLocalizedStrings YES`，截图巡览用）。
    var extraArguments: [String] = []
    /// The figure's posture clips stop at their first frame (`-DVFigureAt 0`, DEBUG): since 4 November 2026 a standing or resting
    /// figure breathes and now and then plays an action, so without the pin two runs' screenshots of the same screen would show
    /// it at different moments. The walk still walks, as before. A test that passes its own `-DVFigureAt` (`FigureActionsTests`)
    /// keeps it.
    static let figurePin: [String] = ["-DVFigureAt", "0"]

    init(
        _ scenario: Scenario, language: String? = nil, contentSize: String? = nil, appearance: Appearance? = nil,
        screen: String? = nil, step: String? = nil, whoopConnect: String? = nil
    ) {
        self.scenario = scenario
        self.language = language
        self.contentSize = contentSize
        self.appearance = appearance
        self.screen = screen
        self.step = step
        self.whoopConnect = whoopConnect
    }

    var arguments: [String] {
        var arguments = ["-DVUITest", scenario.rawValue]
        if let language { arguments += ["-AppleLanguages", "(" + language + ")"] }
        if let contentSize { arguments += ["-UIPreferredContentSizeCategoryName", contentSize] }
        if let appearance { arguments += ["-DVColorScheme", appearance.rawValue] }
        if let screen { arguments += ["-DVScreen", screen] }
        if let step { arguments += ["-DVStep", step] }
        if let whoopConnect { arguments += ["-DVWhoopConnect", whoopConnect] }
        if !extraArguments.contains(Self.figurePin[0]) { arguments += Self.figurePin }
        return arguments + extraArguments
    }
}
