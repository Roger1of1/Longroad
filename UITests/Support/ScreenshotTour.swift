import Foundation

/// 截图巡览的站点与组合（阶段 6 Task 13）：每一站 = 一种启动场景 + DEBUG 直达（`-DVScreen` / `-DVStep`）+ 必要时在 `tapRoot` 那一页上
/// 依次点几下（`taps`），落到锚点元素（屏级 `AccessibilityID`，或只在那一状态出现的元素）出现为止。附件命名 `<屏>_<语言>_<深浅>_<字号>`。
///
/// 缺省跑 en、zh-Hans × 浅色 × 默认字号（定了深浅的站如 `checkInDark` 按自己的深浅拍，定了字号的站如 `home-moreLong` 按自己的字号拍），另加 `alsoDark` 的站各一张英文深色（`darkExtras`）：
/// 296 launches, counted on 25 December 2026（125 stops in both languages, 19 in English only, 27 English dark extras；其中 9 站是公开版 `public-*`，6 站是 Beta 版 `beta-*`，5 站是「See an example」`example-*`，6 the Notebook's fit, `notebookFitStops`，15 the sample day's, `sampleStops`），收口脚本每次都跑、全部带回 `docs/ui-screenshots/`；`DV_SCREENSHOT_TOUR_ONLY` 只跑列出的站（`selectedStops`）；
/// 环境变量 `DV_SCREENSHOT_TOUR_FULL=1`（`xcodebuild` 前缀
/// `TEST_RUNNER_` 传进测试进程）跑全矩阵：en、zh-Hans、伪语言（en + `-NSDoubleLocalizedStrings YES`，每个字串加倍，查截断）× 浅、深 × 默认、AX5（the largest size; named "AX3" until 30 November 2026, `LaunchScenario.ContentSize`）。
enum ScreenshotTour {

    struct Stop {
        /// 附件名的第一段。
        let name: String
        let scenario: LaunchScenario.Scenario
        var screen: String?
        var step: String?
        /// `WhoopConnectMethod` 的原始值（`-DVWhoopConnect`，引导的一键登录画法）。
        var whoopConnect: String?
        /// 在 `tapRoot` 那一页上依次点的元素（每个先滑到可点）：设置的行、引导页脚的按钮、选地区一行。
        var taps: [String] = []
        /// 点行之前先等这一页出现（锚点，等不到就记 "did not open"，`captureStop`；`AppLaunch.reveal` 自己不等），再把每一行滑到可点。
        var tapRoot: String = AccessibilityID.Settings.screen
        /// 这一站打开了的标志（屏级标识符，或只在那一状态出现的元素，如 `oneTapButton`、`bodyAgeValue`）。
        let anchor: String
        /// 点完 `taps` 之后必须消失的标识（原地换画面的点、锚点在点之前就在时用：点没生效就记失败，不把点之前的画面存成点之后的）。
        var vanishes: String?
        /// After the taps (and `vanishes`), scroll until this element is hittable (`AppLaunch.reveal`), so the screenshot shows that
        /// part of a long page (the onboarding pages that hold two former pages since 23 October 2026). Waits for `tapRoot` first,
        /// as taps do.
        var reveal: String?
        /// 只按这一种深浅拍（nil = 跟组合走）。缺省巡览只有浅色，给了 `.dark` 的站在缺省巡览里按深色拍；全矩阵本来就有两种深浅，
        /// 这样的站不拍（同一屏跟组合走的那一站已按这种深浅拍过），不重复。
        var appearance: LaunchScenario.Appearance?
        /// Only at this text size (nil: the variant's). A stop pinned to a size is taken once per language and appearance, in the
        /// variants of the default size (the full matrix's AX5 variants would only repeat it).
        var size: Variant.Size?
        /// 另加的启动参数（如落点卡片换成负荷提醒的 `-DVLanding acute`）。
        var arguments: [String] = []
        /// 缺省的浅色两种语言之外，再拍一张英文深色（D-UI-10 第 21 条：首页、一个详情页与结束弹层的深色；全矩阵本来就有深色，不重复拍）。
        var alsoDark: Bool = false
        /// English only: a stop about the picture rather than the words (the light through the day, D-UI-17), so the Chinese
        /// launches would only repeat it. With `alsoDark` it is taken in English light and English dark.
        var englishOnly: Bool = false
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
            /// One step above the default: the text size of Roger's iPhone (9 November 2026).
            case xLarge = "xL"
            /// The largest standard size, the last one with Home's pencil notes.
            case xxxLarge = "xxxL"
            /// The middle accessibility size (30 November 2026; the Notebook's fit stops).
            case ax3 = "AX3"
            /// The largest size. Named `ax3` and "AX3" until 30 November 2026, though it was always this one.
            case ax5 = "AX5"

            /// `-UIPreferredContentSizeCategoryName`'s value (nil: the simulator's own, the default).
            var contentSize: String? {
                switch self {
                case .standard: nil
                case .xLarge: LaunchScenario.ContentSize.extraLarge
                case .xxxLarge: LaunchScenario.ContentSize.extraExtraExtraLarge
                case .ax3: LaunchScenario.ContentSize.accessibility3
                case .ax5: LaunchScenario.ContentSize.accessibility5
                }
            }
        }

        let language: Language
        let appearance: LaunchScenario.Appearance
        let size: Size

        /// `<语言>_<深浅>_<字号>`（深浅与字号是这一站实际拍的那一种）。
        func suffix(for stop: Stop) -> String {
            [language.rawValue, (stop.appearance ?? appearance).rawValue, (stop.size ?? size).rawValue].joined(separator: "_")
        }

        /// 这一组拍不拍这一站：定了深浅的站只在缺省巡览里拍（缺省只有浅色组）；全矩阵本来就有两种深浅，同一屏跟组合走的那一站已经拍到，不重复。
        /// A stop pinned to a text size is taken in the default-size variants only; an English-only stop is not taken in the other
        /// languages.
        func includes(_ stop: Stop) -> Bool {
            (stop.appearance == nil || !ScreenshotTour.runsFullMatrix) && (stop.size == nil || size == .standard)
                && (!stop.englishOnly || language == .en)
        }

        func scenario(for stop: Stop) -> LaunchScenario {
            var scenario = LaunchScenario(
                stop.scenario,
                language: language == .zhHans ? "zh-Hans" : "en",
                contentSize: (stop.size ?? size).contentSize,
                appearance: stop.appearance ?? appearance,
                screen: stop.screen,
                step: stop.step,
                whoopConnect: stop.whoopConnect
            )
            if language == .pseudo { scenario.extraArguments = ["-NSDoubleLocalizedStrings", "YES"] }
            scenario.extraArguments += stop.arguments
            return scenario
        }
    }

    /// 全矩阵开关（见类型注释）。
    static var runsFullMatrix: Bool {
        ProcessInfo.processInfo.environment["DV_SCREENSHOT_TOUR_FULL"] == "1"
    }

    /// 要跑的站：缺省全部；环境变量 `DV_SCREENSHOT_TOUR_ONLY=sessionEnd,settings`（逗号分隔的站名，`TEST_RUNNER_` 前缀传进来）只跑这几站——
    /// 配合全矩阵，几分钟拍到某几屏的深色、AX5 与伪语言截图（核对审计报的「大字号可能截断」）。认不出的站名不跑、也不报错。
    static var selectedStops: [Stop] {
        guard let only = ProcessInfo.processInfo.environment["DV_SCREENSHOT_TOUR_ONLY"], !only.isEmpty else { return stops }
        let names = Set(only.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
        return stops.filter { names.contains($0.name) }
    }

    /// 缺省（不跑全矩阵）时另拍的深色：`alsoDark` 的站各一张英文深色默认字号。
    static var darkExtras: [(stop: Stop, variant: Variant)] {
        guard !runsFullMatrix else { return [] }
        let dark = Variant(language: .en, appearance: .dark, size: .standard)
        return selectedStops.filter(\.alsoDark).map { (stop: $0, variant: dark) }
    }

    static var variants: [Variant] {
        guard runsFullMatrix else {
            return [Variant(language: .en, appearance: .light, size: .standard), Variant(language: .zhHans, appearance: .light, size: .standard)]
        }
        var variants: [Variant] = []
        for language in [Variant.Language.en, .zhHans, .pseudo] {
            for appearance in [LaunchScenario.Appearance.light, .dark] {
                for size in [Variant.Size.standard, .ax5] {
                    variants.append(Variant(language: language, appearance: appearance, size: size))
                }
            }
        }
        return variants
    }

    /// 场景屏（有快照 / 首跑 / 锁定 / 专注中 / 走动段自评 / 结束弹层读书与运动两种 / 落点卡片两种 / 打卡浅深两张）、Field Notebook 的首页各状态与四个详情页、
    /// 引导七页与几种状态（价值说明的三排、健康页的「About you」、Apple Watch 路、已连 WHOOP、一键登录、选地区）、付费墙、设置根与各子页（含选地区与删除确认两个弹层）、
    /// 方法页。结束弹层两站带 `-DVEndSheetSample`（样例会话的那一句与收着的「See the numbers」；真开真结束的那一场在 UI 测试里不到一分钟，两样都没有）。
    static let stops: [Stop] = sceneStops + homeStops + sceneHomeStops + sampleStops + skyStops + onboardingStops + [
        Stop(name: "paywall", scenario: .fresh, screen: "paywall", anchor: AccessibilityID.Paywall.sheet),
    ] + settingsStops + [
        Stop(name: "methods", scenario: .unlockedWithHistory, screen: "methods", anchor: AccessibilityID.Methods.screen),
        // § 10 记分卡（首页样例场景有一份记分卡：三条横条与结论）与紧跟的 § 11「身体年龄怎么算」（样稿 `p-meth2` 的 § 9、§ 10）。
        Stop(name: "methods-scorecard", scenario: .homeCalibrated, screen: "methodsScorecard", anchor: AccessibilityID.Methods.forecastScorecard),
        Stop(name: "experiment", scenario: .unlockedWithHistory, screen: "experiment", anchor: AccessibilityID.Methods.experimentStatus),
    ] + publicStops + betaStops + exampleStops

    /// "See an example" (31 October 2026), in the public build as App Review sees it: the ways in (the night-data page's footer,
    /// Home's first-run card, and under the lock card of a Home that never had a picture: the trial skipped in onboarding) and
    /// the example's Home on the calm day (light and dark) and on the steep, rainy day. `-DVScreen example` / `exampleRain` open
    /// it over Home at launch, as a tap on Home's link does.
    private static let exampleStops: [Stop] = [
        Stop(
            name: "example-onboardingLink", scenario: .fresh, screen: "onboarding", step: "whoop",
            anchor: AccessibilityID.Onboarding.exampleLink, arguments: LaunchScenario.publicBuildArguments
        ),
        Stop(
            name: "example-homeLink", scenario: .homeFirstRun, tapRoot: AccessibilityID.Scene.exampleLink,
            anchor: AccessibilityID.Scene.exampleLink, reveal: AccessibilityID.Scene.exampleLink,
            arguments: LaunchScenario.publicBuildArguments
        ),
        Stop(
            name: "example-lockedLink", scenario: .fresh, screen: "locked", tapRoot: AccessibilityID.Scene.exampleLink,
            anchor: AccessibilityID.Scene.exampleLink, reveal: AccessibilityID.Scene.exampleLink,
            arguments: LaunchScenario.publicBuildArguments
        ),
        Stop(
            name: "example-home", scenario: .homeFirstRun, screen: "example", anchor: AccessibilityID.Example.marker,
            arguments: LaunchScenario.publicBuildArguments, alsoDark: true
        ),
        Stop(
            name: "example-home-rain", scenario: .homeFirstRun, screen: "exampleRain", anchor: AccessibilityID.Example.marker,
            arguments: LaunchScenario.publicBuildArguments
        ),
    ]

    private static let sceneStops: [Stop] = [
        Stop(name: "scene", scenario: .unlockedWithHistory, anchor: AccessibilityID.Scene.canvas),
        Stop(name: "sceneFirstRun", scenario: .unlocked, anchor: AccessibilityID.Scene.canvas),
        Stop(name: "locked", scenario: .lockedExpired, anchor: AccessibilityID.Locked.overlay),
        Stop(name: "focus", scenario: .unlockedWithHistory, screen: "focus", anchor: AccessibilityID.Focus.panel),
        Stop(name: "segmentRating", scenario: .unlockedWithHistory, screen: "segmentRating", anchor: AccessibilityID.Focus.segmentRatingStrip),
        // 结束弹层另拍一张英文深色（D-UI-10 第 21 条：首页、一个详情页与结束弹层的深色在缺省巡览里就有）。
        Stop(
            name: "sessionEnd", scenario: .unlockedWithHistory, screen: "sessionEnd", anchor: AccessibilityID.Focus.endSheet,
            arguments: ["-DVEndSheetSample", "reading"], alsoDark: true
        ),
        Stop(
            name: "sessionEndExercise", scenario: .unlockedWithHistory, screen: "sessionEnd", anchor: AccessibilityID.Focus.endSheet,
            arguments: ["-DVEndSheetSample", "exercise"]
        ),
        Stop(name: "landing", scenario: .unlockedWithHistory, screen: "landing", anchor: AccessibilityID.Scene.landingCard),
        Stop(
            name: "landingAcute", scenario: .unlockedWithHistory, screen: "landing", anchor: AccessibilityID.Scene.landingCard,
            arguments: ["-DVLanding", "acute"]
        ),
        Stop(name: "checkIn", scenario: .unlockedWithHistory, screen: "checkIn", anchor: AccessibilityID.CheckIn.sheet),
        Stop(name: "checkInDark", scenario: .unlockedWithHistory, screen: "checkIn", anchor: AccessibilityID.CheckIn.sheet, appearance: .dark),
    ]

    /// Field Notebook 的首页（计划第 5 节第 2 步；批评第 6.1 节）：五个首页场景（DEBUG 样例来源答读数，D-UI-10 第 22 条）、身体年龄的早期估计
    ///（A10）、四个详情页（身体年龄页有数与校准中各一张）。首页与坡度页另拍深色（`alsoDark`）。
    /// Since D-UI-14 the public Home (anchor: the summary line, there once the readouts are read) and Home with Notes open
    /// (`home-more`, `-DVScreen homeMore`, light and dark) are separate stops; the early estimate's stop opens Notes the same way.
    /// Body age needs no tap since 25 December 2026 (D-UI-25), so its `…Shown` stops are gone: `home-more` and `detail-bodyAge`
    /// are what they were.
    private static let homeStops: [Stop] = [
        Stop(name: "home", scenario: .homeCalibrated, anchor: AccessibilityID.Scene.summary, alsoDark: true),
        Stop(name: "home-more", scenario: .homeCalibrated, screen: "homeMore", anchor: AccessibilityID.Scene.summary, alsoDark: true),
        Stop(name: "home-earlyEstimate", scenario: .homeBodyAgeCalibrating, screen: "homeMore", anchor: AccessibilityID.Scene.summary),
        Stop(name: "home-firstRun", scenario: .homeFirstRun, anchor: AccessibilityID.Scene.chromeLine),
        Stop(name: "home-appleWatchOnly", scenario: .homeAppleWatchOnly, anchor: AccessibilityID.Scene.chromeLine),
        Stop(name: "home-steepRain", scenario: .homeSteepRain, anchor: AccessibilityID.Scene.summary),
        // Go's downhill (2 December 2026, D-UI-24), early on a Go morning: the figure near the road's high left end.
        Stop(name: "home-goDownhill", scenario: .homeGoDownhill, anchor: AccessibilityID.Scene.summary, alsoDark: true),
        // Care's uphill (5 December 2026, D-UI-24) on a grown-up's day: the summary line reads "A grown-up's day · Uphill · …",
        // and the framed picture walks the grown-up up the slope.
        Stop(name: "home-careUphill", scenario: .homeCareUphill, anchor: AccessibilityID.Scene.summary),
        // Notes with their longest values (9 November 2026; Roger's iPhone squeezed "Slept 6 h 43 min" letter by letter and drew
        // "Your usual" and "Then cloudy" past their cards). `home-moreZoomed` is his phone's layout: 320 pt wide (Display Zoom,
        // `-DVLayoutWidth`) at one size above the default, light and dark (his phone is dark); `home-moreLong` the largest
        // standard size on the full width. Each card holds its text: the context under the value when it does not fit beside
        // the mark, the pencil note under the mark when it does not fit beside it.
        Stop(
            name: "home-moreZoomed", scenario: .homeLongValues, screen: "homeMore", anchor: AccessibilityID.Scene.summary,
            size: .xLarge, arguments: LaunchScenario.zoomedLayout, alsoDark: true
        ),
        Stop(
            name: "home-moreLong", scenario: .homeLongValues, screen: "homeMore", anchor: AccessibilityID.Scene.summary,
            size: .xxxLarge
        ),
        // The Notebook hub (product v3): every reading in one anatomy (Today; since D-UI-28 its name with the time it covers, its state
        // in words, one plain line and its piece of the picture), and the ledger of the last seven days (Last 7 days), light and dark.
        // The ledger on the old-timer's day (the calm day with seven recorded mornings, 21 November 2026): all four rows, the figure's
        // heads, recovery, sleep and steps, as a person sees them (the calm day has no heads to show).
        Stop(name: "notebook", scenario: .homeCalibrated, screen: "notebook", anchor: AccessibilityID.Notebook.card("slope"), alsoDark: true),
        Stop(name: "notebook-week", scenario: .homeOldTimer, screen: "notebookWeek", anchor: AccessibilityID.Notebook.week, alsoDark: true),
        // The foot of Today for somebody without one of the widgets: how to add it, unfolded (D-UI-25).
        Stop(
            name: "notebook-widget", scenario: .homeCalibrated, screen: "widgetOffer", taps: [AccessibilityID.Notebook.widgetCard],
            tapRoot: AccessibilityID.Notebook.sheet, anchor: AccessibilityID.Notebook.widgetSteps, reveal: AccessibilityID.Notebook.widgetSteps
        ),
        // The pages (D-UI-28, 25 December 2026) as they open: the picture close up, the answer, the blue box, "See the numbers" closed.
        // Recovery once more with it open, its chart in view, and on the steepest road; Energy on a morning whose night has not come in,
        // with nothing to go by but the person's own answer.
        Stop(name: "detail-slope", scenario: .homeCalibrated, screen: "detailSlope", anchor: AccessibilityID.Detail.page("slope"), alsoDark: true),
        Stop(
            name: "detail-slope-numbers", scenario: .homeCalibrated, screen: "detailSlope", taps: [AccessibilityID.Detail.numbers],
            tapRoot: AccessibilityID.Detail.page("slope"), anchor: AccessibilityID.Detail.slopeRangeGroup,
            reveal: AccessibilityID.Detail.slopeRangeGroup
        ),
        Stop(
            name: "detail-slope-steepRain", scenario: .homeSteepRain, screen: "detailSlope", anchor: AccessibilityID.Detail.page("slope"),
            englishOnly: true
        ),
        Stop(name: "detail-weather", scenario: .homeCalibrated, screen: "detailWeather", anchor: AccessibilityID.Detail.page("weather")),
        Stop(name: "detail-weather-asks", scenario: .homeAppleWatchOnly, screen: "detailWeather", anchor: AccessibilityID.Detail.checkIn),
        Stop(name: "detail-bodyAge", scenario: .homeCalibrated, screen: "detailBodyAge", anchor: AccessibilityID.Detail.bodyAgeValue),
        Stop(
            name: "detail-bodyAgeCalibrating", scenario: .homeBodyAgeCalibrating, screen: "detailBodyAge",
            anchor: AccessibilityID.Detail.bodyAgeValue
        ),
        Stop(name: "detail-road", scenario: .homeCalibrated, screen: "detailRoad", anchor: AccessibilityID.Detail.page("road")),
        Stop(name: "detail-firstRun", scenario: .homeFirstRun, screen: "detailSlope", anchor: AccessibilityID.Detail.page("slope")),
        // The figure's daily age (phase 2, 11 November 2026): Home on an old-timer's day (the summary line leads with it; DEBUG
        // the old level is the illustrator's older man with his cane) and the "You today" page with its seven nights, light and dark.
        Stop(name: "home-oldTimer", scenario: .homeOldTimer, anchor: AccessibilityID.Scene.summary, alsoDark: true),
        Stop(
            name: "detail-figureAge", scenario: .homeOldTimer, screen: "detailFigureAge", anchor: AccessibilityID.Detail.figureAgeWeek,
            alsoDark: true
        ),
    ] + notebookFitStops

    /// The Notebook's fit (30 November 2026; Roger, on Beta 2233.2: the "Last 7 days" tab and the "You, today" page ran off the
    /// right edge of his phone): both pages at xxxLarge and AX3 on the round's phone, and as his phone laid out Home on 9 November
    /// 2026 (`*Zoomed`: Display Zoom's 320-pt layout at xLarge, light and dark; the sheets follow `-DVLayoutWidth` since that day).
    /// `NotebookFitTests` checks the same pages' frames at seven sizes; these are for the eye.
    private static let notebookFitStops: [Stop] = [
        Stop(
            name: "notebook-week-xxxL", scenario: .homeOldTimer, screen: "notebookWeek", anchor: AccessibilityID.Notebook.week,
            size: .xxxLarge
        ),
        Stop(
            name: "notebook-week-AX3", scenario: .homeOldTimer, screen: "notebookWeek", anchor: AccessibilityID.Notebook.week,
            size: .ax3
        ),
        Stop(
            name: "notebook-weekZoomed", scenario: .homeOldTimer, screen: "notebookWeek", anchor: AccessibilityID.Notebook.week,
            size: .xLarge, arguments: LaunchScenario.zoomedLayout, alsoDark: true
        ),
        Stop(
            name: "detail-figureAge-xxxL", scenario: .homeOldTimer, screen: "detailFigureAge",
            anchor: AccessibilityID.Detail.figureAgeWeek, size: .xxxLarge
        ),
        Stop(
            name: "detail-figureAge-AX3", scenario: .homeOldTimer, screen: "detailFigureAge",
            anchor: AccessibilityID.Detail.figureAgeWeek, size: .ax3
        ),
        Stop(
            name: "detail-figureAgeZoomed", scenario: .homeOldTimer, screen: "detailFigureAge",
            anchor: AccessibilityID.Detail.figureAgeWeek, size: .xLarge, arguments: LaunchScenario.zoomedLayout, alsoDark: true
        ),
    ]

    /// The scene Home (product v3, 13 November 2026; `-DVHome scene`): the picture over the whole screen, without a word on an ordinary day
    /// since 26 December 2026 (D-UI-30), on the calm sample day, on a steep rainy one, on an old-timer's day, on a Go morning's downhill (since 2 December 2026, also
    /// on the smallest phone), on a Care morning's uphill with the grown-up walking (since 5 December 2026, held mid-stride),
    /// with the figure seated on each of those three slopes (since 5 December 2026, English only), and at 22:00 (the night's
    /// chalk ink and the moon), the first, the old-timer's, the downhill's and the night's in English light and dark. Since
    /// 1 December 2026 no notes stand on the picture
    /// (Roger: they covered the figure; D-UI-23). The anchor is the quick note's mark (`LaunchScenario.sceneSettledAnchor`), there only
    /// once a settled picture is in. The sheets of this Home follow: the quick note, Details with what left the picture, and the pages.
    /// The other tour stops keep the classic Home.
    private static let sceneHomeStops: [Stop] = [
        Stop(
            name: "home-scene", scenario: .homeCalibrated, anchor: LaunchScenario.sceneSettledAnchor,
            arguments: LaunchScenario.sceneHomeArguments, alsoDark: true
        ),
        Stop(
            name: "home-scene-steepRain", scenario: .homeSteepRain, anchor: LaunchScenario.sceneSettledAnchor,
            arguments: LaunchScenario.sceneHomeArguments
        ),
        Stop(
            name: "home-scene-oldTimer", scenario: .homeOldTimer, anchor: LaunchScenario.sceneSettledAnchor,
            arguments: LaunchScenario.sceneHomeArguments, alsoDark: true
        ),
        // The quick note on its slip, and Details as this Home opens it (D-UI-30): the date, Settings, the day's sentence over the tabs, the
        // focus timer at the end of Today; on the smallest phone with a sentence of two lines, and at the largest text size.
        Stop(
            name: "home-scene-quickNote", scenario: .homeCalibrated, screen: "checkIn", anchor: AccessibilityID.CheckIn.quickNote,
            arguments: LaunchScenario.sceneHomeArguments, alsoDark: true
        ),
        Stop(
            name: "home-scene-quickNote-largestText", scenario: .homeCalibrated, screen: "checkIn", anchor: AccessibilityID.CheckIn.quickNote,
            size: .ax5, arguments: LaunchScenario.sceneHomeArguments, englishOnly: true
        ),
        Stop(
            name: "home-scene-details", scenario: .homeCalibrated, screen: "notebook", anchor: AccessibilityID.Notebook.headline,
            arguments: LaunchScenario.sceneHomeArguments, alsoDark: true
        ),
        Stop(
            name: "home-scene-details-small", scenario: .homeOldTimer, screen: "notebook", anchor: AccessibilityID.Notebook.headline,
            arguments: LaunchScenario.sceneHomeArguments + LaunchScenario.smallestPhoneLayout
        ),
        Stop(
            name: "home-scene-details-largestText", scenario: .homeCalibrated, screen: "notebook", anchor: AccessibilityID.Notebook.headline,
            size: .ax5, arguments: LaunchScenario.sceneHomeArguments, englishOnly: true
        ),
        // The pages behind its picture (D-UI-30): one margin on both sides, the name and the close button in one row, no red rule; on the picture
        // and, on Body age, on paper with the number's week after the name. The classic Home's keep the notebook's margin (`detail-…`).
        Stop(
            name: "home-scene-recovery", scenario: .homeCalibrated, screen: "detailSlope", anchor: AccessibilityID.Detail.page("slope"),
            arguments: LaunchScenario.sceneHomeArguments, alsoDark: true
        ),
        Stop(
            name: "home-scene-recovery-small", scenario: .homeSteepRain, screen: "detailSlope", anchor: AccessibilityID.Detail.page("slope"),
            arguments: LaunchScenario.sceneHomeArguments + LaunchScenario.smallestPhoneLayout
        ),
        Stop(
            name: "home-scene-recovery-largestText", scenario: .homeCalibrated, screen: "detailSlope", anchor: AccessibilityID.Detail.page("slope"),
            size: .ax5, arguments: LaunchScenario.sceneHomeArguments, englishOnly: true
        ),
        Stop(
            name: "home-scene-energy", scenario: .homeCalibrated, screen: "detailWeather", anchor: AccessibilityID.Detail.page("weather"),
            arguments: LaunchScenario.sceneHomeArguments
        ),
        Stop(
            name: "home-scene-you", scenario: .homeOldTimer, screen: "detailFigureAge", anchor: AccessibilityID.Detail.figureAgeWeek,
            arguments: LaunchScenario.sceneHomeArguments, alsoDark: true
        ),
        Stop(
            name: "home-scene-bodyAge", scenario: .homeCalibrated, screen: "detailBodyAge", anchor: AccessibilityID.Detail.bodyAgeValue,
            arguments: LaunchScenario.sceneHomeArguments, alsoDark: true
        ),
        // Go's downhill (2 December 2026, D-UI-24): the figure near the road's high left end, on the standard phone and on the
        // smallest one, where the date comes nearest it.
        Stop(
            name: "home-scene-goDownhill", scenario: .homeGoDownhill, anchor: LaunchScenario.sceneSettledAnchor,
            arguments: LaunchScenario.sceneHomeArguments, alsoDark: true
        ),
        Stop(
            name: "home-scene-goDownhill-small", scenario: .homeGoDownhill, anchor: LaunchScenario.sceneSettledAnchor,
            arguments: LaunchScenario.sceneHomeArguments + LaunchScenario.smallestPhoneLayout
        ),
        // Care's uphill (5 December 2026, D-UI-24) with the grown-up walking on the middle of it, the tour's first of either.
        // Held at 0.3 s, frame 4 of his walk (`middle.walk`), its widest stride, where the tour's pin of 0 s would hold his shoes
        // side by side: the front shoe flat on the 11° line ahead of his ground point and the back toe on it behind, both well
        // inside the slope, so the picture shows how the drawn walk meets a rising road.
        Stop(
            name: "home-scene-careUphill", scenario: .homeCareUphill, anchor: LaunchScenario.sceneSettledAnchor,
            arguments: LaunchScenario.sceneHomeArguments + ["-DVFigureAt", "0.3"]
        ),
        // The figure seated on each slope (5 December 2026), in the seat `PostureMapper` gives that morning, at the seat clip's
        // first frame (the tour's pin), English only: where the seat, the feet and a hand meet the line does not depend on the
        // language. Each is named after its walking day, so the two pictures sort together: the grown-up reading on Care's
        // uphill where he walked above, the child reading on Go's downhill, the child resting on Recover's very steep slope,
        // tired in the rain.
        Stop(
            name: "home-scene-careUphillSeat", scenario: .homeCareUphillSeat, anchor: LaunchScenario.sceneSettledAnchor,
            arguments: LaunchScenario.sceneHomeArguments, englishOnly: true
        ),
        Stop(
            name: "home-scene-goDownhillSeat", scenario: .homeGoDownhillSeat, anchor: LaunchScenario.sceneSettledAnchor,
            arguments: LaunchScenario.sceneHomeArguments, englishOnly: true
        ),
        Stop(
            name: "home-scene-steepRainSeat", scenario: .homeSteepRainSeat, anchor: LaunchScenario.sceneSettledAnchor,
            arguments: LaunchScenario.sceneHomeArguments, englishOnly: true
        ),
        // A focus session (25 December 2026, D-UI-25): its words and "Remind me then" under the date, what runs over the foot card's
        // button, light and dark and on the smallest phone; and the sample walk, whose question is in the foot card.
        Stop(
            name: "home-scene-focus", scenario: .homeCalibrated, screen: "firstFocus", anchor: AccessibilityID.Focus.remindMe,
            arguments: LaunchScenario.sceneHomeArguments, alsoDark: true
        ),
        Stop(
            name: "home-scene-focus-small", scenario: .homeCalibrated, screen: "firstFocus", anchor: AccessibilityID.Focus.remindMe,
            arguments: LaunchScenario.sceneHomeArguments + LaunchScenario.smallestPhoneLayout, englishOnly: true
        ),
        Stop(
            name: "home-scene-walk", scenario: .homeCalibrated, screen: "segmentRating", anchor: AccessibilityID.Focus.segmentRatingStrip,
            arguments: LaunchScenario.sceneHomeArguments
        ),
        Stop(
            name: "home-scene-sky2200", scenario: .homeCalibrated, anchor: LaunchScenario.sceneSettledAnchor,
            arguments: LaunchScenario.sceneHomeArguments + ["-DVClock", "2026-10-15T22:00:00"], alsoDark: true, englishOnly: true
        ),
        // Outside review A-1 and A-6 (20 November 2026): dusk, when the ink turns zone by zone; the smallest phone's layout
        // (375 x 667); and the largest text size, where the text scrolls above the figure when it would reach it.
        Stop(
            name: "home-scene-sky1800", scenario: .homeCalibrated, anchor: LaunchScenario.sceneSettledAnchor,
            arguments: LaunchScenario.sceneHomeArguments + ["-DVClock", "2026-10-15T18:00:00"], alsoDark: true, englishOnly: true
        ),
        Stop(
            name: "home-scene-small", scenario: .homeSteepRain, anchor: LaunchScenario.sceneSettledAnchor,
            arguments: LaunchScenario.sceneHomeArguments + LaunchScenario.smallestPhoneLayout
        ),
        Stop(
            name: "home-scene-largestText", scenario: .homeCalibrated, anchor: LaunchScenario.sceneSettledAnchor, size: .ax5,
            arguments: LaunchScenario.sceneHomeArguments
        ),
        // Home as on a new phone (25 December 2026, D-UI-29): over the grabber the line that says what can be touched, by day, at night in
        // the ground's chalk, and on the smallest phone on the steepest road, where it comes nearest the road's line.
        Stop(
            name: "home-scene-hint", scenario: .homeCalibrated, anchor: LaunchScenario.sceneSettledAnchor,
            arguments: LaunchScenario.sceneHomeArguments + LaunchScenario.touchHintArguments, englishOnly: true
        ),
        Stop(
            name: "home-scene-hintNight", scenario: .homeCalibrated, anchor: LaunchScenario.sceneSettledAnchor,
            arguments: LaunchScenario.sceneHomeArguments + LaunchScenario.touchHintArguments + ["-DVClock", "2026-10-15T22:00:00"],
            englishOnly: true
        ),
        Stop(
            name: "home-scene-hint-small", scenario: .homeSteepRain, anchor: LaunchScenario.sceneSettledAnchor,
            arguments: LaunchScenario.sceneHomeArguments + LaunchScenario.touchHintArguments + LaunchScenario.smallestPhoneLayout
        ),
        Stop(
            // The first run in a build with WHOOP: the sample day with the history's thin rule under the sentence (until 25 December 2026
            // the notebook's paper with the first-run words; the rest of the sample day is `sampleStops`).
            name: "home-scene-firstRun", scenario: .homeFirstRun, anchor: AccessibilityID.Sample.status,
            arguments: LaunchScenario.sceneHomeArguments, alsoDark: true
        ),
        Stop(
            name: "home-scene-firstRun-small", scenario: .homeFirstRun, anchor: AccessibilityID.Sample.status,
            arguments: LaunchScenario.sceneHomeArguments + LaunchScenario.smallestPhoneLayout
        ),
        Stop(
            // The one time the person's own page stands before their first settled picture: a focus session (D-UI-25; until 25 December
            // 2026 this picture was all of `home-scene-firstRunPainted`). At night in the light appearance, the telling case for the
            // words' chalk: the sky painted, the road dashed.
            name: "home-scene-firstRunSession", scenario: .homeFirstRunPainted, screen: "focus", anchor: AccessibilityID.Focus.endButton,
            arguments: LaunchScenario.sceneHomeArguments + ["-DVClock", "2026-10-15T22:00:00"]
        ),
        Stop(
            name: "home-scene-largestTextNight", scenario: .homeCalibrated, anchor: LaunchScenario.sceneSettledAnchor, size: .ax5,
            arguments: LaunchScenario.sceneHomeArguments + ["-DVClock", "2026-10-15T22:00:00"], englishOnly: true
        ),
    ]

    /// The sample day (D-UI-25 and D-UI-29, 25 December 2026) as the build new people get draws it (`LaunchScenario.sampleHomeArguments`):
    /// the first screen of a fresh install with the line that says what can be touched, on the smallest phone and at the largest text size;
    /// the page before Apple's sheet; Home after "Look around first"; Home while the person's own day is on its way, with the longest
    /// sentence and with the link under it; what that link opens; Details over the sample; and "How it works" from Settings, as it opens and
    /// with two of its three days taken. The words over the picture are what to look at; the picture is the day's own at 10:30.
    private static let sampleStops: [Stop] = [
        Stop(
            name: "sample-first", scenario: .fresh, anchor: AccessibilityID.Sample.lookAround,
            arguments: LaunchScenario.sampleHomeArguments + LaunchScenario.touchHintArguments, alsoDark: true
        ),
        Stop(
            name: "sample-first-small", scenario: .fresh, anchor: AccessibilityID.Sample.lookAround,
            arguments: LaunchScenario.sampleHomeArguments + LaunchScenario.touchHintArguments + LaunchScenario.smallestPhoneLayout
        ),
        Stop(
            name: "sample-first-largestText", scenario: .fresh, anchor: AccessibilityID.Sample.lookAround, size: .ax5,
            arguments: LaunchScenario.sampleHomeArguments + LaunchScenario.touchHintArguments, englishOnly: true
        ),
        Stop(
            name: "sample-useMyData", scenario: .fresh, screen: "onboarding", step: "health", anchor: AccessibilityID.Onboarding.healthContinue,
            arguments: LaunchScenario.sampleHomeArguments, alsoDark: true
        ),
        Stop(
            name: "sample-looking", scenario: .homeLookingAround, anchor: AccessibilityID.Sample.useMyData,
            arguments: LaunchScenario.sampleHomeArguments, alsoDark: true
        ),
        Stop(
            name: "sample-looking-small", scenario: .homeLookingAround, anchor: AccessibilityID.Sample.useMyData,
            arguments: LaunchScenario.sampleHomeArguments + LaunchScenario.touchHintArguments + LaunchScenario.smallestPhoneLayout,
            englishOnly: true
        ),
        Stop(
            name: "sample-waiting", scenario: .homeFirstRun, anchor: AccessibilityID.Sample.status,
            arguments: LaunchScenario.sampleHomeArguments + ["-DVFirstPicture", "stale"], alsoDark: true
        ),
        Stop(
            name: "sample-waiting-small", scenario: .homeFirstRun, anchor: AccessibilityID.Sample.status,
            arguments: LaunchScenario.sampleHomeArguments + ["-DVFirstPicture", "stale"] + LaunchScenario.smallestPhoneLayout,
            englishOnly: true
        ),
        Stop(
            name: "sample-noNights", scenario: .homeFirstRun, anchor: AccessibilityID.Sample.needs,
            arguments: LaunchScenario.sampleHomeArguments + ["-DVFirstPicture", "none"]
        ),
        Stop(
            name: "sample-needs", scenario: .homeFirstRun, screen: "firstRunNeeds", anchor: AccessibilityID.Sample.checkHealth,
            arguments: LaunchScenario.sampleHomeArguments + ["-DVFirstPicture", "none"]
        ),
        Stop(
            name: "sample-details", scenario: .homeLookingAround, taps: [AccessibilityID.Scene.notebookButton],
            tapRoot: AccessibilityID.Sample.useMyData, anchor: AccessibilityID.Sample.detailsStamp,
            arguments: LaunchScenario.sampleHomeArguments, englishOnly: true
        ),
        Stop(
            name: "sample-howItWorks", scenario: .homeCalibrated, screen: "howItWorks", anchor: AccessibilityID.Sample.close,
            arguments: LaunchScenario.sampleHomeArguments
        ),
        Stop(
            name: "sample-howItWorks-usual", scenario: .homeCalibrated, screen: "howItWorks", taps: [AccessibilityID.Sample.choice("usual")],
            tapRoot: AccessibilityID.Sample.close, anchor: AccessibilityID.Sample.close, arguments: LaunchScenario.sampleHomeArguments,
            englishOnly: true
        ),
        Stop(
            name: "sample-howItWorks-wornOut", scenario: .homeCalibrated, screen: "howItWorks",
            taps: [AccessibilityID.Sample.choice("wornOut")], tapRoot: AccessibilityID.Sample.close, anchor: AccessibilityID.Sample.close,
            arguments: LaunchScenario.sampleHomeArguments
        ),
        Stop(
            name: "sample-howItWorks-wornOut-small", scenario: .homeCalibrated, screen: "howItWorks",
            taps: [AccessibilityID.Sample.choice("wornOut")], tapRoot: AccessibilityID.Sample.close, anchor: AccessibilityID.Sample.close,
            arguments: LaunchScenario.sampleHomeArguments + LaunchScenario.smallestPhoneLayout, englishOnly: true
        ),
    ]

    /// The picture's light through the day (D-UI-17, Roger, 9 November 2026: "按真实时间"): Home on the calm sample day (clear
    /// at the launch moment) with the app's clock at 09:00, 18:00 and 22:00 local, in English light and dark (six launches). The
    /// day's painting, the sunset and the night with its moon; the tour's other stops stand at 10:30 (`LaunchScenario.clockPin`).
    private static let skyStops: [Stop] = ["09:00", "18:00", "22:00"].map { time in
        Stop(
            name: "home-sky" + time.replacingOccurrences(of: ":", with: ""), scenario: .homeCalibrated,
            anchor: AccessibilityID.Scene.summary, arguments: ["-DVClock", "2026-10-15T" + time + ":00"], alsoDark: true,
            englishOnly: true
        )
    }

    /// 引导的七页（`OnboardingStep` without `profile`, which is a section of the Health page since 23 October 2026; `whoopWrites`
    /// 经 `-DVStep` 直达时照样显示；`onboarding-whoop` 是新装时开发者凭据的字段——正式版本来的连接方式）与 Field Notebook 引导的几种状态
    ///（D-UI-10 第 17 条）。
    private static let onboardingStops: [Stop] = onboardingSteps + onboardingStates + firstDayStops

    /// The first day (UI plan lane 3, 21 November 2026): the last page by the canned outlook (`-DVFirstPicture`, DEBUG): checking,
    /// reading the history today, read, read with the band already established, and a history without last night; then Home's
    /// first-run page with the read history. `onboarding-finale` above is the page without a history.
    private static let firstDayStops: [Stop] = [
        ("checking", "checking"), ("reading", "today"), ("done", "today"), ("own", "today"), ("stale", "tomorrow"),
        ("incomplete", "incomplete"),
    ].map { canned, form in
        Stop(
            name: "onboarding-finale-" + canned, scenario: .fresh, screen: "onboarding", step: "finale",
            anchor: AccessibilityID.Onboarding.finaleForm(form), arguments: ["-DVFirstPicture", canned]
        )
    } + [
        Stop(
            name: "detail-firstRun-history", scenario: .homeFirstRun, screen: "detailSlope", anchor: AccessibilityID.Detail.page("slope"),
            arguments: ["-DVFirstPicture", "done"]
        ),
    ]

    private static let onboardingSteps: [Stop] = ["tour", "whoop", "health", "whoopWrites", "notifications", "trial", "finale"].map {
        Stop(name: "onboarding-" + $0, scenario: .fresh, screen: "onboarding", step: $0, anchor: AccessibilityID.Onboarding.step($0))
    }

    private static let onboardingStates: [Stop] = [
        // 价值说明一页：两排（坡度、天空）since U-10 (21 November 2026; the three tour pages became one on 23 October 2026, these
        // were `onboarding-tour-sky` and `onboarding-tour-focus`). The page is one screen now; this stop is the same page, and the
        // smallest phone's layout (375 x 667) follows, where the picture gives way.
        Stop(
            name: "onboarding-tour-rows", scenario: .fresh, screen: "onboarding", step: "tour",
            tapRoot: AccessibilityID.Onboarding.step("tour"), anchor: AccessibilityID.Onboarding.tourPage("weather"),
            reveal: AccessibilityID.Onboarding.tourPage("weather")
        ),
        Stop(
            name: "onboarding-tour-small", scenario: .fresh, screen: "onboarding", step: "tour",
            anchor: AccessibilityID.Onboarding.tourPage("weather"), arguments: LaunchScenario.smallestPhoneLayout
        ),
        // 健康页的「About you」（the former profile page, now under the Health request）：Allow access（桩）之后，性别与出生年份读到了，
        // 滑到地区那一行。
        Stop(
            name: "onboarding-profile", scenario: .fresh, screen: "onboarding", step: "health",
            taps: [AccessibilityID.Onboarding.healthAllowButton], tapRoot: AccessibilityID.Onboarding.step("health"),
            anchor: AccessibilityID.Onboarding.step("profile"), vanishes: AccessibilityID.Onboarding.healthAllowButton,
            reveal: AccessibilityID.Settings.regionPicker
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
        // 「About you」上点地区：选地区的半高弹层（与设置同一个）。`-DVStep profile` opens the Health page that holds it.
        Stop(
            name: "onboarding-profile-region", scenario: .fresh, screen: "onboarding", step: "profile",
            taps: [AccessibilityID.Settings.regionPicker], tapRoot: AccessibilityID.Onboarding.step("profile"),
            anchor: AccessibilityID.Settings.regionSheet
        ),
    ]

    /// The public App Store build (Apple Watch only, no WHOOP; docs/plans/2026-10-22-public-release-apple-watch-only.md): the
    /// screens that differ from the internal build, run with `-DVPublicBuild` (`LaunchScenario.publicBuildArguments`).
    private static let publicStops: [Stop] = [
        Stop(
            name: "public-onboarding-night", scenario: .fresh, screen: "onboarding", step: "whoop",
            anchor: AccessibilityID.Onboarding.appleWatchExplainer, arguments: LaunchScenario.publicBuildArguments
        ),
        Stop(
            name: "public-onboarding-health", scenario: .fresh, screen: "onboarding", step: "health",
            anchor: AccessibilityID.Onboarding.step("health"), arguments: LaunchScenario.publicBuildArguments
        ),
        Stop(
            name: "public-home", scenario: .homeCalibrated, anchor: AccessibilityID.Scene.summary,
            arguments: LaunchScenario.publicBuildArguments
        ),
        Stop(
            name: "public-settings", scenario: .unlockedWithHistory, screen: "settings", anchor: AccessibilityID.Settings.screen,
            arguments: LaunchScenario.publicBuildArguments
        ),
        Stop(
            name: "public-settings-profile", scenario: .unlockedWithHistory, screen: "profile", anchor: AccessibilityID.Settings.profileScreen,
            arguments: LaunchScenario.publicBuildArguments
        ),
        Stop(
            name: "public-settings-appleHealth", scenario: .unlockedWithHistory, screen: "appleHealth",
            anchor: AccessibilityID.Settings.healthScreen, arguments: LaunchScenario.publicBuildArguments
        ),
        Stop(
            name: "public-settings-data", scenario: .unlockedWithHistory, screen: "dataPage", anchor: AccessibilityID.Settings.dataScreen,
            arguments: LaunchScenario.publicBuildArguments
        ),
        Stop(
            name: "public-settings-deleteAll", scenario: .unlockedWithHistory, screen: "deleteAll",
            anchor: AccessibilityID.Settings.deleteAllSheet, arguments: LaunchScenario.publicBuildArguments
        ),
        Stop(
            name: "public-methods", scenario: .unlockedWithHistory, screen: "methods", anchor: AccessibilityID.Methods.screen,
            arguments: LaunchScenario.publicBuildArguments
        ),
    ]

    /// The Beta build (public and purchase-free; decision of 27 October 2026): Home, Settings, the data page, the delete-all sheet and
    /// onboarding without any purchase surface, run with `-DVPublicBuild` and `-DVFreeBuild` (`LaunchScenario.betaBuildArguments`).
    /// `beta-home-expired` is the expired-trial scenario, unlocked in this build; `beta-onboarding-trial` asks for the trial step and
    /// lands on the finale.
    private static let betaStops: [Stop] = [
        Stop(
            name: "beta-home", scenario: .homeCalibrated, anchor: AccessibilityID.Scene.summary,
            arguments: LaunchScenario.betaBuildArguments
        ),
        Stop(
            name: "beta-home-expired", scenario: .lockedExpired, anchor: AccessibilityID.Scene.startFocusButton,
            arguments: LaunchScenario.betaBuildArguments
        ),
        Stop(
            name: "beta-settings", scenario: .unlockedWithHistory, screen: "settings", anchor: AccessibilityID.Settings.screen,
            arguments: LaunchScenario.betaBuildArguments
        ),
        Stop(
            name: "beta-settings-data", scenario: .unlockedWithHistory, screen: "dataPage", tapRoot: AccessibilityID.Settings.dataScreen,
            anchor: AccessibilityID.Settings.dataScreen, reveal: AccessibilityID.Settings.deleteAllButton,
            arguments: LaunchScenario.betaBuildArguments
        ),
        Stop(
            name: "beta-settings-deleteAll", scenario: .unlockedWithHistory, screen: "deleteAll",
            anchor: AccessibilityID.Settings.deleteAllSheet, arguments: LaunchScenario.betaBuildArguments
        ),
        Stop(
            name: "beta-onboarding-trial", scenario: .fresh, screen: "onboarding", step: "trial",
            anchor: AccessibilityID.Onboarding.step("finale"), arguments: LaunchScenario.betaBuildArguments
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
        // The VO2 calibration and resting-heart-rate reference pages under "You", and the backup's passphrase sheet: never opened
        // by a test or the tour before 8 November 2026 (UI review U8).
        Stop(
            name: "settings-vo2", scenario: .unlockedWithHistory, screen: "profile", taps: [AccessibilityID.Settings.vo2Page],
            tapRoot: AccessibilityID.Settings.profileScreen, anchor: AccessibilityID.Settings.vo2Screen
        ),
        Stop(
            name: "settings-rhr", scenario: .unlockedWithHistory, screen: "profile", taps: [AccessibilityID.Settings.rhrPage],
            tapRoot: AccessibilityID.Settings.profileScreen, anchor: AccessibilityID.Settings.rhrScreen
        ),
        Stop(
            name: "settings-passphrase", scenario: .unlockedWithHistory, screen: "dataPage", taps: [AccessibilityID.Settings.exportButton],
            tapRoot: AccessibilityID.Settings.dataScreen, anchor: AccessibilityID.Settings.passphraseClose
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
