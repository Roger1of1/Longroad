import Foundation
import VitalsCore

/// 结算给场景的事实（规格 10.6 线稿态表的输入、10.2 年龄行）。由 Task 11 从当日结算与最近一次周更算好，
/// 以值类型传入，场景引擎不 import AgeEngine（widget 进程不链接它）。
public struct SettlementFacts: Sendable, Equatable, Codable {
    /// 今晨四档（报告的显示档，R-P7-3）；nil = 报告 haze 全（等打分、打不了分、出行不评估、带未建立等）。
    public let statusTier: StatusTier?
    /// 临时结算（recovery 尚未 SCORED 时的过渡结算）。
    public let isProvisional: Bool
    /// recovery 已 SCORED。
    public let isScored: Bool
    /// 昨夜有主睡眠记录（WHOOP 或 Apple 夜；预报与睡眠项都要它）。
    public let hasSleepRecord: Bool
    /// Apple Watch 昨日佩戴充足且有手表来源。Since SceneEngine 3.10.0 the composer no longer reads it (low wear changes nothing in
    /// the picture; the report's haze says it in the details); it is kept for the encoding and the facts' other readers.
    public let watchWornYesterday: Bool
    /// 基准年龄校准中（规格 6.4 冷启动条件未解除）。
    public let isAgeCalibrating: Bool
    /// 滞后后的显示整数 Δ；校准中为 nil。
    public let ageDisplayDelta: Int?
    /// 年龄区间半宽（岁）。Until SceneEngine 3.15.0 it faded the figure; the composer no longer reads it, and it is kept for the
    /// encoding.
    public let ageHalfWidth: Double
    /// 点小人才出现的年龄行（`AgeLineFormatter` 已排好版；校准中为「校准中」）。
    public let ageLine: String
    /// 当日为 TRAVEL：位置照常，坡度与精神头按线稿态。
    public let isTravel: Bool
    /// 用户在设置里关闭了身体年龄（阶段 7 Task 7，`AppPreferences.bodyAgeOptOut`）：体型锁持平、不画年龄的线稿（不是「校准中」）、
    /// 年龄行空。年龄照常在后台算（再打开时历史都在）。旧编码没有这个键，解出 false。
    public let bodyAgeOptOut: Bool
    /// An acute yellow or red day (SceneEngine 3.11.0, LP4 Step C; plan row R3): the night's sustained tier is Recover, which only
    /// the acute layer's yellow or confirmed red gives (`StatusItem.tier`; AppCore reads it from the report's
    /// `ReadinessSummary.sustainedTier` of a current settlement). The slope stays steep as it was; the figure's spirit is drawn
    /// never above `SceneConstants.Scene.CurrentEnergy.strainCeiling`. Older encodings lack the key and decode false.
    public let isAcuteStrain: Bool
    /// The figure's age today (SceneEngine 3.12.0, the daily age's phase 2; design note
    /// `docs/plans/2026-11-10-figure-daily-age-design.md` §10): the level of the current cycle's `figureAgeShadow` record, the one the
    /// settlement decided once that morning (AppCore reads it; it is never recomputed for display). nil: no record for the cycle yet
    /// (no level that morning, an unsettled or stale picture, a build before phase 2). The composer turns it into
    /// `SceneParameters.figureAge` (body age off keeps a grown-up's day; a sketched figure has none). It never reads the spirit, and
    /// the spirit never reads it. Older encodings lack the key and decode nil; nil is not encoded.
    public let figureAge: FigureAgeLevel?
    /// Why it has that level (SceneEngine 3.15.0): the reason of the same record. nil whenever `figureAge` is. Older encodings lack
    /// the key and decode nil; nil is not encoded.
    public let figureAgeCause: FigureAgeCause?
    /// Who he was last (SceneEngine 3.16.0, D-UI-35): while today's level is not known, the level of the newest morning that has one,
    /// so that an age that is not known changes nobody. nil whenever `figureAge` is known, and where no morning ever had a level.
    /// Older encodings lack the key and decode nil; nil is not encoded.
    public let lastFigureAge: FigureAgeLevel?

    public init(
        statusTier: StatusTier?,
        isProvisional: Bool,
        isScored: Bool,
        hasSleepRecord: Bool,
        watchWornYesterday: Bool,
        isAgeCalibrating: Bool,
        ageDisplayDelta: Int?,
        ageHalfWidth: Double,
        ageLine: String,
        isTravel: Bool,
        bodyAgeOptOut: Bool = false,
        isAcuteStrain: Bool = false,
        figureAge: FigureAgeLevel? = nil,
        figureAgeCause: FigureAgeCause? = nil,
        lastFigureAge: FigureAgeLevel? = nil
    ) {
        self.statusTier = statusTier
        self.isProvisional = isProvisional
        self.isScored = isScored
        self.hasSleepRecord = hasSleepRecord
        self.watchWornYesterday = watchWornYesterday
        self.isAgeCalibrating = isAgeCalibrating
        self.ageDisplayDelta = ageDisplayDelta
        self.ageHalfWidth = ageHalfWidth
        self.ageLine = ageLine
        self.isTravel = isTravel
        self.bodyAgeOptOut = bodyAgeOptOut
        self.isAcuteStrain = isAcuteStrain
        self.figureAge = figureAge
        self.figureAgeCause = figureAge == nil ? nil : figureAgeCause
        self.lastFigureAge = figureAge == nil ? lastFigureAge : nil
    }

    private enum CodingKeys: String, CodingKey {
        case statusTier, isProvisional, isScored, hasSleepRecord, watchWornYesterday, isAgeCalibrating, ageDisplayDelta, ageHalfWidth
        case ageLine, isTravel, bodyAgeOptOut, isAcuteStrain, figureAge, figureAgeCause, lastFigureAge
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        statusTier = try container.decodeIfPresent(StatusTier.self, forKey: .statusTier)
        isProvisional = try container.decode(Bool.self, forKey: .isProvisional)
        isScored = try container.decode(Bool.self, forKey: .isScored)
        hasSleepRecord = try container.decode(Bool.self, forKey: .hasSleepRecord)
        watchWornYesterday = try container.decode(Bool.self, forKey: .watchWornYesterday)
        isAgeCalibrating = try container.decode(Bool.self, forKey: .isAgeCalibrating)
        ageDisplayDelta = try container.decodeIfPresent(Int.self, forKey: .ageDisplayDelta)
        ageHalfWidth = try container.decode(Double.self, forKey: .ageHalfWidth)
        ageLine = try container.decode(String.self, forKey: .ageLine)
        isTravel = try container.decode(Bool.self, forKey: .isTravel)
        bodyAgeOptOut = try container.decodeIfPresent(Bool.self, forKey: .bodyAgeOptOut) ?? false
        isAcuteStrain = try container.decodeIfPresent(Bool.self, forKey: .isAcuteStrain) ?? false
        figureAge = try container.decodeIfPresent(FigureAgeLevel.self, forKey: .figureAge)
        figureAgeCause = try container.decodeIfPresent(FigureAgeCause.self, forKey: .figureAgeCause)
        lastFigureAge = try container.decodeIfPresent(FigureAgeLevel.self, forKey: .lastFigureAge)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(statusTier, forKey: .statusTier)
        try container.encode(isProvisional, forKey: .isProvisional)
        try container.encode(isScored, forKey: .isScored)
        try container.encode(hasSleepRecord, forKey: .hasSleepRecord)
        try container.encode(watchWornYesterday, forKey: .watchWornYesterday)
        try container.encode(isAgeCalibrating, forKey: .isAgeCalibrating)
        try container.encodeIfPresent(ageDisplayDelta, forKey: .ageDisplayDelta)
        try container.encode(ageHalfWidth, forKey: .ageHalfWidth)
        try container.encode(ageLine, forKey: .ageLine)
        try container.encode(isTravel, forKey: .isTravel)
        // false 不编码：没关的用户与 3.3.0 的编码逐字节相同。
        if bodyAgeOptOut { try container.encode(bodyAgeOptOut, forKey: .bodyAgeOptOut) }
        // false is not encoded either: facts of an ordinary day encode as before 3.11.0.
        if isAcuteStrain { try container.encode(isAcuteStrain, forKey: .isAcuteStrain) }
        // nil is not encoded: facts without a level encode as before 3.12.0, without its cause as before 3.15.0, and with today's own
        // level as before 3.16.0.
        try container.encodeIfPresent(figureAge, forKey: .figureAge)
        try container.encodeIfPresent(figureAgeCause, forKey: .figureAgeCause)
        try container.encodeIfPresent(lastFigureAge, forKey: .lastFigureAge)
    }

    /// 状态档是否可用于坡度与精神头：临时结算、未 SCORED、TRAVEL 都按「缺档」处理（规格 10.6 线稿态表第一行）。Public since 3.9.0: the
    /// pose's schedule (`BasePostureSchedule`) takes the tier the composer gives `PostureMapper`.
    public var effectiveStatusTier: StatusTier? {
        guard !isProvisional, isScored, !isTravel else { return nil }
        return statusTier
    }
}
