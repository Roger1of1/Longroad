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
        /// Field Notebook 的首页场景（D-UI-10 第 22 条；app 里 DEBUG 的样例来源答读数）。
        case homeCalibrated
        case homeBodyAgeCalibrating
        case homeFirstRun
        /// The first run over a painted, unsettled picture (the sky painted, the road dashed; 24 November 2026).
        case homeFirstRunPainted
        /// After "Look around first" on the sample day (D-UI-25, 25 December 2026): the first run done, nobody asked for Health or for
        /// notifications, no night on record. Where the scene Home is drawn the sample is Home (`sampleHome()`).
        case homeLookingAround
        case homeAppleWatchOnly
        case homeSteepRain
        /// Home's Notes with their longest values (12,345 steps, "Slept 10 h 43 min", "Clear until 11:59 PM"; 9 November 2026).
        case homeLongValues
        /// Home on an old-timer's day with a week of recorded ages (the figure's daily age, phase 2, 11 November 2026): the
        /// older man with his cane.
        case homeOldTimer
        /// Home on a Go morning, early on: the figure near the top of the downhill (D-UI-24, 2 December 2026).
        case homeGoDownhill
        /// Home on a Care morning that is a grown-up's day: the grown-up walking on the middle of Care's uphill (D-UI-24,
        /// 5 December 2026).
        case homeCareUphill
        /// `homeCareUphill`'s morning with the grown-up seated where he walked, reading (5 December 2026).
        case homeCareUphillSeat
        /// A Go morning later on, the child seated on the downhill, reading (5 December 2026).
        case homeGoDownhillSeat
        /// `homeSteepRain`'s Recover morning with the child seated on the very steep slope, resting, tired in the rain
        /// (5 December 2026).
        case homeSteepRainSeat
        /// `homeOldTimer`'s day without its walk: nothing is asked for, and the person tells of the day (25 December 2026).
        case homeNoAdvice
    }

    /// Text sizes (`-UIPreferredContentSizeCategoryName`) the tests pin: the smallest, the default, the next one up (the size of Roger's
    /// iPhone, 9 November 2026), the two standard sizes above it (xxxLarge the largest, the last one with Home's pencil notes)
    /// and three of the five accessibility sizes, AX1, AX3 and AX5 (the largest; `UIContentSizeCategory`'s
    /// `accessibilityMedium`, `accessibilityExtraLarge` and `accessibilityExtraExtraExtraLarge`). Until 30 November 2026 the
    /// largest was named `accessibility3`, and the screenshot tour's "AX3" shots were taken at it: AX5.
    enum ContentSize {
        /// The smallest size (Settings' leftmost step; 30 November 2026, `NotebookFitTests`).
        static let extraSmall = "UICTContentSizeCategoryXS"
        static let large = "UICTContentSizeCategoryL"
        static let extraLarge = "UICTContentSizeCategoryXL"
        static let extraExtraLarge = "UICTContentSizeCategoryXXL"
        static let extraExtraExtraLarge = "UICTContentSizeCategoryXXXL"
        static let accessibility1 = "UICTContentSizeCategoryAccessibilityM"
        static let accessibility3 = "UICTContentSizeCategoryAccessibilityXL"
        static let accessibility5 = "UICTContentSizeCategoryAccessibilityXXXL"
    }

    /// The layout width of Roger's iPhone 17 Pro under Display Zoom (`-DVLayoutWidth`, DEBUG): his screenshots of TestFlight
    /// 1567.2 measure a 320-pt layout scaled up to the 402-pt screen.
    static let zoomedLayout: [String] = ["-DVLayoutWidth", "320"]

    /// The smallest phone's layout, 375 x 667 pt (the iPhone SE), in a box centred on the simulator's screen (`-DVLayoutWidth`
    /// with a height, DEBUG; outside review A-1 and A-6). The box has no safe-area insets.
    static let smallestPhoneLayout: [String] = ["-DVLayoutWidth", "375x667"]

    enum Appearance: String {
        case light
        case dark
    }

    var scenario: Scenario
    /// `en`、`zh-Hans`；nil = 跟随模拟器。
    var language: String?
    /// `UIContentSizeCategory` 的原始值，如 `UICTContentSizeCategoryAccessibilityXXXL`（AX5）；nil = 默认。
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
    /// The app's clock starts at a fixed local moment (`-DVClock`, DEBUG; 8 November 2026, UI review U9): a Thursday at 10:30, the
    /// in-app example's hour. Home's text read the Mac round's own time ("Clear until 2:44 PM", the 20:00 subtitle, the report
    /// chosen after midnight, the date), so two rounds of the same commit took different screenshots. The clock runs on from there
    /// at the device's pace. A test that passes its own `-DVClock` keeps it.
    static let clockPin: [String] = ["-DVClock", "2026-10-15T10:30:00"]
    /// The notebook's motion stands still (`-DVMotion off`, DEBUG; 10 November 2026, docs/specs/notebook-motion.md): ink is there
    /// complete, numbers show their value, cards and sheets are in place from their first frame and nothing blooms at launch,
    /// so a screenshot or an audit never catches a line half drawn or a number on its way. A test that passes its own
    /// `-DVMotion` keeps it.
    static let motionPin: [String] = ["-DVMotion", "off"]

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
        if !extraArguments.contains(Self.clockPin[0]) { arguments += Self.clockPin }
        if !extraArguments.contains(Self.motionPin[0]) { arguments += Self.motionPin }
        return arguments + extraArguments
    }
}
