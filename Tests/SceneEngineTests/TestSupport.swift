import Foundation
import VitalsCore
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
    ///（晚睡：就寝推迟，起床不变），可加一段小睡与运动结束时刻（及其类别，阶段 7 Task 26；nil = 一般锻炼）。
    /// `earlierNightHours` 是最后一夜之前各夜的在床时长（缺省 8 h：每段清醒 16 h，没有慢性睡眠债）。`habitualWakeHour` 默认与 `wakeHour` 相同。
    static func inputs(
        wakeHour: Double = 7,
        habitualWakeHour: Double? = nil,
        lastNightHours: Double = 8,
        earlierNightHours: Double = 8,
        nights: Int = 7,
        nap: SleepEpisode? = nil,
        workoutEnd: Date? = nil,
        workoutIntensity: WorkoutIntensity? = nil,
        skippingNightEndingOnDay skipped: Int? = nil,
        usesSteadyStateStart: Bool = false
    ) -> ForecastInputs {
        var episodes: [SleepEpisode] = []
        for endDay in (-(nights - 1))...0 {
            if endDay == skipped { continue }
            let hours = endDay == 0 ? lastNightHours : earlierNightHours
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
            lastWorkoutIntensity: workoutIntensity,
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

// MARK: - 场景合成夹具（Task 8）

/// 35 岁男 k = 48/45 的黄金阶梯（Task 5 `MicrolifeLadderBuilder` 黄金值）与一组「一切正常」的输入；各测试在此基础上改一两个字段。
enum SceneFixtures {
    /// 睡够（睡眠项 0）的阶梯：knots −k × 0.25 × [3.0, 2.2, 0, −1.7, −2.8]，短睡最低 −k × 0.34 × 1.3。
    static let sleptLadder = MicrolifeLadder(
        sleepMicrolives: 0,
        sleepMinimum: -0.4714666666666667,
        stepKnots: [0, 4_000, 6_000, 8_000, 10_000],
        microliveKnots: [-0.8, -0.5866666666666667, 0, 0.4533333333333333, 0.7466666666666666]
    )

    /// 短睡（睡眠项 = 最低）的阶梯。
    static let shortSleepLadder = MicrolifeLadder(
        sleepMicrolives: -0.4714666666666667,
        sleepMinimum: -0.4714666666666667,
        stepKnots: sleptLadder.stepKnots,
        microliveKnots: sleptLadder.microliveKnots
    )

    /// day 0 10:00（+8 h），与 `GoldenDay` 同一天。
    static let now = GoldenDay.at(day: 0, hour: 10)
    /// 当日 23:00 入睡（距 `now` 13 h）。
    static let bedtime = GoldenDay.at(day: 0, hour: 23)

    static func facts(
        statusTier: StatusTier? = .steady,
        isProvisional: Bool = false,
        isScored: Bool = true,
        hasSleepRecord: Bool = true,
        watchWornYesterday: Bool = true,
        isAgeCalibrating: Bool = false,
        ageDisplayDelta: Int? = -3,
        ageHalfWidth: Double = 1.5,
        ageLine: String = "比实际 −3 岁 (35–39)",
        isTravel: Bool = false,
        bodyAgeOptOut: Bool = false,
        isAcuteStrain: Bool = false,
        figureAge: FigureAgeLevel? = nil,
        figureAgeCause: FigureAgeCause? = nil,
        lastFigureAge: FigureAgeLevel? = nil
    ) -> SettlementFacts {
        SettlementFacts(
            statusTier: statusTier, isProvisional: isProvisional, isScored: isScored,
            hasSleepRecord: hasSleepRecord, watchWornYesterday: watchWornYesterday,
            isAgeCalibrating: isAgeCalibrating, ageDisplayDelta: ageDisplayDelta,
            ageHalfWidth: ageHalfWidth, ageLine: ageLine, isTravel: isTravel, bodyAgeOptOut: bodyAgeOptOut,
            isAcuteStrain: isAcuteStrain, figureAge: figureAge, figureAgeCause: figureAgeCause, lastFigureAge: lastFigureAge
        )
    }

    /// 静坐 20 分钟的识别状态（姿态默认坐着读书）。
    static func sedentaryActivity(sinceMinutesAgo minutes: Double = 20) -> ActivityRecognizerState {
        ActivityRecognizerState(
            current: .sedentary, candidate: nil, candidateBuckets: 0, exitGraceRemaining: 0,
            stateSince: now.addingTimeInterval(-minutes * 60), lastExerciseEnd: nil, lastHeartRateAt: now
        )
    }

    /// 周更两次后（Δ 首次 −3，再 −3）的体型状态。
    static func bodyState(delta: Double = -3) -> BodyShapeState {
        var state = BodyShapeState()
        BodyShapeSmoother.update(&state, posteriorDelta: delta, weekIndex: 1)
        return state
    }

    static func inputs(
        facts: SettlementFacts = facts(),
        ladder: MicrolifeLadder = sleptLadder,
        stepsNow: Double? = 6_000,
        stepRatePerMinute120: Double? = 10,
        activity: ActivityRecognizerState = sedentaryActivity(),
        exerciseRecovery: Double = 0,
        weather: Weather? = .clear,
        body: BodyShapeState = bodyState(),
        session: SessionOverride? = nil,
        subtitle: String = "",
        now: Date = now,
        habitualBedtime: Date? = bedtime,
        spiritPolicy: SpiritPolicy = .morningTier,
        currentEnergy: [CurrentEnergyReport] = [],
        knownSleepStarts: [Date] = [],
        spiritHorizon: Date? = nil,
        predictedSpirit: [SpiritTransition] = [],
        readout: DayReadout? = nil
    ) -> SceneInputs {
        SceneInputs(
            facts: facts, ladder: ladder, stepsNow: stepsNow, stepRatePerMinute120: stepRatePerMinute120,
            activity: activity,
            exerciseRecovery: exerciseRecovery, weather: weather, body: body, session: session,
            subtitle: subtitle, now: now, habitualBedtime: habitualBedtime,
            spiritPolicy: spiritPolicy, currentEnergy: currentEnergy, knownSleepStarts: knownSleepStarts,
            spiritHorizon: spiritHorizon, predictedSpirit: predictedSpirit, readout: readout
        )
    }
}
