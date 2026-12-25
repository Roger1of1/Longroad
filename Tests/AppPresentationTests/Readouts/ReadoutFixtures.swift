import AgeEngine
import Foundation
import Insights
import SceneEngine
import VitalsCore

/// `Readouts/` 测试的样本（只用纯包的类型：这一组测试也在云端的探测包里编、跑，例外 E10）。
enum ReadoutFixtures {

    static let today = LocalDay(year: 2026, month: 10, day: 9)
    /// 2026-10-09 10:00（UTC；测试只比时刻差，不按日历显示）。
    static let now = Date(timeIntervalSince1970: 1_791_540_000)

    static func hours(_ value: Double) -> TimeInterval { value * 3_600 }

    /// 一份报告。`tier` 为 nil = 没有准备度（haze 全时那样）。HRV 7 夜均值与带按 ms 给、存成 ln。
    static func report(
        day: LocalDay = today.adding(days: -1),
        wakeDay: LocalDay? = today,
        generatedAt: Date = now,
        tier: StatusTier? = .steady,
        haze: Haze = .clear,
        confidence: ConfidenceLevel? = .high,
        milliseconds: Double? = 46,
        band: ClosedRange<Double>? = 41...55,
        bandPosition: Double? = -0.2,
        bodyAge: BodyAgeSummary? = nil,
        asleepHours: Double? = 7 + 20.0 / 60,
        inBedHours: Double? = 7 + 20.0 / 60,
        action: ActionLineFact? = nil
    ) -> DailyReport {
        let readiness = tier.map { tier in
            ReadinessSummary(
                displayTier: tier, sustainedTier: tier, rawTier: tier, displayAdjustment: nil, bandPosition: bandPosition,
                rolling7LnRMSSD: milliseconds.map { log($0) }, band: band.map { log($0.lowerBound)...log($0.upperBound) }, contributors: [],
                driver: .noClearDriver, tierChange: nil
            )
        }
        return DailyReport(
            cycleID: CycleID("cycle-\(day.year)-\(day.month)-\(day.day)"), day: day, generatedAt: generatedAt,
            versions: EngineVersions(model: "", age: "", scene: "", action: "", insights: ""), settlementKind: .final,
            coverage: NightCoverage(
                sleepDetected: true, recoveryScored: true, inBedHours: inBedHours, asleepHours: asleepHours, hrvQuality: .good,
                channelsPresent: [], watchWearHours: nil, watchWearAdequate: true
            ),
            baseline: BaselineDepth(validHRVNights: 60, bandEstablished: true), confidence: confidence, haze: haze,
            readiness: readiness, offSignal: .none, bodyAge: bodyAge, action: action, feel: nil, dataNotes: [], revision: nil, wakeDay: wakeDay
        )
    }

    /// 一张快照：缓坡、`weather` 起、按 `timeline` 换天气。
    static func snapshot(
        weather: Weather? = .clear, timeline: [WeatherTransition] = [], sketch: SketchFlags = [], generatedAt: Date = now,
        lastNightUntil: Date? = nil
    ) -> SceneSnapshot {
        SceneSnapshot(
            base: SceneParameters(
                slopeTier: .steady, position: 0.4, projectedPosition: nil, weather: weather, body: .level,
                spirit: SpiritMapper.spirit(for: .steady), posture: .walking, keyframePhase: 0, sketch: sketch, figureOpacity: 1,
                subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
            ),
            generatedAt: generatedAt, weatherTimeline: timeline, postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
            eveningSubtitle: nil, lastNightUntil: lastNightUntil
        )
    }

    static func contribution(_ metric: AgeMetric, years: Double, greyed: Bool = false, weight: Double = 1) -> MetricContribution {
        MetricContribution(metric: metric, deviation: years, years: years, weight: weight, retention: 0.5, isGreyed: greyed)
    }

    /// 一次周更估计：中心 Δ、区间两端（Δ 年）、显示整数（nil = 校准中）；`missing`: what stands in the way of a number.
    static func estimate(
        delta: Double, lower: Double, upper: Double, displayed: Int?, missing: BaselineAgeEstimate.Missing? = nil,
        contributions: [MetricContribution]? = nil, weekIndex: Int = 352
    ) -> BaselineAgeEstimate {
        let interval = AgeInterval(systematic: lower...upper, statisticalHalfWidth: 0, biasHalfWidth: 0)
        return BaselineAgeEstimate(
            delta: delta, interval: interval, displayedDelta: displayed, isCalibrating: displayed == nil, missing: missing,
            contributions: contributions ?? AgeMetric.allCases.map { contribution($0, years: -0.5) },
            weekIndex: weekIndex
        )
    }
}
