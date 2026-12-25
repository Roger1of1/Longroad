import Foundation
import Insights
import SceneEngine
import VitalsCore

/// 坡度读数（首页第一条与坡度详情页；调研地图 map-ports-coverage 第 4.1、5.1 节）。纯函数，只做选择、换单位与取整，不另算引擎的数。
///
/// - **读数还是「还没有」**：画面是裁判（R-P7-3 画面与详情同源，规格 10.6「绝不用旧值冒充今日值」）——快照的坡面虚线、没有今天的报告、
///   报告 haze 全或没有准备度，都是「还没有」。原因分三种：第一次结算之前（首跑）、昨晚的数据还没进来（临时结算、没有睡眠记录、
///   今早的报告还没落）、其余不评估的原因（详情页的引导句用 `ReportCopy.haze(reason)`）。
/// - **数**：7 夜均值 = exp(ln rMSSD 的 7 日均值)（几何均值，与 `ReadinessInputsBuilder` 的显示值同一换算）；「平常范围」= exp(带)，
///   报告还没补齐带（`InsightsService.afterSettlement` 之前）时退回序列里最近一夜的带（同一个 swc28）。只有 SDNN 的夜标成 SDNN（T38）。
/// - **在不在平常范围**：按带位置（(均值 − 带中心) / 半宽）：< −1 低于、> +1 高于、其余在内（带是闭区间，端点算在内）。这句说的是 HRV，
///   不是档位——档位有滞回与显示调整，「在范围内」可以与陡坡并存，照实写。
/// - **No confidence shown** (Roger, 20 November 2026: "用户要确定性"): the report's confidence is not carried here; the engine's
///   low confidence still holds the slope at Steady's flat ground (`displayAdjustment`, `Conclusion.lowConfidence`).
public struct SlopeReadout: Sendable, Equatable {

    /// HRV 相对平常范围。
    public enum BandWord: String, Sendable, Equatable, CaseIterable {
        case below
        case within
        case above
    }

    /// 为什么还没有读数。
    public enum Wait: Sendable, Equatable {
        /// 第一次结算之前（首跑；「After tomorrow morning's data」，不说 score：R-P6-36）。
        case firstData
        /// 昨晚的数据还没进来：临时结算（等打分）、昨晚没有睡眠记录、今早的报告还没有、画面虚线（新周期待结算或陈旧）。
        case lastNight
        /// 其余让坡度不评估的原因（打不了分、出行、本周有效夜太少、带未建立、陈旧）。
        case notAssessed(HazeReason)

        /// What a missing reading is called, on every surface alike (D-UI-25, 25 December 2026): Home's cell and its answer, the card and
        /// the page in Details, the classic Home. Until then the cell said "Waiting" on a trip and through the first weeks too, when no
        /// reading was on its way.
        public enum Kind: Sendable, Equatable, CaseIterable {
            /// Last night's data is on its way, and the reading with it.
            case waiting
            /// The first weeks: there is no usual yet to set a week against.
            case learning
            /// None today: a trip, a night without a score, too few nights this week, data out of date.
            case noReading
        }

        public var kind: Kind {
            switch self {
            case .lastNight: .waiting
            case .firstData, .notAssessed(.bandNotEstablished): .learning
            case .notAssessed: .noReading
            }
        }
    }

    public enum State: Sendable, Equatable {
        case reading(SlopeReadout)
        case waiting(Wait)
    }

    /// 显示档（画面用的那一个，R-P7-6）。
    public let tier: StatusTier
    /// 档对应的坡（`SlopeTier(tier:)`，与画面同一映射）。
    public let slope: SlopeTier
    /// 7 夜均值（ms）；报告里没有为 nil。
    public let milliseconds: Double?
    /// 平常范围（ms）；带还没建立为 nil。
    public let usualRange: ClosedRange<Double>?
    public let bandWord: BandWord?
    /// 这几夜读的是 SDNN（只有 SDNN 的 Apple Watch 的夜，T38）：标题与说明写 SDNN。
    public let isSDNN: Bool
    /// The engine's tier before the display rules (`ReadinessSummary.sustainedTier`, R-P7-6): the same as `tier` unless
    /// `displayAdjustment` is set.
    public let sustainedTier: StatusTier
    /// The display rule that moved `tier` away from `sustainedTier` (low confidence, or "something may be off"); nil when none did.
    public let displayAdjustment: DisplayAdjustment?
    /// The slope changed with this report: the latest earlier report with a slope showed a different one
    /// (`ReadinessSummary.tierChange`, held for one evaluable day). False when there is no such report or no explanation yet.
    public let changedToday: Bool

    public init(
        tier: StatusTier, milliseconds: Double?, usualRange: ClosedRange<Double>?, bandWord: BandWord?, isSDNN: Bool,
        sustainedTier: StatusTier? = nil, displayAdjustment: DisplayAdjustment? = nil, changedToday: Bool = false
    ) {
        self.tier = tier
        slope = SlopeTier(tier: tier)
        self.milliseconds = milliseconds
        self.usualRange = usualRange
        self.bandWord = bandWord
        self.isSDNN = isSDNN
        self.sustainedTier = sustainedTier ?? tier
        self.displayAdjustment = displayAdjustment
        self.changedToday = changedToday
    }

    /// 首页与详情页的坡度。`report` = 今天的报告（`TodayReport.pick`）；`sceneIsDashed` = 此刻画面的坡面是虚线（快照的 `dashedGround`，
    /// 没有快照也算）；`firstRun` = 还没有已结算的快照；`bandFallback` = 序列里最近一夜的带（ln，报告还没补齐带时用）；
    /// `hrvMeasure` = 序列里最近一个有值的夜读的量。
    public static func make(
        report: DailyReport?, sceneIsDashed: Bool, firstRun: Bool, bandFallback: ClosedRange<Double>? = nil, hrvMeasure: HRVMeasure? = nil
    ) -> State {
        if let wait = wait(report: report, sceneIsDashed: sceneIsDashed, firstRun: firstRun) {
            return .waiting(wait)
        }
        guard let report, let readiness = report.readiness else { return .waiting(.lastNight) }
        let value = readiness.rolling7LnRMSSD.flatMap(milliseconds(ln:))
        let range = (readiness.band ?? bandFallback).flatMap(millisecondRange(ln:))
        return .reading(SlopeReadout(
            tier: readiness.displayTier,
            milliseconds: value,
            usualRange: range,
            bandWord: bandWord(position: readiness.bandPosition, value: value, range: range),
            isSDNN: hrvMeasure == .sdnn,
            sustainedTier: readiness.sustainedTier,
            displayAdjustment: readiness.displayAdjustment,
            changedToday: readiness.tierChange?.evaluableDaysHeld == 1
        ))
    }

    /// 还没有读数的原因；有读数为 nil。
    public static func wait(report: DailyReport?, sceneIsDashed: Bool, firstRun: Bool) -> Wait? {
        if firstRun { return .firstData }
        guard let report else { return .lastNight }
        if report.haze.isFull {
            let reasons = report.haze.reasons.filter(\.isFull)
            if reasons.contains(.awaitingScore) || reasons.contains(.noSleepRecord) { return .lastNight }
            return reasons.first.map(Wait.notAssessed) ?? .lastNight
        }
        if report.readiness == nil || sceneIsDashed { return .lastNight }
        return nil
    }

    /// ln ms → ms；非有限为 nil。
    public static func milliseconds(ln value: Double) -> Double? {
        let ms = exp(value)
        return ms.isFinite ? ms : nil
    }

    /// ln 区间 → ms 区间；端点非有限为 nil。
    public static func millisecondRange(ln range: ClosedRange<Double>) -> ClosedRange<Double>? {
        guard let lower = milliseconds(ln: range.lowerBound), let upper = milliseconds(ln: range.upperBound) else { return nil }
        return lower...upper
    }

    /// 带位置 < −1 低于、> +1 高于、其余在内；没有带位置时按值与范围比（端点算在内）；都没有为 nil。
    public static func bandWord(position: Double?, value: Double?, range: ClosedRange<Double>?) -> BandWord? {
        if let position, position.isFinite {
            if position < -1 { return .below }
            if position > 1 { return .above }
            return .within
        }
        guard let value, let range else { return nil }
        if value < range.lowerBound { return .below }
        if value > range.upperBound { return .above }
        return .within
    }

    // MARK: - The conclusion in plain words (detail page)

    /// Why the slope is what it is today, in the terms the detail page's one-line conclusion uses (D-UI-14, mock E/F: "46 sits
    /// inside 41–55: no clear shift, so the slope is flat"). Every case is true of the engine's rules, not only of the usual day.
    /// The slopes are those drawn since SceneEngine 3.14.0 (D-UI-24): Go downhill, Steady flat, Care uphill, Recover very steep:
    ///
    /// - The usual range is the SWC band: the mean of ln rMSSD over the 28 nights before last night ± max(0.5 × SD, 0.06)
    ///   (`SWCBand.computeBand`); the value is the mean over the last 7 nights (`SWCBand.rolling7Mean`). `bandWord` places the
    ///   value against the band's edges.
    /// - The slope follows a sustained position with hysteresis (`SustainedBandState`, m = 0.1, n = 1): from inside, the average
    ///   has to pass an edge by 0.1 half-widths before the slope moves; from outside, it has to come 0.1 half-widths inside an
    ///   edge before the slope comes back. So an average just outside the range can leave the slope flat, and one just back
    ///   inside can leave it downhill or uphill (`nearEdge`).
    /// - Inside → flat, below → uphill, above → downhill (`StatusItem.tier`); a high sleeping heart rate over recent nights (the
    ///   yellow or the confirmed red of the overnight layer) → very steep, whatever the average (`sleepingHeartRate`).
    /// - Display rules (`ReadinessPolicy.displayTier`): low confidence pulls downhill or uphill to flat (`lowConfidence`);
    ///   "something may be off" caps downhill at flat (`possiblyOff`); a confirmed red in the past 7 days sets very steep
    ///   (`offThisWeek`).
    public enum Conclusion: Sendable, Equatable {
        /// The average is inside the range and the slope is flat.
        case inside(changedToday: Bool)
        /// The average is outside the range on the side that set the slope: above and downhill, or below and uphill.
        case outside(BandWord, changedToday: Bool)
        /// The average sits within the hysteresis margin around an edge, so the slope has not moved: just outside the range with
        /// the slope flat, or just inside it with the slope downhill or uphill.
        case nearEdge(slope: SlopeTier)
        /// Very steep, set by the overnight layer: the sleeping heart rate has run well above its usual lately.
        case sleepingHeartRate
        /// Low confidence holds the slope at flat.
        case lowConfidence
        /// "Something may be off" holds the slope at flat instead of downhill.
        case possiblyOff
        /// A confirmed run of high sleeping heart rate in the past week sets the slope very steep for now.
        case offThisWeek
    }

    /// The conclusion for this reading; nil when the readout does not carry what the sentence needs (no position against the
    /// range) or when the combination is one the rules cannot produce (then the page says nothing rather than guess).
    public var conclusion: Conclusion? {
        Self.conclusion(tier: tier, sustainedTier: sustainedTier, adjustment: displayAdjustment, bandWord: bandWord, changedToday: changedToday)
    }

    /// See `Conclusion`. Pure.
    public static func conclusion(
        tier: StatusTier, sustainedTier: StatusTier, adjustment: DisplayAdjustment?, bandWord: BandWord?, changedToday: Bool
    ) -> Conclusion? {
        switch adjustment {
        case .lowConfidence?:
            // Rule 2: only downhill (go) and uphill (care) are pulled to flat (steady).
            guard tier == .steady, sustainedTier == .go || sustainedTier == .care else { return nil }
            return .lowConfidence
        case .possibleOffSignal?:
            // Rule 1 (likely → very steep) or rule 3 (possible caps downhill at flat).
            if tier == .recover, sustainedTier != .recover { return .offThisWeek }
            if tier == .steady, sustainedTier == .go { return .possiblyOff }
            return nil
        case nil:
            break
        }
        if tier == .recover { return .sleepingHeartRate }
        guard let bandWord else { return nil }
        switch (tier, bandWord) {
        case (.steady, .within): return .inside(changedToday: changedToday)
        case (.go, .above): return .outside(.above, changedToday: changedToday)
        case (.care, .below): return .outside(.below, changedToday: changedToday)
        case (.steady, .above), (.steady, .below): return .nearEdge(slope: .steady)
        case (.go, .within): return .nearEdge(slope: .go)
        case (.care, .within): return .nearEdge(slope: .care)
        case (.go, .below), (.care, .above), (.recover, _): return nil
        }
    }

    // MARK: - 「since」

    /// 这一档从哪天起（首页的「since Oct 3」）：从 `current` 往前数，同一显示档连着的最早一份报告的醒来日。不可评估的日子（haze 全、
    /// 没有准备度）跳过、不打断（与 `ContributorRanker.tierChange` 同一口径）；遇到不同档即停。`current` 本身不可评估为 nil。
    /// 只看传进来的报告：调用方给多长的窗，「since」最早就到窗头（仍是真话：这一档至少从那天起）。
    public static func since(_ reports: [DailyReport], current: DailyReport) -> LocalDay? {
        guard !current.haze.isFull, let tier = current.readiness?.displayTier else { return nil }
        let earlier = reports.filter { $0.day < current.day }.sorted { $0.day > $1.day }
        var start = current
        for report in earlier {
            guard !report.haze.isFull, let other = report.readiness?.displayTier else { continue }
            guard other == tier else { break }
            start = report
        }
        return TodayReport.wakeDay(of: start)
    }

    // MARK: - 详情页的 28 夜图

    /// 图上的一夜（ms）：点 = 当夜值；线 = 7 夜均值（ln 均值取 exp，几何均值）；带 = 当夜的平常范围（逐夜，swc28）。
    public struct ChartNight: Sendable, Equatable {
        public let day: LocalDay
        public let milliseconds: Double?
        public let rolling7: Double?
        public let usualRange: ClosedRange<Double>?
        /// 离群（只标不删）或不进基线的夜：画空心点。
        public let isFlagged: Bool

        public init(day: LocalDay, milliseconds: Double?, rolling7: Double?, usualRange: ClosedRange<Double>?, isFlagged: Bool) {
            self.day = day
            self.milliseconds = milliseconds
            self.rolling7 = rolling7
            self.usualRange = usualRange
            self.isFlagged = isFlagged
        }
    }

    /// HRV 序列 → 图上的夜（换单位，不另算）。
    public static func chart(_ series: MetricSeries) -> [ChartNight] {
        series.points.map { point in
            ChartNight(
                day: point.day,
                milliseconds: point.value,
                rolling7: point.rolling7.flatMap(milliseconds(ln:)),
                usualRange: point.band.flatMap(millisecondRange(ln:)),
                isFlagged: point.outlier != nil || point.excludedFromBaseline
            )
        }
    }

    /// Index runs of consecutive nights that have a 7-night value. The chart draws each run as its own line, so the line never
    /// bridges a gap: after a device or HRV-measure switch `rolling7` is nil until three same-device nights exist (LP5 audit G7),
    /// and joining across that gap would draw the blended drop the series no longer computes.
    public static func lineRuns(_ nights: [ChartNight]) -> [[Int]] {
        var runs: [[Int]] = []
        var current: [Int] = []
        for index in nights.indices {
            if nights[index].rolling7 != nil {
                current.append(index)
            } else if !current.isEmpty {
                runs.append(current)
                current = []
            }
        }
        if !current.isEmpty { runs.append(current) }
        return runs
    }

    /// 序列里最近一夜的带（ln；报告还没补齐带时的退路）。
    public static func latestBand(_ series: MetricSeries?) -> ClosedRange<Double>? {
        series?.points.last { $0.band != nil }?.band
    }

    /// 序列里最近一个有值的夜读的量（SDNN 的夜标 SDNN）。
    public static func latestMeasure(_ series: MetricSeries?) -> HRVMeasure? {
        series?.points.last { $0.value != nil }?.hrvMeasure
    }
}
