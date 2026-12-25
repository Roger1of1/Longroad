import FocusSession
import Foundation

/// 设置页里与引擎无关的偏好（规格 10.6「设置页」；阶段 3 计划 Task 15）。存 App Group 的 UserDefaults，主 app 写。
///
/// 与 `Ingestion.ProfileSettings` 的分工：那边是引擎的输入（训练者、寿命表地区、VO2 校准、RHR 参照），改了要重建引擎服务；
/// 这边只影响屏上的交互与会话节奏，改了立即生效、不碰引擎。
///
/// 解码对缺键宽容（`decodeIfPresent` + 默认值）：以后加字段，旧版本存的 JSON 照样解得开，不会因为一个新开关把全部偏好清回默认。
public struct AppPreferences: Sendable, Equatable, Codable {
    /// 隐藏点小人的年龄行（规格 10.2「设置里可隐藏」）。widget 的年龄行 intent（Task 14）可读同一个键。
    public var hidesAgeLine: Bool
    /// 会话结束的一到五自评（规格 10.5「默认开、可在设置关」）。
    public var selfRatingEnabled: Bool
    /// 急性预警交给 WHOOP，本 app 只看长期（规格 7.1「与 WHOOP Health Monitor 去重」）。阶段 4 Task 12 起 `NotificationCoordinator`
    /// 每次决定前读它（`NotificationGuards.acuteDeferredToWhoop`）：开着就不推急性红色。
    public var defersAcuteAlertsToWhoop: Bool
    /// 走动节奏表的覆盖（规格 10.5）。
    public var rhythmOverrides: RhythmOverrides
    /// 首次启动引导走完了（规格 10.7）。
    public var onboardingCompleted: Bool
    /// 本人对通知授权做过的选择（引导第五步或设置页）；nil = 没有记录。决定引导结束后是否补申请（`NotificationConsent`）。
    public var notificationChoice: NotificationChoice?
    /// 规格 9.2 个人随机化实验（读书专注的走动长短 × 间隔）开着。默认开（规格 9.2 前 12 个月固定 p = 0.5）；关掉后会话用
    /// 节奏表 / 覆盖值，实验单元照样落库、记 `SkipReason.disabled`（规格 13 每个读段一条）。阶段 4 Task 8 新增，旧 JSON 缺键为 true。
    public var experimentEnabled: Bool
    /// 关闭身体年龄（阶段 7 Task 7，裁定 R-P7-33；用户需求 P2-10、Bonner 2022：年龄框架会带来负面情绪）：年龄行隐藏（隐含 `hidesAgeLine`）、
    /// 体型锁持平且不画年龄的线稿（`SettlementFacts.bodyAgeOptOut`）、日报 / 周报 / 导出不含身体年龄（T19、T24 读它）。年龄照常在后台算，
    /// 再打开时历史都在。旧 JSON 缺键为 false。
    public var bodyAgeOptOut: Bool
    /// The figure's family: the look the person's figure is painted in (the daily age's phase 2, 11 November 2026;
    /// `FigureRig.FigureBodyCatalog`'s families, the figure's age picking the age within it). **The one seam a picker will write**:
    /// only one family is painted (`AppCoreConstants.Settings.defaultFigureFamily`, the illustrator's first figure), so there is no
    /// picker yet; onboarding or Settings set this when there is a choice. The app's picture and the widgets read it (the widget from
    /// the same JSON, `WidgetCore.FigureFamilyPreference`). Encoded only when it is not the default, so the stored JSON of everyone
    /// today is unchanged; older JSON without it reads the default. A restore takes it from the backup.
    public var figureFamily: String
    /// Focus has been taught (UI plan lane 3, U-10; 21 November 2026): a session's first walk segment has begun once, so the
    /// session entry no longer shows its first-use lines (`FocusFirstUse`). Device-local like `onboardingCompleted` (a restore
    /// keeps this device's). Encoded only when true, so the stored JSON of everyone who has not reached a walk yet, and of every
    /// version before it, is unchanged; older JSON without it reads false.
    public var focusIntroduced: Bool
    /// What the person said about Apple Health on the sample day's page (D-UI-25, 25 December 2026): `HealthConsent` decides by it
    /// whether Health is asked for and read. nil = no record, today's behaviour. Device-local like `onboardingCompleted` and
    /// `notificationChoice` (a restore keeps this device's). Encoded only when set, so the stored JSON of everyone who began with an
    /// earlier version is unchanged.
    public var healthChoice: HealthChoice?

    public init(
        hidesAgeLine: Bool = false,
        selfRatingEnabled: Bool = true,
        defersAcuteAlertsToWhoop: Bool = false,
        rhythmOverrides: RhythmOverrides = RhythmOverrides(),
        onboardingCompleted: Bool = false,
        notificationChoice: NotificationChoice? = nil,
        experimentEnabled: Bool = true,
        bodyAgeOptOut: Bool = false,
        figureFamily: String = AppCoreConstants.Settings.defaultFigureFamily,
        focusIntroduced: Bool = false,
        healthChoice: HealthChoice? = nil
    ) {
        self.hidesAgeLine = hidesAgeLine
        self.selfRatingEnabled = selfRatingEnabled
        self.defersAcuteAlertsToWhoop = defersAcuteAlertsToWhoop
        self.rhythmOverrides = rhythmOverrides
        self.onboardingCompleted = onboardingCompleted
        self.notificationChoice = notificationChoice
        self.experimentEnabled = experimentEnabled
        self.bodyAgeOptOut = bodyAgeOptOut
        self.figureFamily = figureFamily.isEmpty ? AppCoreConstants.Settings.defaultFigureFamily : figureFamily
        self.focusIntroduced = focusIntroduced
        self.healthChoice = healthChoice
    }

    private enum CodingKeys: String, CodingKey {
        case hidesAgeLine, selfRatingEnabled, defersAcuteAlertsToWhoop, rhythmOverrides, onboardingCompleted, notificationChoice
        case experimentEnabled, bodyAgeOptOut, figureFamily, focusIntroduced, healthChoice
    }

    public init(from decoder: any Decoder) throws {
        let defaults = AppPreferences()
        let container = try decoder.container(keyedBy: CodingKeys.self)
        hidesAgeLine = try container.decodeIfPresent(Bool.self, forKey: .hidesAgeLine) ?? defaults.hidesAgeLine
        selfRatingEnabled = try container.decodeIfPresent(Bool.self, forKey: .selfRatingEnabled) ?? defaults.selfRatingEnabled
        defersAcuteAlertsToWhoop = try container.decodeIfPresent(Bool.self, forKey: .defersAcuteAlertsToWhoop)
            ?? defaults.defersAcuteAlertsToWhoop
        rhythmOverrides = try container.decodeIfPresent(RhythmOverrides.self, forKey: .rhythmOverrides) ?? defaults.rhythmOverrides
        onboardingCompleted = try container.decodeIfPresent(Bool.self, forKey: .onboardingCompleted) ?? defaults.onboardingCompleted
        // 解不开的值（以后加了新的选择、旧版本读到）按没有记录，不让整份偏好退回默认。
        notificationChoice = (try? container.decodeIfPresent(NotificationChoice.self, forKey: .notificationChoice)) ?? nil
        experimentEnabled = try container.decodeIfPresent(Bool.self, forKey: .experimentEnabled) ?? defaults.experimentEnabled
        bodyAgeOptOut = try container.decodeIfPresent(Bool.self, forKey: .bodyAgeOptOut) ?? defaults.bodyAgeOptOut
        let family = (try? container.decodeIfPresent(String.self, forKey: .figureFamily)) ?? nil
        figureFamily = family.flatMap { $0.isEmpty ? nil : $0 } ?? defaults.figureFamily
        focusIntroduced = (try? container.decodeIfPresent(Bool.self, forKey: .focusIntroduced)) ?? defaults.focusIntroduced
        // A value this version does not know reads as no record, as with `notificationChoice`.
        healthChoice = (try? container.decodeIfPresent(HealthChoice.self, forKey: .healthChoice)) ?? nil
    }

    /// The synthesized encoding's keys, but `figureFamily` only when it is not the default, `focusIntroduced` only when true and
    /// `healthChoice` only when set (their docs).
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(hidesAgeLine, forKey: .hidesAgeLine)
        try container.encode(selfRatingEnabled, forKey: .selfRatingEnabled)
        try container.encode(defersAcuteAlertsToWhoop, forKey: .defersAcuteAlertsToWhoop)
        try container.encode(rhythmOverrides, forKey: .rhythmOverrides)
        try container.encode(onboardingCompleted, forKey: .onboardingCompleted)
        try container.encodeIfPresent(notificationChoice, forKey: .notificationChoice)
        try container.encode(experimentEnabled, forKey: .experimentEnabled)
        try container.encode(bodyAgeOptOut, forKey: .bodyAgeOptOut)
        if figureFamily != AppCoreConstants.Settings.defaultFigureFamily {
            try container.encode(figureFamily, forKey: .figureFamily)
        }
        if focusIntroduced {
            try container.encode(focusIntroduced, forKey: .focusIntroduced)
        }
        try container.encodeIfPresent(healthChoice, forKey: .healthChoice)
    }

    /// 没存过、或存的内容解不开 → 默认值（与 `ProfileSettings.load` 同一取舍：解不开不是用户能修的错）。
    public static func load(from defaults: SharedDefaults) -> AppPreferences {
        guard let data = defaults.data(forKey: AppCoreConstants.Settings.preferencesDefaultsKey),
              let decoded = try? JSONDecoder().decode(AppPreferences.self, from: data) else {
            return AppPreferences()
        }
        return decoded
    }

    public func save(to defaults: SharedDefaults) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        // 字段都是 JSON 原生标量与嵌套的整数对，编码不会失败；万一失败就不写，保留上次的值。
        guard let data = try? encoder.encode(self) else { return }
        defaults.set(data, forKey: AppCoreConstants.Settings.preferencesDefaultsKey)
    }
}
