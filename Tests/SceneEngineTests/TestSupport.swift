import Foundation
@testable import SceneEngine

/// 浮点近似比较，容差显式写出（阶段 3 计划 Global Constraints「浮点断言」）。
func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
    abs(a - b) <= tolerance
}

/// 黄金算例夹具（规格 10.3 算例：习惯起床 07:00、昨夜 8 h、无运动）。
/// 固定偏移 +8 h；day 0 = 2026-03-01 当地 00:00。
enum GoldenDay {
    static let offset: TimeInterval = 8 * 3_600
    static let day0 = Date(timeIntervalSince1970: 1_772_294_400)   // 2026-03-01T00:00:00+08:00

    /// day/hour → 时刻；hour 可超过 24 或为小数（简单秒级算术，不经日历）。
    static func at(day: Int, hour: Double) -> Date {
        day0.addingTimeInterval(Double(day) * 86_400 + hour * 3_600)
    }

    /// 起床钟点 `wakeHour` 的 `nights` 个规律周期（前一日 wakeHour + 16 h 就寝、当日 wakeHour 起床），最后一夜只睡 `lastNightHours`
    ///（晚睡：就寝推迟，起床不变），可加一段小睡与运动结束时刻。`habitualWakeHour` 默认与 `wakeHour` 相同。
    static func inputs(
        wakeHour: Double = 7,
        habitualWakeHour: Double? = nil,
        lastNightHours: Double = 8,
        nights: Int = 7,
        nap: SleepEpisode? = nil,
        workoutEnd: Date? = nil,
        skippingNightEndingOnDay skipped: Int? = nil,
        usesSteadyStateStart: Bool = false
    ) -> ForecastInputs {
        var episodes: [SleepEpisode] = []
        for endDay in (-(nights - 1))...0 {
            if endDay == skipped { continue }
            let hours = endDay == 0 ? lastNightHours : 8
            let end = at(day: endDay, hour: wakeHour)
            episodes.append(SleepEpisode(start: end.addingTimeInterval(-hours * 3_600), end: end))
        }
        if let nap { episodes.append(nap) }
        episodes.sort { $0.start < $1.start }
        return ForecastInputs(
            episodes: episodes,
            wakeTime: at(day: 0, hour: wakeHour),
            habitualWakeSecondsOfDay: (habitualWakeHour ?? wakeHour) * 3_600,
            lastWorkoutEnd: workoutEnd,
            timezoneOffset: offset,
            usesSteadyStateStart: usesSteadyStateStart
        )
    }

    /// 当日 07:00 → 24:00、5 min 栅格的时刻表。
    static func timeline(_ inputs: ForecastInputs, fromHour: Double = 7, toHour: Double = 24, parameters: ForecastParameters = .initial) -> [WeatherTransition] {
        WeatherForecaster.timeline(
            from: at(day: 0, hour: fromHour), until: at(day: 0, hour: toHour),
            step: SceneConstants.Forecast.timelineStep, inputs: inputs, parameters: parameters
        )
    }

    /// 时刻表在 t 的天气（最后一个 at ≤ t 的条目）。
    static func weather(in transitions: [WeatherTransition], at t: Date) -> Weather? {
        transitions.last { $0.at <= t }?.weather
    }

    /// 第一次「进入」雨的时刻：跳过时刻表首条（欠觉日起床瞬间就是雨，看的是白天第一次转入）；首条是雨且从未离开 → 取首条时刻。
    static func firstRainEntry(in transitions: [WeatherTransition]) -> Date? {
        if let entry = transitions.dropFirst().first(where: { $0.weather == .rain }) { return entry.at }
        if transitions.count == 1, transitions[0].weather == .rain { return transitions[0].at }
        return nil
    }

    static func hour(of date: Date) -> Double {
        date.timeIntervalSince(day0) / 3_600
    }
}
