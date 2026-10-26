import AgeEngine
import Foundation
import Insights

/// 身体年龄的数（首页第三条与身体年龄详情页；调研地图 map-ports-coverage 第 4.3、5.3 节，D-UI-10 第 3、4、7 条）。纯函数。
///
/// - **点** = 实际年龄（按日历，`UserProfileBuilder.ageYears` 的整年）+ 显示整数 Δ；**区间** = 实际年龄 + Δ 区间两端，四舍五入
///  （half away from zero）、再撑开到把点框进来——即 `AgeLineFormatter.ageLine` 去掉当日状态项的那一半（测试逐一核对）。
///   详情页只写数值（A4：「35–39」，不写「About 2 yrs either way」）。不知道生日时只给 Δ 与 Δ 区间（Δ 的说法）。
/// - **标题**按呈现类别（D-UI-10 第 7 条，R-P7-33）：|Δ| ≤ 4 说与同龄人持平，≥ 5 才说更年轻 / 偏老——不照样稿写「3 yrs younger」。
/// - **What moves it**（第 7 条）：只写影响——helps（年数 < 0）、adds years（> 0）、not counted（灰项或权重为 0，如 50 岁以下的步速）；
///   不写「neutral」：恰好为 0 的（落在参照点上）给 `.noEffect`，画面不写词。收缩压只在有读数（不是灰项）时列出。
/// - **哪一种**（`state`）：报告里有身体年龄 → 正式值；没有时看最新一次周更：已解除校准（显示整数在）→ 正式值（与报告同一周的数），
///   校准中 → 早期估计（A10，`EarlyBodyAgeEstimate`），都没有 → 校准中（首跑、还没周更、全部灰项）。关闭身体年龄由调用方先挡掉。
public struct BodyAgeFigures: Sendable, Equatable {

    /// 实际年龄（整年）；nil = 生日不知道。
    public let actualAge: Int?
    /// 显示整数 Δ（年；负 = 比同龄人年轻）。
    public let delta: Int
    /// 点 = 实际年龄 + Δ；生日不知道为 nil。
    public let point: Int?
    /// 区间（绝对年龄）；生日不知道为 nil。
    public let likelyRange: ClosedRange<Int>?
    /// Δ 的区间（不知道生日时用；同一取整规则，框住 Δ）。
    public let deltaRange: ClosedRange<Int>
    public let presentation: BodyAgePresentation
    /// 哪一周的数（周更；「updated Mon, Oct 6」）。
    public let weekIndex: Int

    public init(actualAge: Int?, delta: Int, interval: ClosedRange<Double>, presentation: BodyAgePresentation, weekIndex: Int) {
        self.actualAge = actualAge
        self.delta = delta
        point = actualAge.map { $0 + delta }
        likelyRange = actualAge.map { Self.range(base: $0, interval: interval, point: $0 + delta) }
        deltaRange = Self.range(base: 0, interval: interval, point: delta)
        self.presentation = presentation
        self.weekIndex = weekIndex
    }

    /// 报告里的身体年龄。
    public static func make(summary: BodyAgeSummary, actualAge: Int?) -> BodyAgeFigures {
        BodyAgeFigures(
            actualAge: actualAge, delta: summary.displayDelta, interval: summary.interval, presentation: summary.presentation,
            weekIndex: summary.weekIndex
        )
    }

    /// 已解除校准的周更估计（报告还没有时；与报告同一周的数）；校准中或没有显示整数为 nil。
    public static func make(estimate: BaselineAgeEstimate, actualAge: Int?) -> BodyAgeFigures? {
        guard !estimate.isCalibrating, let displayed = estimate.displayedDelta else { return nil }
        return BodyAgeFigures(
            actualAge: actualAge, delta: displayed, interval: estimate.interval.lower...estimate.interval.upper,
            presentation: BodyAgePresentation.classify(displayDelta: displayed), weekIndex: estimate.weekIndex
        )
    }

    /// `base` + 区间两端四舍五入（half away from zero），再撑开到含 `point`（`AgeLineFormatter` 同一规则，不加当日状态项）。
    public static func range(base: Int, interval: ClosedRange<Double>, point: Int) -> ClosedRange<Int> {
        let lower = min(rounded(Double(base) + interval.lowerBound), point)
        let upper = max(rounded(Double(base) + interval.upperBound), point)
        return lower...upper
    }

    /// half away from zero；非有限按 0（Δ 区间由引擎保证有限，这里只防御）。
    public static func rounded(_ value: Double) -> Int {
        guard value.isFinite else { return 0 }
        return Int(value.rounded(.toNearestOrAwayFromZero))
    }

    // MARK: - 哪一种

    public enum State: Sendable, Equatable {
        /// 正式值。
        case released(BodyAgeFigures)
        /// 校准中的早期估计（A10）。
        case early(EarlyBodyAgeEstimate)
        /// 校准中、还没有可给的估计（首跑、还没周更、全部灰项）。
        case calibrating
    }

    /// `summary` = 今天的报告里的身体年龄；`latestEstimate` = 最新一次周更（`InsightsPort.latestAgeWeekly()` 的 `estimate`）。
    public static func state(summary: BodyAgeSummary?, latestEstimate: BaselineAgeEstimate?, actualAge: Int?) -> State {
        if let summary {
            return .released(make(summary: summary, actualAge: actualAge))
        }
        guard let latestEstimate else { return .calibrating }
        if let released = make(estimate: latestEstimate, actualAge: actualAge) {
            return .released(released)
        }
        return EarlyBodyAgeEstimate.make(estimate: latestEstimate, actualAge: actualAge).map(State.early) ?? .calibrating
    }

    // MARK: - What moves it

    /// 一项的影响（D-UI-10 第 7 条：只写影响，不写 neutral）。
    public enum Effect: String, Sendable, Equatable, CaseIterable {
        /// 让身体年龄更年轻（年数 < 0）。
        case helps
        /// 让身体年龄偏老（年数 > 0）。
        case addsYears
        /// 算了，但恰好落在参照点上（年数 = 0）：画面不写词。
        case noEffect
        /// 不算：灰项（缺失或过期）或这个年龄段权重为 0（50 岁以下的步速）。
        case notCounted
    }

    public struct Factor: Sendable, Equatable {
        public let metric: AgeMetric
        public let effect: Effect

        public init(metric: AgeMetric, effect: Effect) {
            self.metric = metric
            self.effect = effect
        }
    }

    /// 周更估计的各项（`AgeMetric.allCases` 的顺序）→ 影响。收缩压只在不是灰项（有读数）时列出。
    public static func factors(_ contributions: [MetricContribution]) -> [Factor] {
        AgeMetric.allCases.compactMap { metric in
            guard let contribution = contributions.first(where: { $0.metric == metric }) else { return nil }
            if metric == .systolicBP, contribution.isGreyed { return nil }
            return Factor(metric: metric, effect: effect(of: contribution))
        }
    }

    public static func effect(of contribution: MetricContribution) -> Effect {
        if contribution.isGreyed || contribution.weight == 0 { return .notCounted }
        if contribution.years < 0 { return .helps }
        if contribution.years > 0 { return .addsYears }
        return .noEffect
    }
}
