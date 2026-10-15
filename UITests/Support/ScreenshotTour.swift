import Foundation

/// 截图巡览的站点与组合（阶段 6 Task 13）：每一站 = 一种启动场景 + DEBUG 直达（`-DVScreen` / `-DVStep`）+ 必要时从设置根点进子页，
/// 落到锚点元素（屏级 `AccessibilityID`）出现为止。附件命名 `<屏>_<语言>_<深浅>_<字号>`。
///
/// 缺省只跑 en、zh-Hans × 浅色 × 默认字号（收口脚本每次都跑，几分钟）；`DV_SCREENSHOT_TOUR_ONLY` 只跑列出的站（`selectedStops`）；
/// 环境变量 `DV_SCREENSHOT_TOUR_FULL=1`（`xcodebuild` 前缀
/// `TEST_RUNNER_` 传进测试进程）跑全矩阵：en、zh-Hans、伪语言（en + `-NSDoubleLocalizedStrings YES`，每个字串加倍，查截断）× 浅、深 × 默认、AX3。
enum ScreenshotTour {

    struct Stop {
        /// 附件名的第一段。
        let name: String
        let scenario: LaunchScenario.Scenario
        var screen: String?
        var step: String?
        /// `WhoopConnectMethod` 的原始值（`-DVWhoopConnect`，引导的一键登录画法）。
        var whoopConnect: String?
        /// 设置根上依次点开的行（每个先滑到可点）。
        var taps: [String] = []
        /// 点行之前先等它出现：表单的行是懒加载的，屏外的行要滑过去才进无障碍树，不能干等行本身。
        var tapRoot: String = AccessibilityID.Settings.screen
        /// 这一站打开了的标志（屏级标识符）。
        let anchor: String
    }

    struct Variant {
        enum Language: String {
            case en
            case zhHans = "zh-Hans"
            /// 双倍长度伪语言：英文目录值各自重复一遍（系统的 `NSDoubleLocalizedStrings`）。
            case pseudo
        }

        enum Size: String {
            case standard = "default"
            case ax3 = "AX3"
        }

        let language: Language
        let appearance: LaunchScenario.Appearance
        let size: Size

        /// `<语言>_<深浅>_<字号>`。
        var suffix: String { [language.rawValue, appearance.rawValue, size.rawValue].joined(separator: "_") }

        func scenario(for stop: Stop) -> LaunchScenario {
            var scenario = LaunchScenario(
                stop.scenario,
                language: language == .zhHans ? "zh-Hans" : "en",
                contentSize: size == .ax3 ? "UICTContentSizeCategoryAccessibilityXXXL" : nil,
                appearance: appearance,
                screen: stop.screen,
                step: stop.step,
                whoopConnect: stop.whoopConnect
            )
            if language == .pseudo { scenario.extraArguments = ["-NSDoubleLocalizedStrings", "YES"] }
            return scenario
        }
    }

    /// 全矩阵开关（见类型注释）。
    static var runsFullMatrix: Bool {
        ProcessInfo.processInfo.environment["DV_SCREENSHOT_TOUR_FULL"] == "1"
    }

    /// 要跑的站：缺省全部；环境变量 `DV_SCREENSHOT_TOUR_ONLY=sessionEnd,settings`（逗号分隔的站名，`TEST_RUNNER_` 前缀传进来）只跑这几站——
    /// 配合全矩阵，几分钟拍到某几屏的深色、AX3 与伪语言截图（核对审计报的「大字号可能截断」）。认不出的站名不跑、也不报错。
    static var selectedStops: [Stop] {
        guard let only = ProcessInfo.processInfo.environment["DV_SCREENSHOT_TOUR_ONLY"], !only.isEmpty else { return stops }
        let names = Set(only.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
        return stops.filter { names.contains($0.name) }
    }

    static var variants: [Variant] {
        guard runsFullMatrix else {
            return [Variant(language: .en, appearance: .light, size: .standard), Variant(language: .zhHans, appearance: .light, size: .standard)]
        }
        var variants: [Variant] = []
        for language in [Variant.Language.en, .zhHans, .pseudo] {
            for appearance in [LaunchScenario.Appearance.light, .dark] {
                for size in [Variant.Size.standard, .ax3] {
                    variants.append(Variant(language: language, appearance: appearance, size: size))
                }
            }
        }
        return variants
    }

    /// 场景屏（有快照 / 首跑 / 锁定 / 专注中 / 走动段自评 / 结束弹层 / 落点卡片 / 「我的感觉」）、引导八步与几种状态（价值说明第 2、3 页、
    /// Apple Watch 路、已连 WHOOP、一键登录、选地区）、付费墙、设置根与各子页（含选地区与删除确认两个弹层）、方法页。
    static let stops: [Stop] = sceneStops + onboardingStops + [
        Stop(name: "paywall", scenario: .fresh, screen: "paywall", anchor: AccessibilityID.Paywall.sheet),
    ] + settingsStops + [
        Stop(name: "methods", scenario: .unlockedWithHistory, screen: "methods", anchor: AccessibilityID.Methods.screen),
        // § 9 记分卡（首页样例场景有一份记分卡：三条横条与结论）与紧跟的 § 10「身体年龄怎么算」（样稿 `p-meth2`）。
        Stop(name: "methods-scorecard", scenario: .homeCalibrated, screen: "methodsScorecard", anchor: AccessibilityID.Methods.forecastScorecard),
        Stop(name: "experiment", scenario: .unlockedWithHistory, screen: "experiment", anchor: AccessibilityID.Methods.experimentStatus),
    ]

    private static let sceneStops: [Stop] = [
        Stop(name: "scene", scenario: .unlockedWithHistory, anchor: AccessibilityID.Scene.canvas),
        Stop(name: "sceneFirstRun", scenario: .unlocked, anchor: AccessibilityID.Scene.canvas),
        Stop(name: "locked", scenario: .lockedExpired, anchor: AccessibilityID.Locked.overlay),
        Stop(name: "focus", scenario: .unlockedWithHistory, screen: "focus", anchor: AccessibilityID.Focus.panel),
        Stop(name: "segmentRating", scenario: .unlockedWithHistory, screen: "segmentRating", anchor: AccessibilityID.Focus.segmentRatingStrip),
        Stop(name: "sessionEnd", scenario: .unlockedWithHistory, screen: "sessionEnd", anchor: AccessibilityID.Focus.endSheet),
        Stop(name: "landing", scenario: .unlockedWithHistory, screen: "landing", anchor: AccessibilityID.Scene.landingCard),
        Stop(name: "checkIn", scenario: .unlockedWithHistory, screen: "checkIn", anchor: AccessibilityID.CheckIn.sheet),
    ]

    /// `OnboardingStep` 的八步（`whoopWrites` 经 `-DVStep` 直达时照样显示；`onboarding-whoop` 是新装时开发者凭据的字段——正式版本来的
    /// 连接方式）与 Field Notebook 引导的几种状态（D-UI-10 第 17 条）。
    private static let onboardingStops: [Stop] = onboardingSteps + onboardingStates

    private static let onboardingSteps: [Stop] = ["tour", "whoop", "health", "profile", "whoopWrites", "notifications", "trial", "finale"].map {
        Stop(name: "onboarding-" + $0, scenario: .fresh, screen: "onboarding", step: $0, anchor: AccessibilityID.Onboarding.step($0))
    }

    private static let onboardingStates: [Stop] = [
        // 价值说明的第 2、3 页（天空、读 → 走）：从第 1 页点 Continue 翻过去。三页共用容器 step("tour")，所以按每页那排小格的标识认页
        //（没翻到就等不到，不会把第 1 页存成天空或专注）。
        Stop(
            name: "onboarding-tour-sky", scenario: .fresh, screen: "onboarding", step: "tour",
            taps: [AccessibilityID.Onboarding.primaryButton], tapRoot: AccessibilityID.Onboarding.step("tour"),
            anchor: AccessibilityID.Onboarding.tourPage("weather")
        ),
        Stop(
            name: "onboarding-tour-focus", scenario: .fresh, screen: "onboarding", step: "tour",
            taps: [AccessibilityID.Onboarding.primaryButton, AccessibilityID.Onboarding.primaryButton],
            tapRoot: AccessibilityID.Onboarding.step("tour"), anchor: AccessibilityID.Onboarding.tourPage("focus")
        ),
        // 夜间数据换成 Apple Watch 路（同一页、页码不变）。
        Stop(
            name: "onboarding-whoop-appleWatch", scenario: .fresh, screen: "onboarding", step: "whoop",
            taps: [AccessibilityID.Onboarding.useAppleWatchButton], tapRoot: AccessibilityID.Onboarding.step("whoop"),
            anchor: AccessibilityID.Onboarding.appleWatchExplainer
        ),
        // 已连 WHOOP（引导完成过的场景强制回到引导）：钢笔蓝的勾与「connected」、页脚 Continue。WHOOP 路上 Continue 只在连上之后出现
        //（没连时页脚是连接或一键登录按钮），所以等它而不是等整页的容器。
        Stop(
            name: "onboarding-whoop-connected", scenario: .unlocked, screen: "onboarding", step: "whoop",
            anchor: AccessibilityID.Onboarding.primaryButton
        ),
        // 将来的一键登录：「Sign in with WHOOP」墨色按钮、不放 WHOOP 标志（A7）。
        Stop(
            name: "onboarding-whoop-oneTap", scenario: .fresh, screen: "onboarding", step: "whoop", whoopConnect: "oneTap",
            anchor: AccessibilityID.Onboarding.oneTapButton
        ),
        // 「About you」上点地区：选地区的半高弹层（与设置同一个）。
        Stop(
            name: "onboarding-profile-region", scenario: .fresh, screen: "onboarding", step: "profile",
            taps: [AccessibilityID.Settings.regionPicker], tapRoot: AccessibilityID.Onboarding.step("profile"),
            anchor: AccessibilityID.Settings.regionSheet
        ),
    ]

    private static let settingsStops: [Stop] = [
        Stop(name: "settings", scenario: .unlockedWithHistory, screen: "settings", anchor: AccessibilityID.Settings.screen),
        Stop(name: "settings-purchase", scenario: .fresh, screen: "purchase", anchor: AccessibilityID.Paywall.purchaseSection),
        Stop(
            name: "settings-whoop", scenario: .unlockedWithHistory, screen: "settings",
            taps: [AccessibilityID.Settings.whoopPage], anchor: AccessibilityID.Settings.whoopScreen
        ),
        Stop(
            name: "settings-profile", scenario: .unlockedWithHistory, screen: "settings",
            taps: [AccessibilityID.Settings.profilePage], anchor: AccessibilityID.Settings.profileScreen
        ),
        // 「You」页上点地区：选地区的半高弹层（Field Notebook，引导的档案一步同一个弹层）。
        Stop(
            name: "settings-region", scenario: .unlockedWithHistory, screen: "profile", taps: [AccessibilityID.Settings.regionPicker],
            tapRoot: AccessibilityID.Settings.profileScreen, anchor: AccessibilityID.Settings.regionSheet
        ),
        Stop(name: "settings-appleHealth", scenario: .unlockedWithHistory, screen: "appleHealth", anchor: AccessibilityID.Settings.healthScreen),
        Stop(
            name: "settings-hardwareChanges", scenario: .unlockedWithHistory, screen: "hardwareChanges",
            anchor: AccessibilityID.Settings.hardwareChangesScreen
        ),
        // 首页样例场景：画面有今天的坡，走动节奏表圈出今天那一档（「today」，`WalkRhythmToday`）。
        Stop(
            name: "settings-rhythm", scenario: .homeCalibrated, screen: "settings",
            taps: [AccessibilityID.Settings.rhythmTable], anchor: AccessibilityID.Settings.rhythmScreen
        ),
        Stop(
            name: "settings-alertLayers", scenario: .unlockedWithHistory, screen: "alertLayers",
            anchor: AccessibilityID.Settings.alertLayersScreen
        ),
        Stop(
            name: "settings-data", scenario: .unlockedWithHistory, screen: "settings",
            taps: [AccessibilityID.Settings.dataPage], anchor: AccessibilityID.Settings.dataScreen
        ),
        Stop(
            name: "settings-diagnostics", scenario: .unlockedWithHistory, screen: "diagnostics",
            anchor: AccessibilityID.Settings.diagnosticsPreview
        ),
        // 删除全部数据的确认弹层（锈红只在这里与数据页那一行，A5）。
        Stop(name: "settings-deleteAll", scenario: .unlockedWithHistory, screen: "deleteAll", anchor: AccessibilityID.Settings.deleteAllSheet),
        Stop(
            name: "settings-privacyPolicy", scenario: .unlockedWithHistory, screen: "settings",
            taps: [AccessibilityID.Settings.privacyPolicy], anchor: AccessibilityID.Settings.privacyPolicyScreen
        ),
    ]
}
