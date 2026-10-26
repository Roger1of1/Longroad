import Foundation
import Ingestion
import ModelEngine
import SceneEngine
import VitalsCore

/// 精神预报（规格 10.3 两过程模型）在真实睡眠上的逐日时刻表与常量敏感度。纯函数。
///
/// 每个有主睡眠的周期算一天：起床 = 主睡眠 end；睡眠段 = 起床前 `episodeLookbackDays` 天内的全部睡眠（含小睡）；习惯起床 =
/// 起床前 `habitualMedianDays` 天内非小睡 end 的当地钟点中位数——与 `AppCore.SceneInputsBuilder` 同一口径（本包不依赖 AppCore，
/// 这里按它的文档照写一份）。时刻表从起床算到下一个周期的入睡（没有则起床后 `defaultAwakeSpan`，最长 `maximumAwakeSpan`）。
/// 库里没有锻炼，E 项恒为 0。
/// Daytime sleep (SceneEngine 3.8.0, LP1) is not modelled: `daytimeSleep` is nil, so nap days show the no-nap 3.7.0 timeline and
/// the W₀/τ_W sweep ignores post-nap inertia. A nap-aware recomputation here would not be leak-safe: `ObservedDaytimeSleep.observed`
/// with a historical issue time on a later store snapshot cannot tell when a nap became available.
///
/// 判定口径（规格 10.3 算例与第 13 节性质测试的设计意图，阈值是本工具的裁定）：
/// - 「睡足日」= 在床 ≥ `restedInBedHours`，「欠觉日」= 在床 < `deprivedInBedHours`（模型只看睡眠段的起止，所以按在床时长分组）；
/// - 规格：典型 8 h 日午后不入雨、欠觉日才入；睡满 7 h 的典型日起床后 30 分钟内不入雨。据此：
///   - **雨过多**：睡足日里「起床后 `daytimeWindow` 内入雨」的占比 > `restedDaytimeRainCeiling`，或「起床后 `wakeWindow` 内就雨」> `restedWakeRainCeiling`；
///   - **从不出现**：全部日子的清醒期里一次雨都没有，或欠觉日（≥ `minimumDeprivedDays` 天）白天一次雨都没有；
///   - **雨偏少**：欠觉日白天入雨的占比 < `deprivedDaytimeRainFloor`（雨给不出它该给的「欠觉」信号）。
enum ForecastCalibration {

    // MARK: - 裁定常量

    /// 睡眠段回看（`AppCoreConstants.Scene` 的 35 日睡眠窗）。
    static let episodeLookbackDays = 35
    /// 习惯起床的中位窗（`AppCoreConstants.Scene.habitualMedianDays`）。
    static let habitualMedianDays = 28
    /// 跨时区相位过渡的回看（`CircadianTravel`：一段过渡最长 7 天，14 天够把上一段的余量带进来）。
    static let travelLookbackDays = 14
    /// 没有下一次入睡时的清醒期长度（规格 10.3 稳态 16 h 醒）。
    static let defaultAwakeSpan: TimeInterval = SceneConstants.Forecast.steadyWakeHours * 3_600
    /// 清醒期最长算到这里（通宵、漏记入睡时不让一天拖成两天）。裁定值：20 小时。
    static let maximumAwakeSpan: TimeInterval = 20 * 3_600
    /// 「白天」= 起床后 10 小时，覆盖上午与午后低谷。裁定值：规格算例 7 h 日起床后 6.8 小时入雨、8 h 日 13 小时后（20:00）才入雨，
    /// 10 小时两边各留三小时余量——傍晚按设计入雨（该收工了）不算「白天入雨」。
    static let daytimeWindow: TimeInterval = 10 * 3_600
    /// 「起床即雨」的窗：起床后 30 分钟（规格第 13 节「睡满 7 h 以上的典型日起床后 30 分钟内不入雨」）。
    static let wakeWindow: TimeInterval = 30 * 60
    /// 睡足日：在床 ≥ 7.5 小时（按 90% 睡眠效率 ≈ TST 6.8 h，规格算例 7 h / 8 h 两档之间）。裁定值。
    static let restedInBedHours: Double = 7.5
    /// 欠觉日：在床 < 6.5 小时（规格算例 5 h 在 11:20 入雨、7 h 在 13:50 入雨）。裁定值。
    static let deprivedInBedHours: Double = 6.5
    /// 睡足日白天入雨占比的上限。裁定值：四分之一——规格说典型日午后不入雨，偶尔（晚睡、周末补觉后的错相）可以。
    static let restedDaytimeRainCeiling: Double = 0.25
    /// 睡足日起床即雨占比的上限。裁定值：5%——规格要求这种日子起床 30 分钟内不入雨，留一点给记录异常。
    static let restedWakeRainCeiling: Double = 0.05
    /// 欠觉日白天入雨占比的下限。裁定值：一半——规格说欠觉日才入雨，过半的欠觉日白天都不下雨，雨就不再标记欠觉。
    static let deprivedDaytimeRainFloor: Double = 0.5
    /// 天数少于此值不下「过多 / 从不」的判断。裁定值：一周。
    static let minimumDays = 7
    /// 欠觉日少于此值不判「欠觉日也不入雨」。裁定值：3 天。
    static let minimumDeprivedDays = 3

    // MARK: - 类型

    /// 一天的模型输入（与参数无关，扫描时复用）。
    struct DayInput: Sendable {
        let row: FeatureRow
        let inputs: ForecastInputs
        let until: Date
        let inBed: TimeInterval
    }

    /// 一天在一组参数下的结果。
    struct DayOutcome: Sendable, Equatable {
        let s0: Double
        let transitions: [WeatherTransition]
        let clearMinutes: Double
        let cloudyMinutes: Double
        let rainMinutes: Double
        let daytimeRainMinutes: Double
        let firstRain: Date?
        let rainsAtWake: Bool

        var rainsInDaytime: Bool { daytimeRainMinutes > 0 }
        var rainsAtAll: Bool { rainMinutes > 0 }
    }

    /// 一组参数在全部日子上的汇总。
    struct Metrics: Sendable, Equatable {
        let days: Int
        let restedDays: Int
        let deprivedDays: Int
        let restedDaytimeRainRate: Double?
        let restedWakeRainRate: Double?
        let deprivedDaytimeRainRate: Double?
        let daytimeRainRate: Double?
        let anyRainRate: Double?

        /// 雨过多 / 从不出现的提示；天数不足时一条「天数不足」。
        var flags: [String] {
            guard days >= minimumDays else { return ["天数不足（\(days) < \(minimumDays)）"] }
            var flags: [String] = []
            if let rate = restedDaytimeRainRate, rate > restedDaytimeRainCeiling {
                flags.append("雨过多：睡足日白天入雨 \(InspectFormat.percent(rate))")
            }
            if let rate = restedWakeRainRate, rate > restedWakeRainCeiling {
                flags.append("雨过多：睡足日起床即雨 \(InspectFormat.percent(rate))")
            }
            if anyRainRate == 0 {
                flags.append("从不出现：清醒期内一次雨都没有")
            } else if deprivedDays >= minimumDeprivedDays, let rate = deprivedDaytimeRainRate {
                if rate == 0 {
                    flags.append("从不出现：欠觉日白天也不入雨")
                } else if rate < deprivedDaytimeRainFloor {
                    flags.append("雨偏少：欠觉日白天只有 \(InspectFormat.percent(rate)) 入雨")
                }
            }
            return flags
        }

        var tooMuchRain: Bool { flags.contains { $0.hasPrefix("雨过多") } }
        var neverRains: Bool { flags.contains { $0.hasPrefix("从不出现") } }
        var tooLittleRain: Bool { flags.contains { $0.hasPrefix("雨偏少") } }
    }

    /// 一个可调常量的扫描：名称、取值、把取值写进参数的方式。
    struct SweepParameter: Sendable {
        let name: String
        let values: [Double]
        let current: Double
        let digits: Int
        let apply: @Sendable (inout ForecastParameters, Double) -> Void
    }

    // MARK: - 输入

    static func dayInputs(rows: [FeatureRow], sleeps: [SleepRecord]) -> [DayInput] {
        let placeholderPrefix = FeatureRowBuilder.missingCycleIDPrefix
        var days: [DayInput] = []
        for (index, row) in rows.enumerated() {
            guard !row.cycleID.rawValue.hasPrefix(placeholderPrefix),
                  let onset = row.sleepOnset, let wake = row.sleepEnd, wake > onset else { continue }
            let nextOnset = rows[(index + 1)...].first { $0.sleepOnset != nil }?.sleepOnset
            var until = wake.addingTimeInterval(defaultAwakeSpan)
            if let nextOnset, nextOnset > wake { until = nextOnset }
            until = min(until, wake.addingTimeInterval(maximumAwakeSpan))

            let episodeStart = wake.addingTimeInterval(-TimeInterval(episodeLookbackDays) * 86_400)
            let episodes = sleeps
                .filter { $0.end > episodeStart && $0.start < wake }
                .map { SleepEpisode(start: $0.start, end: $0.end) }
            let habitualStart = wake.addingTimeInterval(-TimeInterval(habitualMedianDays) * 86_400)
            // 各夜自己的当地钟点（与生产的 `SceneInputsBuilder.habitualWakeSecondsOfDay` 同口径，2026-10-08）；跨时区的过渡同生产
            //（`CircadianTravel.current`，只看起床前 14 天：过渡最长 7 天，再早的落后量不会还剩）。
            let recent = sleeps.filter { !$0.isNap && $0.end >= habitualStart && $0.end <= wake }
            let wakeClocks = recent.map { Calendar.localSecondsOfDay($0.end, offset: $0.timezoneOffset) }
            let habitual = DeterministicStats.median(wakeClocks) ?? Calendar.localSecondsOfDay(wake, offset: row.timezoneOffset)
            let travelStart = wake.addingTimeInterval(-TimeInterval(travelLookbackDays) * 86_400)
            let inputs = ForecastInputs(
                episodes: episodes, wakeTime: wake, habitualWakeSecondsOfDay: habitual,
                lastWorkoutEnd: nil, timezoneOffset: row.timezoneOffset, usesSteadyStateStart: false,
                travel: CircadianTravel.current(sleeps: recent.filter { $0.end >= travelStart }, wakeTime: wake)
            )
            days.append(DayInput(row: row, inputs: inputs, until: until, inBed: wake.timeIntervalSince(onset)))
        }
        return days
    }

    // MARK: - 一天

    static func outcome(_ day: DayInput, parameters: ForecastParameters) -> DayOutcome {
        let wake = day.inputs.wakeTime
        let transitions = WeatherForecaster.timeline(
            from: wake, until: day.until, step: SceneConstants.Forecast.timelineStep, inputs: day.inputs, parameters: parameters
        )
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: day.inputs, parameters: parameters)
        var minutes: [Weather: Double] = [:]
        var daytimeRain = 0.0
        var rainsAtWake = false
        let daytimeEnd = min(day.until, wake.addingTimeInterval(daytimeWindow))
        let wakeEnd = wake.addingTimeInterval(wakeWindow)
        for (index, transition) in transitions.enumerated() {
            let segmentEnd = index + 1 < transitions.count ? transitions[index + 1].at : day.until
            guard segmentEnd > transition.at else { continue }
            minutes[transition.weather, default: 0] += segmentEnd.timeIntervalSince(transition.at) / 60
            guard transition.weather == .rain else { continue }
            daytimeRain += max(0, min(segmentEnd, daytimeEnd).timeIntervalSince(transition.at)) / 60
            if transition.at <= wakeEnd { rainsAtWake = true }
        }
        return DayOutcome(
            s0: s0, transitions: transitions,
            clearMinutes: minutes[.clear] ?? 0, cloudyMinutes: minutes[.cloudy] ?? 0, rainMinutes: minutes[.rain] ?? 0,
            daytimeRainMinutes: daytimeRain,
            firstRain: transitions.first { $0.weather == .rain }?.at,
            rainsAtWake: rainsAtWake
        )
    }

    // MARK: - 汇总

    static func metrics(days: [DayInput], outcomes: [DayOutcome]) -> Metrics {
        let pairs = Array(zip(days, outcomes))
        let rested = pairs.filter { $0.0.inBed >= restedInBedHours * 3_600 }.map(\.1)
        let deprived = pairs.filter { $0.0.inBed < deprivedInBedHours * 3_600 }.map(\.1)
        return Metrics(
            days: pairs.count,
            restedDays: rested.count,
            deprivedDays: deprived.count,
            restedDaytimeRainRate: rate(rested, \.rainsInDaytime),
            restedWakeRainRate: rate(rested, \.rainsAtWake),
            deprivedDaytimeRainRate: rate(deprived, \.rainsInDaytime),
            daytimeRainRate: rate(outcomes, \.rainsInDaytime),
            anyRainRate: rate(outcomes, \.rainsAtAll)
        )
    }

    static func rate(_ outcomes: [DayOutcome], _ predicate: KeyPath<DayOutcome, Bool>) -> Double? {
        guard !outcomes.isEmpty else { return nil }
        return Double(outcomes.filter { $0[keyPath: predicate] }.count) / Double(outcomes.count)
    }

    // MARK: - 扫描

    /// 任务点名的五类常量：θ、h、A₁₂、W₀、τ（τ_r、τ_d、τ_W 各扫一遍），加阶段 7 Task 26 的慢性睡眠债 κ。一次只动一个，其余取规格初值。
    /// θ、A₁₂、κ 用校准网格（`SceneConstants.Forecast.Calibration`），其余在初值两侧取几档。
    static var sweepParameters: [SweepParameter] {
        let initial = ForecastParameters.initial
        let calibration = SceneConstants.Forecast.Calibration.self
        return [
            SweepParameter(
                name: "θ", values: grid(calibration.thetaGrid.range, step: calibration.thetaGrid.step), current: initial.theta, digits: 2,
                apply: { $0.theta = $1 }
            ),
            SweepParameter(name: "h（滞回）", values: [0, 0.01, 0.02, 0.03, 0.04], current: initial.hysteresis, digits: 2, apply: { $0.hysteresis = $1 }),
            SweepParameter(
                name: "A₁₂", values: grid(calibration.a12Grid.range, step: calibration.a12Grid.step), current: initial.a12, digits: 2,
                apply: { $0.a12 = $1 }
            ),
            SweepParameter(name: "W₀", values: [0, 0.05, 0.10, 0.15, 0.20, 0.30], current: initial.w0, digits: 2, apply: { $0.w0 = $1 }),
            SweepParameter(name: "τ_r（小时）", values: [14, 16, 18.2, 20, 22], current: initial.tauRiseHours, digits: 1, apply: { $0.tauRiseHours = $1 }),
            SweepParameter(name: "τ_d（小时）", values: [3.2, 3.7, 4.2, 4.7, 5.2], current: initial.tauDecayHours, digits: 1, apply: { $0.tauDecayHours = $1 }),
            SweepParameter(name: "τ_W（小时）", values: [0.25, 0.5, 1.0], current: initial.tauWHours, digits: 2, apply: { $0.tauWHours = $1 }),
            // 阶段 7 Task 26：慢性睡眠债 κ（校准网格 {0, 0.003, 0.006, 0.012}）；0 = 没有 D 项（3.4.0 的模型）。
            SweepParameter(
                name: "κ（慢性睡眠债）", values: calibration.kappaGrid, current: initial.sleepDebtKappa, digits: 3,
                apply: { $0.sleepDebtKappa = $1 }
            ),
        ]
    }

    /// 闭区间网格，按下标生成（不累加步长，端点不漂移），保留两位小数。
    static func grid(_ range: ClosedRange<Double>, step: Double) -> [Double] {
        guard step > 0 else { return [range.lowerBound] }
        let count = Int(((range.upperBound - range.lowerBound) / step).rounded()) + 1
        return (0..<count).map { ((range.lowerBound + Double($0) * step) * 100).rounded() / 100 }
    }

    /// 一个常量各取值下的汇总。
    static func sweep(_ parameter: SweepParameter, days: [DayInput]) -> [(value: Double, metrics: Metrics)] {
        parameter.values.map { value in
            var parameters = ForecastParameters.initial
            parameter.apply(&parameters, value)
            let outcomes = days.map { outcome($0, parameters: parameters) }
            return (value, metrics(days: days, outcomes: outcomes))
        }
    }
}
