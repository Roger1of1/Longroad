import Foundation

extension AppCoreConstants {

    // MARK: - 规格 10.6「app 屏」：底部两个入口

    public enum Links {
        /// 「去 WHOOP 看」：universal link，未装 WHOOP 则落网页（规格 10.6）。
        public static let whoop = "https://app.whoop.com"
        /// 「去健康看」（规格 10.6）。
        public static let health = "x-apple-health://"
        /// 本 app 的 URL scheme（`App/Info.plist` 的 `CFBundleURLTypes`；WHOOP OAuth 回调 `longroad://whoop/callback` 用同一个）。
        public static let appScheme = "longroad"
        /// 组件的唯一深链目标：app 屏（规格 10.6「全组件只放一个 `widgetURL`」）。与 `WidgetCoreConstants.sceneURLString` 同值，
        /// WidgetCoreTests 核对。
        public static let scene = "longroad://scene"
        /// Hosted privacy policy (GitHub Pages of the public repository `Roger1of1/longroad-privacy`, 23 October 2026; the page is
        /// `docs/privacy-site/index.html`, generated from `docs/privacy-policy.md`, the same text as `PrivacyPolicyContent`). The app's
        /// Privacy Policy page links to it at the bottom; App Store Connect uses the same URL.
        public static let privacyPolicy: String? = "https://roger1of1.github.io/longroad-privacy/"
        /// Terms of Use for the purchase screens (guideline 3.1.2: an auto-renewable subscription's purchase flow links to the terms
        /// and the privacy policy): Apple's standard licensed application end user license agreement, which applies when App Store
        /// Connect has no custom EULA (pricing baseline, 20 November 2026). App Store Connect's description or EULA field names the
        /// same link (`docs/release/app-store-submission.md`).
        public static let termsOfUse = "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
    }

    // MARK: - 规格 10.6「设置页」

    public enum Settings {
        /// App Group UserDefaults 里 `AppPreferences` 的键（主 app 写；组件读其中的「隐藏年龄行」，`WidgetCore.AgeLinePreference`，键在那边另写一份、由 WidgetCoreTests 核对相等）。
        public static let preferencesDefaultsKey = "app.preferences"
        /// The figure family drawn when the person has chosen none (`AppPreferences.figureFamily`): the illustrator's first figure,
        /// `FigureRig.FigureBodyCatalog.referenceFamily` (AppCore does not link FigureRig; `FigureFamilySeamTests` checks the two
        /// agree, with WidgetCore's copy).
        public static let defaultFigureFamily = "first"
        /// App Group UserDefaults 里「跳过自评」的记忆（`RatingPromptMemory`：会话号 → 记到何时），主 app 读写。
        public static let ratingPromptDismissalsKey = "app.ratingPromptDismissals"
        /// 裁定值，规格未给：设置页可填的睡眠 RHR 参照点范围（bpm）。与 `AgeParameters.Metric.SleepRHR.clampRange`（40–90）
        /// 同一生理可信范围——参照点落在观测截断之外没有意义。（2026-09-23）
        public static let sleepRHRReferenceRange: ClosedRange<Double> = 40...90
        /// 裁定值，规格未给：节奏表每一段可设的分钟范围。读段 10–90（规格 9.2 读段合格条件「未在开始 10 分钟内结束」，
        /// 90 分钟以上的读段已超出「久坐打断」的本意）；走动段 1–30。（2026-09-23）
        public static let readingMinutesRange: ClosedRange<Int> = 10...90
        public static let walkingMinutesRange: ClosedRange<Int> = 1...30
        /// 裁定值，规格未给：节奏表读段步进器的步长（分钟；走动段按 1 分钟）。规格 10.5 表与实验的读段都是 5 的倍数（25 / 30 / 40 / 50），
        /// 读段按 5 分钟调足够细，少点几下。（2026-10-07）
        public static let readingMinutesStep = 5
        /// 设置页登记 WHOOP 换设备日期时存的当地钟点（`HardwareChangeDay`，阶段 6 裁定 R-P6-15）：当地当天 12:00——与夜锚点
        ///（`cycleStart − 12 h` 所在的当地日）同一约定，当天凌晨入睡的那一夜仍归旧设备、当晚入睡的是新设备的第一夜
        ///（`ProfileSettings.whoopHardwareChanges` 的注释、承接清单第三节「硬件更换」）。
        public static let hardwareChangeLocalHour = 12
    }

    // MARK: - 调试页（仅 DEBUG 构建；实机验证第 0 项的工具）

    public enum Debug {
        /// 调试页列出的最近事件条数（任务要求「最近 20 条事件（含 degraded）」）。
        public static let recentEventCount = 20
    }
}
