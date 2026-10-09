import Foundation
import Testing
@testable import SceneEngine

// MARK: - 常量表

@Suite("SceneConstants.Forecast")
struct ForecastConstantsTests {

    @Test("常量表逐条与规格 10.3 / 15 一致，initial 逐字取自常量")
    func constantsMatchSpec() {
        typealias F = SceneConstants.Forecast
        #expect(F.tauRiseHours == 18.2)
        #expect(F.tauDecayHours == 4.2)
        #expect(F.steadyStateS0 == 0.09)
        #expect(F.steadyWakeHours == 16)
        #expect(F.steadySleepHours == 8)
        #expect(F.recursionCycles == 7)
        #expect(F.missingRecordGapHours == 36)
        #expect(F.a24 == 0.18)
        #expect(F.a12 == 0.08)
        #expect(F.phi24OffsetHours == -2)
        #expect(F.phi12OffsetHours == 9.5)
        #expect(F.w0 == 0.10)   // 裁定值，规格原 0.30
        #expect(F.tauWHours == 0.5)
        #expect(F.e0LongOrHard == 0.20)   // 阶段 7 Task 26：长或高强度固定
        #expect(F.e0General == 0)         // 一般锻炼初值 0（R-P7-32）
        #expect(F.tauEMinutes == 90)   // 裁定值，规格原 60
        #expect(F.WorkoutClass.longMinimumMinutes == 60 && F.WorkoutClass.hardZoneMinimumMinutes == 10 && F.WorkoutClass.hardZones == [4, 5])
        #expect(F.SleepDebt.criticalWakeHours == 16)   // 裁定 R-P7-F1（Van Dongen 15.84 ± 0.73 h）
        #expect(F.SleepDebt.criticalWakeHours == F.steadyWakeHours)
        #expect(F.SleepDebt.timeConstantDays == 7 && F.SleepDebt.windowDays == 14 && F.SleepDebt.kappa == 0.006)
        #expect(F.theta == 0.33)
        #expect(F.hysteresis == 0.02)
        #expect(F.sunnyMinimumWindow == 90 * 60)
        #expect(F.forecastWindow == 3 * 3_600)
        #expect(F.timelineStep == 5 * 60)
        #expect(F.Calibration.minimumLabels == 30)   // 阶段 7 Task 26（阶段 4 是 40 条会话自评）
        #expect(F.Calibration.thetaGrid.range == 0.25...0.45 && F.Calibration.thetaGrid.step == 0.02)
        #expect(F.Calibration.a12Grid.range == 0.04...0.16 && F.Calibration.a12Grid.step == 0.02)
        #expect(F.Calibration.e0GeneralGrid.range == -0.2...0.4 && F.Calibration.e0GeneralGrid.step == 0.05)
        #expect(F.Calibration.kappaGrid == [0, 0.003, 0.006, 0.012])
        #expect(F.Scorecard.minimumLabels == 20 && F.Scorecard.windowWeeks == 26)
        #expect(F.Scorecard.lowRatings == 1...2 && F.Scorecard.midRating == 3 && F.Scorecard.highRatings == 4...5)
        #expect(F.Calibration.intervalWeeks == 4)
        #expect(F.Calibration.maxStepsPerRun == 1)
        #expect(F.Calibration.labelWindowWeeks == 26)   // 裁定值（阶段 4 Task 11），规格未给

        let p = ForecastParameters.initial
        #expect(p.tauRiseHours == F.tauRiseHours && p.tauDecayHours == F.tauDecayHours)
        #expect(p.a24 == F.a24 && p.a12 == F.a12 && p.phi12OffsetHours == F.phi12OffsetHours)
        #expect(p.w0 == F.w0 && p.tauWHours == F.tauWHours && p.tauEMinutes == F.tauEMinutes)
        #expect(p.e0LongOrHard == F.e0LongOrHard && p.e0General == F.e0General && p.sleepDebtKappa == F.SleepDebt.kappa)
        #expect(p.theta == F.theta && p.hysteresis == F.hysteresis)
        #expect(p.sunnyMinimumWindow == F.sunnyMinimumWindow && p.forecastWindow == F.forecastWindow)
    }
}

// MARK: - Process S

@Suite("TwoProcessModel：Process S 递推")
struct HomeostaticRecursionTests {

    private let p = ForecastParameters.initial

    @Test("16/8 h 稳态递推收敛到 S₀ 0.09 ±0.005")
    func steadyStateConverges() {
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: GoldenDay.inputs(), parameters: p)
        #expect(isApproximatelyEqual(s0, 0.09, tolerance: 0.005))
        // 解析不动点 0.09279（τ_r 18.2 / τ_d 4.2 的 16/8 周期）；7 个周期后已在 1e-6 内。
        #expect(isApproximatelyEqual(s0, 0.092795, tolerance: 1e-5))
        // 只有单夜记录时，起点前 7 × 24 h 的缺口按 16/8 补齐，同样落到稳态。
        let single = TwoProcessModel.homeostaticAtWake(inputs: GoldenDay.inputs(nights: 1), parameters: p)
        #expect(isApproximatelyEqual(single, s0, tolerance: 1e-6))
    }

    @Test("S_bed 在稳态为 0.62、5 h 睡后 S₀ 0.19、3 h 后 0.31")
    func bedValueAndShortSleep() {
        let steady = GoldenDay.inputs()
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: steady, parameters: p)
        // 稳态 23:00 的 S_bed（醒 16 h）。
        let sBed = TwoProcessModel.components(at: GoldenDay.at(day: 0, hour: 23), inputs: steady, s0: s0, parameters: p).s
        #expect(isApproximatelyEqual(sBed, 0.62, tolerance: 0.01))
        // 照常 23:00 就寝、只睡 5 h / 3 h（起床提前）：S₀ = S_bed·exp(−TST/τ_d)。
        for (hours, expected) in [(5.0, 0.19), (3.0, 0.31)] {
            // 前几夜仍是 23:00–07:00：把最后一夜替换为 23:00 起、hours 小时，起床时刻随之提前。
            var episodes = Array(steady.episodes.dropLast())
            let bed = GoldenDay.at(day: -1, hour: 23)
            episodes.append(SleepEpisode(start: bed, end: bed.addingTimeInterval(hours * 3_600)))
            let inputs = ForecastInputs(
                episodes: episodes, wakeTime: bed.addingTimeInterval(hours * 3_600),
                habitualWakeSecondsOfDay: steady.habitualWakeSecondsOfDay, lastWorkoutEnd: nil,
                timezoneOffset: GoldenDay.offset, usesSteadyStateStart: false
            )
            let value = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: p)
            #expect(isApproximatelyEqual(value, expected, tolerance: 0.01), "TST \(hours) h → \(value)")
        }
    }

    @Test("缺记录周期按 16/8 补齐后与稳态相同")
    func missingCycleImputed() {
        let full = TwoProcessModel.homeostaticAtWake(inputs: GoldenDay.inputs(), parameters: p)
        // 去掉 day −4 → day −3 那一夜：day −4 07:00 到 day −3 23:00 之间 40 h 无记录 → 补成 16 醒 / 8 睡 / 16 醒，与原记录逐位同长。
        let gap = TwoProcessModel.homeostaticAtWake(inputs: GoldenDay.inputs(skippingNightEndingOnDay: -3), parameters: p)
        #expect(isApproximatelyEqual(gap, full, tolerance: 1e-12))
        // 缺两夜（64 h）同理。
        var inputs = GoldenDay.inputs()
        inputs = ForecastInputs(
            episodes: inputs.episodes.filter { GoldenDay.hour(of: $0.end) != -3 * 24 + 7 && GoldenDay.hour(of: $0.end) != -2 * 24 + 7 },
            wakeTime: inputs.wakeTime, habitualWakeSecondsOfDay: inputs.habitualWakeSecondsOfDay,
            lastWorkoutEnd: nil, timezoneOffset: inputs.timezoneOffset, usesSteadyStateStart: false
        )
        #expect(inputs.episodes.count == 5)
        #expect(isApproximatelyEqual(TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: p), full, tolerance: 1e-12))
        // ≤ 36 h 的醒段不补齐：起床晚 1 h 的 S₀ 与稳态不同。
        let laterBed = GoldenDay.inputs(lastNightHours: 7)
        #expect(TwoProcessModel.homeostaticAtWake(inputs: laterBed, parameters: p) > full)
    }

    @Test("补齐段的形状：以醒结尾余数在首段，以睡结尾末段是睡，总长守恒")
    func imputedSegmentShapes() {
        let leading = TwoProcessModel.imputedSegments(gapHours: 168, endsWithWake: true)
        #expect(leading.map(\.hours) == [24, 8, 16, 8, 16, 8, 16, 8, 16, 8, 16, 8, 16])
        #expect(leading.map(\.isAsleep) == [false, true, false, true, false, true, false, true, false, true, false, true, false])
        let one = TwoProcessModel.imputedSegments(gapHours: 40, endsWithWake: true)
        #expect(one.map(\.hours) == [16, 8, 16])
        let trailing = TwoProcessModel.imputedSegments(gapHours: 40, endsWithWake: false)
        #expect(trailing.map(\.hours) == [8, 8, 16, 8])
        #expect(trailing.last?.isAsleep == true)
        for hours in stride(from: 36.5, through: 200, by: 7.3) {
            for endsWithWake in [true, false] {
                let segments = TwoProcessModel.imputedSegments(gapHours: hours, endsWithWake: endsWithWake)
                #expect(isApproximatelyEqual(segments.map(\.hours).reduce(0, +), hours, tolerance: 1e-9))
                #expect(segments.allSatisfy { $0.hours > 0 })
                #expect(segments.last?.isAsleep == !endsWithWake)
            }
        }
    }

    @Test("小睡按睡眠段衰减")
    func napDecaysAsSleep() {
        let plain = TwoProcessModel.homeostaticAtWake(inputs: GoldenDay.inputs(), parameters: p)
        let nap = SleepEpisode(start: GoldenDay.at(day: -1, hour: 14), end: GoldenDay.at(day: -1, hour: 15))
        let withNap = TwoProcessModel.homeostaticAtWake(inputs: GoldenDay.inputs(nap: nap), parameters: p)
        #expect(withNap != plain)
        #expect(withNap < plain)   // 白天睡 1 h → 就寝时压力更低 → 起床 S₀ 更低
        // 14:00 S = 0.382 → 小睡 1 h ×e^(−1/4.2) → 0.301 → 醒 8 h → 0.550 → 睡 8 h → 0.0819
        #expect(isApproximatelyEqual(withNap, 0.0819, tolerance: 0.001))
    }

    @Test("usesSteadyStateStart 直接取 0.09")
    func steadyStateStart() {
        let inputs = GoldenDay.inputs(lastNightHours: 3, usesSteadyStateStart: true)
        #expect(TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: p) == 0.09)
        // 没有任何记录（裁定）同样取稳态。
        let empty = ForecastInputs(
            episodes: [], wakeTime: GoldenDay.at(day: 0, hour: 7), habitualWakeSecondsOfDay: 7 * 3_600,
            lastWorkoutEnd: nil, timezoneOffset: GoldenDay.offset, usesSteadyStateStart: false
        )
        #expect(TwoProcessModel.homeostaticAtWake(inputs: empty, parameters: p) == 0.09)
    }

    @Test("输入顺序、重叠与起床后的段不影响 S₀")
    func orderAndClippingAreIrrelevant() {
        let sorted = GoldenDay.inputs()
        let reversed = ForecastInputs(
            episodes: sorted.episodes.reversed(), wakeTime: sorted.wakeTime,
            habitualWakeSecondsOfDay: sorted.habitualWakeSecondsOfDay, lastWorkoutEnd: nil,
            timezoneOffset: sorted.timezoneOffset, usesSteadyStateStart: false
        )
        let a = TwoProcessModel.homeostaticAtWake(inputs: sorted, parameters: p)
        #expect(TwoProcessModel.homeostaticAtWake(inputs: reversed, parameters: p) == a)
        // 起床之后的小睡与被主睡眠完全覆盖的段都不参与。
        let future = SleepEpisode(start: GoldenDay.at(day: 0, hour: 13), end: GoldenDay.at(day: 0, hour: 14))
        let covered = SleepEpisode(start: GoldenDay.at(day: -1, hour: 23.5), end: GoldenDay.at(day: 0, hour: 1))
        let noisy = ForecastInputs(
            episodes: sorted.episodes + [future, covered], wakeTime: sorted.wakeTime,
            habitualWakeSecondsOfDay: sorted.habitualWakeSecondsOfDay, lastWorkoutEnd: nil,
            timezoneOffset: sorted.timezoneOffset, usesSteadyStateStart: false
        )
        #expect(TwoProcessModel.homeostaticAtWake(inputs: noisy, parameters: p) == a)
    }
}

// MARK: - C、W、E 分量

@Suite("TwoProcessModel：C / W / E")
struct ComponentTests {

    private let p = ForecastParameters.initial

    @Test("C 的两个相位由习惯起床时刻决定")
    func circadianPhasesFollowHabitualWake() {
        var only24 = p
        only24.a12 = 0
        var only12 = p
        only12.a24 = 0
        let inputs = GoldenDay.inputs()   // 习惯 07:00 → φ₂₄ 05:00、φ₁₂ 14:30
        let c24 = { (hour: Double) in TwoProcessModel.components(at: GoldenDay.at(day: 0, hour: hour), inputs: inputs, s0: 0.09, parameters: only24).c }
        let c12 = { (hour: Double) in TwoProcessModel.components(at: GoldenDay.at(day: 0, hour: hour), inputs: inputs, s0: 0.09, parameters: only12).c }
        #expect(isApproximatelyEqual(c24(5), p.a24, tolerance: 1e-12))
        #expect(isApproximatelyEqual(c24(17), -p.a24, tolerance: 1e-12))
        #expect(isApproximatelyEqual(c24(11), 0, tolerance: 1e-12))
        #expect(isApproximatelyEqual(c12(14.5), p.a12, tolerance: 1e-12))
        #expect(isApproximatelyEqual(c12(2.5), p.a12, tolerance: 1e-12))
        #expect(isApproximatelyEqual(c12(8.5), -p.a12, tolerance: 1e-12))
        // 峰值就在相位处：周围 5 min 栅格上都更低。
        for hour in stride(from: 3.0, through: 7.0, by: 5.0 / 60) where hour != 5 {
            #expect(c24(hour) < c24(5))
        }
        for hour in stride(from: 12.5, through: 16.5, by: 5.0 / 60) where hour != 14.5 {
            #expect(c12(hour) < c12(14.5))
        }
        // 习惯起床 09:00（今晨仍 07:00 起床）→ 相位整体 +2 h；单日起床早晚不动相位。
        let late = GoldenDay.inputs(habitualWakeHour: 9)
        let c24Late = TwoProcessModel.components(at: GoldenDay.at(day: 0, hour: 7), inputs: late, s0: 0.09, parameters: only24).c
        let c12Late = TwoProcessModel.components(at: GoldenDay.at(day: 0, hour: 16.5), inputs: late, s0: 0.09, parameters: only12).c
        #expect(isApproximatelyEqual(c24Late, p.a24, tolerance: 1e-12))
        #expect(isApproximatelyEqual(c12Late, p.a12, tolerance: 1e-12))
        // 合成值 = 两分量之和。
        let full = TwoProcessModel.components(at: GoldenDay.at(day: 0, hour: 5), inputs: inputs, s0: 0.09, parameters: p).c
        #expect(isApproximatelyEqual(full, p.a24 + p.a12 * cos(2 * .pi * -9.5 / 12), tolerance: 1e-12))
    }

    @Test("startOfDay 用固定偏移，φ₂₄ 锚在起床当日 00:00 + 习惯钟点 − 2 h")
    func phaseAnchorsOnLocalDay() {
        let inputs = GoldenDay.inputs()
        let phase = TwoProcessModel.circadianPhase(inputs: inputs)
        #expect(phase == GoldenDay.at(day: 0, hour: 5))
        // 起床落在当地 00:30（夜班）也锚在当日。
        let nightShift = ForecastInputs(
            episodes: [], wakeTime: GoldenDay.at(day: 0, hour: 0.5), habitualWakeSecondsOfDay: 0.5 * 3_600,
            lastWorkoutEnd: nil, timezoneOffset: GoldenDay.offset, usesSteadyStateStart: true
        )
        #expect(TwoProcessModel.circadianPhase(inputs: nightShift) == GoldenDay.at(day: 0, hour: -1.5))
    }

    @Test("W 从 W₀ 起按 τ_W 衰减，起床前钳为 W₀")
    func sleepInertiaDecays() {
        let inputs = GoldenDay.inputs()
        let w = { (hour: Double) in TwoProcessModel.components(at: GoldenDay.at(day: 0, hour: hour), inputs: inputs, s0: 0.09, parameters: p).w }
        #expect(w(7) == p.w0)
        #expect(isApproximatelyEqual(w(7.5), p.w0 / M_E, tolerance: 1e-12))
        #expect(w(6.5) == p.w0)
        #expect(w(10) < 0.001)
    }

    @Test("无运动时 E 恒为 0；长锻炼后 90 分钟衰减到 e⁻¹")
    func exerciseTerm() {
        let none = GoldenDay.inputs()
        for hour in stride(from: 7.0, through: 23.0, by: 0.5) {
            #expect(TwoProcessModel.components(at: GoldenDay.at(day: 0, hour: hour), inputs: none, s0: 0.09, parameters: p).e == 0)
        }
        let workout = GoldenDay.inputs(workoutEnd: GoldenDay.at(day: 0, hour: 10), workoutIntensity: .longOrHard)
        let e = { (hour: Double) in TwoProcessModel.components(at: GoldenDay.at(day: 0, hour: hour), inputs: workout, s0: 0.09, parameters: p).e }
        #expect(e(9.99) == 0)
        #expect(e(10) == p.e0LongOrHard)
        #expect(isApproximatelyEqual(e(11.5), p.e0LongOrHard / M_E, tolerance: 1e-12))
        #expect(isApproximatelyEqual(e(13), p.e0LongOrHard / (M_E * M_E), tolerance: 1e-12))
    }

    @Test("R = S + C + W + E + D；D = 0 时不加这一项（与 3.4.0 的 S + C + W + E 逐位相同）")
    func resistanceIsTheSum() {
        let inputs = GoldenDay.inputs(workoutEnd: GoldenDay.at(day: 0, hour: 9), workoutIntensity: .longOrHard)
        let t = GoldenDay.at(day: 0, hour: 9.5)
        let parts = TwoProcessModel.components(at: t, inputs: inputs, s0: 0.1, parameters: p)
        #expect(parts.d == 0)
        #expect(TwoProcessModel.resistance(at: t, inputs: inputs, s0: 0.1, parameters: p) == parts.s + parts.c + parts.w + parts.e)
        // 有睡眠债：R = (S + C + W + E) + D，D = κ·D_h。
        let indebted = GoldenDay.inputs(earlierNightHours: 6, nights: 15, workoutEnd: GoldenDay.at(day: 0, hour: 9), workoutIntensity: .longOrHard)
        let debtParts = TwoProcessModel.components(at: t, inputs: indebted, s0: 0.1, parameters: p)
        #expect(debtParts.d > 0)
        #expect(debtParts.d == p.sleepDebtKappa * SleepDebtTerm.debtHours(inputs: indebted))
        #expect(TwoProcessModel.resistance(at: t, inputs: indebted, s0: 0.1, parameters: p)
            == (debtParts.s + debtParts.c + debtParts.w + debtParts.e) + debtParts.d)
        // D 当天不变。
        for hour in stride(from: 7.0, through: 23.0, by: 1) {
            #expect(TwoProcessModel.components(at: GoldenDay.at(day: 0, hour: hour), inputs: indebted, s0: 0.1, parameters: p).d == debtParts.d)
        }
    }
}

// MARK: - 黄金算例

@Suite("黄金算例（规格 10.3：习惯起床 07:00、昨夜 8 h、无运动）")
struct GoldenExampleTests {

    private let p = ForecastParameters.initial

    @Test("黄金算例六个时刻的 R")
    func sixResistanceValues() {
        let inputs = GoldenDay.inputs()
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: p)
        let golden: [(hour: Double, r: Double)] = [(10, 0.22), (12, 0.28), (14.5, 0.34), (16.5, 0.32), (20, 0.35), (22, 0.50)]
        for (hour, expected) in golden {
            let r = TwoProcessModel.resistance(at: GoldenDay.at(day: 0, hour: hour), inputs: inputs, s0: s0, parameters: p)
            #expect(isApproximatelyEqual(r, expected, tolerance: 0.01), "\(hour):00 → \(r)")
        }
    }

    @Test("黄金算例天气序列：滞回下 晴→多云→雨；午后峰 0.337 < θ+h 不入雨（规格算例的六档是无滞回标的）")
    func weatherSequenceUnderHysteresis() {
        let inputs = GoldenDay.inputs()
        let timeline = GoldenDay.timeline(inputs)
        // 起床即晴（W₀ 0.10：R(07:00) ≈ 0.29 < θ−h）→ 11:25 多云（90 min 内 R 过 θ−h）→ 20:00 雨。
        let expected: [(hour: Double, weather: Weather)] = [
            (7, .clear), (11 + 25.0 / 60, .cloudy), (20, .rain),
        ]
        #expect(timeline.count == expected.count)
        for (transition, want) in zip(timeline, expected) {
            #expect(transition.weather == want.weather)
            #expect(isApproximatelyEqual(GoldenDay.hour(of: transition.at), want.hour, tolerance: 10.0 / 60), "\(want.weather) 应在 \(want.hour) ±10 min，实际 \(GoldenDay.hour(of: transition.at))")
        }
        // 算例六个时刻：10:00 晴、12:00 多云、20:00 与 22:00 雨与规格一致；14:30 与 16:30 在滞回下是多云。
        let at = { (hour: Double) in GoldenDay.weather(in: timeline, at: GoldenDay.at(day: 0, hour: hour)) }
        #expect(at(10) == .clear)
        #expect(at(12) == .cloudy)
        #expect(at(14.5) == .cloudy)
        #expect(at(16.5) == .cloudy)
        #expect(at(20) == .rain)
        #expect(at(22) == .rain)
        // 午后峰值确实过 θ 而不过 θ + h：这是「不入雨」的原因。
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: p)
        let afternoonPeak = stride(from: 13.0, through: 17.0, by: 5.0 / 60)
            .map { TwoProcessModel.resistance(at: GoldenDay.at(day: 0, hour: $0), inputs: inputs, s0: s0, parameters: p) }
            .max() ?? 0
        #expect(afternoonPeak > p.theta)
        #expect(afternoonPeak < p.theta + p.hysteresis)
        #expect(isApproximatelyEqual(afternoonPeak, 0.337, tolerance: 0.003))
    }
}

// MARK: - 性质测试（规格 13）

@Suite("精神预报性质测试（规格 13）")
struct ForecastPropertyTests {

    private let p = ForecastParameters.initial

    @Test("睡眠越少低谷越早越深")
    func lessSleepEarlierDeeperTrough() throws {
        var firstRain: [Double] = []
        var afternoon: [Double] = []
        for hours in [8.0, 5.0, 3.0] {
            let inputs = GoldenDay.inputs(lastNightHours: hours)
            let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: p)
            afternoon.append(TwoProcessModel.resistance(at: GoldenDay.at(day: 0, hour: 14.5), inputs: inputs, s0: s0, parameters: p))
            let entry = try #require(GoldenDay.firstRainEntry(in: GoldenDay.timeline(inputs)))
            firstRain.append(GoldenDay.hour(of: entry))
        }
        // 首次入雨单调提前：8 h 20:00、5 h ≈ 11:20（晚睡 02:00–07:00，S₀ 0.207）、3 h 起床即雨且整日不出。
        #expect(firstRain[0] > firstRain[1])
        #expect(firstRain[1] > firstRain[2])
        #expect(isApproximatelyEqual(firstRain[0], 20, tolerance: 10.0 / 60))
        #expect(isApproximatelyEqual(firstRain[1], 11 + 20.0 / 60, tolerance: 15.0 / 60))
        #expect(firstRain[2] == 7)
        // 14:30 的 R 单调升高：0.336 → 0.412 → 0.506（规格「昨夜 5 h → 14:30 ≈ 0.40」是按 S_bed 0.62 算的，晚睡使 S_bed 0.68）。
        #expect(afternoon[0] < afternoon[1])
        #expect(afternoon[1] < afternoon[2])
        #expect(isApproximatelyEqual(afternoon[1], 0.41, tolerance: 0.01))
    }

    @Test("起床越晚低谷越晚")
    func laterWakeLaterTrough() {
        let base = GoldenDay.timeline(GoldenDay.inputs(wakeHour: 7))
        let late = GoldenDay.timeline(GoldenDay.inputs(wakeHour: 9), fromHour: 9, toHour: 26)
        #expect(base.count == late.count)
        #expect(base.count >= 3)
        for (a, b) in zip(base, late) {
            #expect(a.weather == b.weather)
            #expect(isApproximatelyEqual(b.at.timeIntervalSince(a.at), 2 * 3_600, tolerance: 5 * 60))
        }
    }

    @Test("长或高强度锻炼后一两小时天气不给晴")
    func noClearRightAfterWorkout() {
        let workoutEnd = GoldenDay.at(day: 0, hour: 9)   // 黄金日 09:00 本是晴（R ≈ 0.21）
        let plain = GoldenDay.inputs()
        let exercised = GoldenDay.inputs(workoutEnd: workoutEnd, workoutIntensity: .longOrHard)
        let plainTimeline = GoldenDay.timeline(plain)
        let exercisedTimeline = GoldenDay.timeline(exercised)
        #expect(GoldenDay.weather(in: plainTimeline, at: workoutEnd) == .clear)
        #expect(GoldenDay.weather(in: exercisedTimeline, at: workoutEnd) == .rain)
        // 结束后 75 分钟内每一格都不是晴（长或高强度 E₀ 0.20 / τ_E 90 min 下雨持续到 10:25，10:30 多云）。
        for minutes in stride(from: 0, through: 75, by: 5) {
            let t = workoutEnd.addingTimeInterval(Double(minutes) * 60)
            #expect(GoldenDay.weather(in: exercisedTimeline, at: t) != .clear, "+\(minutes) min")
        }
        // 结束后两小时内，有运动的天气永远不比无运动的好（E ≥ 0 → R 更高 → 档位单调）。
        for minutes in stride(from: 0, through: 120, by: 5) {
            let t = workoutEnd.addingTimeInterval(Double(minutes) * 60)
            let with = GoldenDay.weather(in: exercisedTimeline, at: t)?.rank ?? -1
            let without = GoldenDay.weather(in: plainTimeline, at: t)?.rank ?? -1
            #expect(with >= without, "+\(minutes) min")
        }
    }

    @Test("睡满 7 小时以上的典型日，起床后 30 分钟内档位 ≠ 雨")
    func noRainRightAfterWakeOnTypicalDays() {
        // 晚睡型：就寝推迟、07:00 照常起床；7 h 起床时 R ≈ 0.32（多云）、8 h ≈ 0.29（晴），都 < θ + h。
        for hours in [7.0, 7.5, 8.0, 8.5, 9.0] {
            let timeline = GoldenDay.timeline(GoldenDay.inputs(lastNightHours: hours))
            for minutes in stride(from: 0, through: 30, by: 5) {
                let t = GoldenDay.at(day: 0, hour: 7).addingTimeInterval(Double(minutes) * 60)
                #expect(GoldenDay.weather(in: timeline, at: t) != .rain, "TST \(hours) h，起床后 \(minutes) min")
            }
        }
        // 注：比习惯时刻早 1 h 起床（23:00–06:00）落在体温最低点附近，C ≈ 0.15，7 h 起床时 R ≈ 0.37 仍入雨约 30 分钟——
        // 这是模型性质（早起撞上昼夜谷），不在「典型日」之内。
        // 对照：欠觉日（5 h）起床即雨——雨留给欠觉的日子。
        #expect(GoldenDay.timeline(GoldenDay.inputs(lastNightHours: 5)).first?.weather == .rain)
    }

    @Test("同一输入两次计算逐位相同")
    func deterministic() {
        let inputs = GoldenDay.inputs(lastNightHours: 6.5, nap: SleepEpisode(start: GoldenDay.at(day: -2, hour: 13), end: GoldenDay.at(day: -2, hour: 13.4)), workoutEnd: GoldenDay.at(day: 0, hour: 11.25))
        let first = GoldenDay.timeline(inputs)
        let second = GoldenDay.timeline(inputs)
        #expect(first == second)
        let s0a = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: p)
        let s0b = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: p)
        #expect(s0a.bitPattern == s0b.bitPattern)
        for hour in stride(from: 7.0, through: 24.0, by: 0.25) {
            let t = GoldenDay.at(day: 0, hour: hour)
            let a = TwoProcessModel.resistance(at: t, inputs: inputs, s0: s0a, parameters: p)
            let b = TwoProcessModel.resistance(at: t, inputs: inputs, s0: s0b, parameters: p)
            #expect(a.bitPattern == b.bitPattern)
        }
    }

    @Test("时刻表里的转换时刻单调递增且档位相邻变化")
    func transitionsAreMonotoneAndAdjacent() {
        let scenarios: [ForecastInputs] = [
            GoldenDay.inputs(),
            GoldenDay.inputs(lastNightHours: 5),
            GoldenDay.inputs(lastNightHours: 3),
            GoldenDay.inputs(lastNightHours: 6, workoutEnd: GoldenDay.at(day: 0, hour: 9)),
            GoldenDay.inputs(workoutEnd: GoldenDay.at(day: 0, hour: 17.5)),
            GoldenDay.inputs(wakeHour: 9, habitualWakeHour: 7),
            GoldenDay.inputs(wakeHour: 5.5, habitualWakeHour: 7.5, lastNightHours: 7),
        ]
        for inputs in scenarios {
            let timeline = GoldenDay.timeline(inputs, fromHour: 5, toHour: 30)
            #expect(!timeline.isEmpty)
            for (previous, next) in zip(timeline, timeline.dropFirst()) {
                #expect(next.at > previous.at)
                #expect(abs(next.weather.rank - previous.weather.rank) == 1, "\(previous.weather) → \(next.weather) @ \(GoldenDay.hour(of: next.at))")
            }
        }
    }
}

// MARK: - 三档判定与时刻表

@Suite("WeatherForecaster")
struct WeatherForecasterTests {

    private let p = ForecastParameters.initial

    @Test("滞回下同一输入不产生 5 分钟内的来回切换")
    func hysteresisPreventsFlapping() {
        // 在 θ 附近注入 ±0.01 抖动：R 序列 θ+0.01, θ−0.01, θ+0.01, …；每一格的窗就是从该格起的后续序列。
        let jitter = (0..<60).map { p.theta + ($0.isMultiple(of: 2) ? 0.01 : -0.01) }
        func run(from start: Weather?) -> [Weather] {
            var previous = start
            var states: [Weather] = []
            for index in 0..<(jitter.count - 18) {
                let window = Array(jitter[index..<(index + 19)])
                let state = WeatherForecaster.classify(window: window, previous: previous, parameters: p)
                states.append(state)
                previous = state
            }
            return states
        }
        let fromNothing = run(from: nil)
        #expect(Set(fromNothing) == [.cloudy])
        let fromRain = run(from: .rain)
        #expect(Set(fromRain) == [.rain])
        // 抖动幅度超过滞回时才会切换（对照：±0.03）。
        let wide = (0..<40).map { p.theta + ($0.isMultiple(of: 2) ? 0.03 : -0.03) }
        var previous: Weather? = nil
        var changes = 0
        for index in 0..<(wide.count - 18) {
            let state = WeatherForecaster.classify(window: Array(wide[index..<(index + 19)]), previous: previous, parameters: p)
            if state != previous { changes += 1 }
            previous = state
        }
        #expect(changes > 1)
    }

    @Test("classify：进入 θ+h、退出 θ−h、退出先落多云、晴看整窗")
    func classifyRules() {
        let calm = [Double](repeating: 0.20, count: 19)
        #expect(WeatherForecaster.classify(window: calm, previous: nil, parameters: p) == .clear)
        // 阈值两侧各留 0.001（θ ± h 的浮点和不精确到最后一位，真实 R 不会恰好落在阈值上）。
        #expect(WeatherForecaster.classify(window: [0.351] + calm.dropFirst(), previous: nil, parameters: p) == .rain)
        #expect(WeatherForecaster.classify(window: [0.349] + calm.dropFirst(), previous: nil, parameters: p) == .cloudy)
        #expect(WeatherForecaster.classify(window: [0.311] + calm.dropFirst(), previous: nil, parameters: p) == .cloudy)
        #expect(WeatherForecaster.classify(window: [0.309] + calm.dropFirst(), previous: nil, parameters: p) == .clear)
        #expect(WeatherForecaster.classify(window: calm.dropLast() + [0.311], previous: nil, parameters: p) == .cloudy)
        #expect(WeatherForecaster.classify(window: [0.311] + calm.dropFirst(), previous: .rain, parameters: p) == .rain)
        #expect(WeatherForecaster.classify(window: [0.309] + calm.dropFirst(), previous: .rain, parameters: p) == .cloudy)
        #expect(WeatherForecaster.classify(window: calm, previous: .rain, parameters: p) == .cloudy)
        #expect(WeatherForecaster.classify(window: calm, previous: .cloudy, parameters: p) == .clear)
        #expect(WeatherForecaster.classify(window: [], previous: nil, parameters: p) == .cloudy)
    }

    @Test("晴需要未来 90 分钟都低于 θ−h：85 分钟后越阈 → 多云")
    func clearNeedsTheWholeWindow() {
        let now = GoldenDay.at(day: 0, hour: 9)   // 黄金日 09:00–10:30 的底 R ≈ 0.21–0.23
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: GoldenDay.inputs(), parameters: p)
        let plain = GoldenDay.inputs()
        #expect(WeatherForecaster.weather(at: now, previous: nil, inputs: plain, s0: s0, parameters: p) == .clear)
        // 85 分钟后长锻炼结束 → 那一格 R 跳到 ≈ 0.41 ≥ θ−h → 现在只能多云。
        let crossAt85 = GoldenDay.inputs(workoutEnd: now.addingTimeInterval(85 * 60), workoutIntensity: .longOrHard)
        #expect(WeatherForecaster.weather(at: now, previous: nil, inputs: crossAt85, s0: s0, parameters: p) == .cloudy)
        // 95 分钟后才越阈 → 窗内全低 → 晴。
        let crossAt95 = GoldenDay.inputs(workoutEnd: now.addingTimeInterval(95 * 60), workoutIntensity: .longOrHard)
        #expect(WeatherForecaster.weather(at: now, previous: nil, inputs: crossAt95, s0: s0, parameters: p) == .clear)
        // 窗的栅格：90 min / 5 min → 19 个采样点，含端点。
        let evaluator = TwoProcessModel.Evaluator(inputs: plain, s0: s0, parameters: p)
        #expect(WeatherForecaster.windowSamples(from: now, evaluator: evaluator, parameters: p).count == 19)
    }

    @Test("timeline 只输出变化点且首点总输出")
    func timelineEmitsChangesOnly() {
        let inputs = GoldenDay.inputs(lastNightHours: 5, workoutEnd: GoldenDay.at(day: 0, hour: 15))
        let start = GoldenDay.at(day: 0, hour: 7)
        let end = GoldenDay.at(day: 0, hour: 24)
        let step = SceneConstants.Forecast.timelineStep
        let timeline = WeatherForecaster.timeline(from: start, until: end, step: step, inputs: inputs, parameters: p)
        #expect(timeline.first?.at == start)
        for (a, b) in zip(timeline, timeline.dropFirst()) {
            #expect(a.weather != b.weather)
        }
        // 逐格重放 weather(at:previous:) 与时刻表一致，且每个转换点都落在栅格上。
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: p)
        var previous: Weather?
        var replay: [WeatherTransition] = []
        var index = 0
        while true {
            let t = start.addingTimeInterval(Double(index) * step)
            if t > end { break }
            let w = WeatherForecaster.weather(at: t, previous: previous, inputs: inputs, s0: s0, parameters: p)
            if w != previous { replay.append(WeatherTransition(at: t, weather: w)) }
            previous = w
            index += 1
        }
        #expect(replay == timeline)
        // 整日不变（3 h 睡眠整日雨）→ 只有首点。
        let allRain = GoldenDay.timeline(GoldenDay.inputs(lastNightHours: 3))
        #expect(allRain == [WeatherTransition(at: start, weather: .rain)])
        // 起点等于终点 → 只有首点；step ≤ 0 或终点在起点前 → 空。
        #expect(WeatherForecaster.timeline(from: start, until: start, step: step, inputs: inputs, parameters: p).count == 1)
        #expect(WeatherForecaster.timeline(from: start, until: end, step: 0, inputs: inputs, parameters: p).isEmpty)
        #expect(WeatherForecaster.timeline(from: end, until: start, step: step, inputs: inputs, parameters: p).isEmpty)
    }

    @Test("时刻表与逐格 weather(at:) 重放逐位一致：起点带亚秒、跨 2^30 秒指数段、步长等于 / 不等于晴窗栅格")
    func timelineMatchesPerPointReplayAcrossGrids() {
        /// 逐格调 `weather(at:previous:)` 重放一张时刻表（每点各自求 19 个晴窗采样，不共用）。
        func replay(from start: Date, until end: Date, step: TimeInterval, inputs: ForecastInputs) -> [WeatherTransition] {
            let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: p)
            var previous: Weather?
            var result: [WeatherTransition] = []
            var index = 0
            while true {
                let t = start.addingTimeInterval(Double(index) * step)
                if t > end { break }
                let w = WeatherForecaster.weather(at: t, previous: previous, inputs: inputs, s0: s0, parameters: p)
                if w != previous { result.append(WeatherTransition(at: t, weather: w)) }
                previous = w
                index += 1
            }
            return result
        }
        let grid = SceneConstants.Forecast.timelineStep
        for fraction in [0, 0.456, 133.789] as [TimeInterval] {
            for lastNight in [5.0, 6.5, 8.0] {
                let base = GoldenDay.inputs(lastNightHours: lastNight, workoutEnd: GoldenDay.at(day: 0, hour: 15))
                let wake = base.wakeTime.addingTimeInterval(fraction)
                let inputs = ForecastInputs(
                    episodes: base.episodes, wakeTime: wake, habitualWakeSecondsOfDay: base.habitualWakeSecondsOfDay,
                    lastWorkoutEnd: base.lastWorkoutEnd, timezoneOffset: base.timezoneOffset, usesSteadyStateStart: false
                )
                for step in [grid, 2 * grid, 0.5 * grid, 450] {
                    let end = wake.addingTimeInterval(16 * 3_600)
                    let timeline = WeatherForecaster.timeline(from: wake, until: end, step: step, inputs: inputs, parameters: p)
                    #expect(timeline == replay(from: wake, until: end, step: step, inputs: inputs), "fraction \(fraction) night \(lastNight) step \(step)")
                }
            }
        }
        // 起点在参考日期起 2^30 秒之前 50 分钟：窗口采样跨过二进制指数段边界，末位可能与栅格点不同的那几个采样退回直接求值。
        let edge = Date(timeIntervalSinceReferenceDate: 1_073_741_824 - 3_000.25)
        let edgeInputs = ForecastInputs(
            episodes: [SleepEpisode(start: edge.addingTimeInterval(-8 * 3_600), end: edge)], wakeTime: edge,
            habitualWakeSecondsOfDay: 25_200, lastWorkoutEnd: nil, timezoneOffset: 0, usesSteadyStateStart: false
        )
        let edgeEnd = edge.addingTimeInterval(4 * 3_600)
        #expect(WeatherForecaster.timeline(from: edge, until: edgeEnd, step: grid, inputs: edgeInputs, parameters: p)
            == replay(from: edge, until: edgeEnd, step: grid, inputs: edgeInputs))
    }

    @Test("E 可单独求：exerciseRecovery 与 components(at:).e 逐位相同，与 S₀、相位无关；E₀ 按类别")
    func exerciseRecoveryMatchesComponent() {
        let workout = GoldenDay.at(day: 0, hour: 15)
        var refreshing = p
        refreshing.e0General = -0.15
        for intensity in [WorkoutIntensity.longOrHard, .general, nil] {
            let inputs = GoldenDay.inputs(lastNightHours: 6, workoutEnd: workout, workoutIntensity: intensity)
            for parameters in [p, refreshing] {
                for hour in stride(from: 14.0, through: 20.0, by: 0.25) {
                    let t = GoldenDay.at(day: 0, hour: hour)
                    let e = TwoProcessModel.exerciseRecovery(at: t, lastWorkoutEnd: workout, intensity: intensity, parameters: parameters)
                    #expect(e == TwoProcessModel.components(at: t, inputs: inputs, s0: 0.3, parameters: parameters).e)
                    #expect(e == TwoProcessModel.components(at: t, inputs: inputs, s0: 0.9, parameters: parameters).e)
                }
            }
        }
        #expect(TwoProcessModel.exerciseRecovery(at: workout, lastWorkoutEnd: nil, intensity: .longOrHard, parameters: p) == 0)
        #expect(TwoProcessModel.exerciseRecovery(at: workout.addingTimeInterval(-1), lastWorkoutEnd: workout, intensity: .longOrHard, parameters: p) == 0)
        #expect(TwoProcessModel.exerciseRecovery(at: workout, lastWorkoutEnd: workout, intensity: .longOrHard, parameters: p) == p.e0LongOrHard)
        #expect(TwoProcessModel.exerciseRecovery(at: workout, lastWorkoutEnd: workout, intensity: .general, parameters: refreshing) == -0.15)
        #expect(TwoProcessModel.exerciseRecovery(at: workout, lastWorkoutEnd: workout, intensity: nil, parameters: refreshing) == -0.15)
    }

    @Test("ForecastInputs / Parameters Codable 往返")
    func codableRoundTrip() throws {
        let inputs = GoldenDay.inputs(lastNightHours: 6, nap: SleepEpisode(start: GoldenDay.at(day: -1, hour: 13), end: GoldenDay.at(day: -1, hour: 13.5)), workoutEnd: GoldenDay.at(day: 0, hour: 18))
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        #expect(try decoder.decode(ForecastInputs.self, from: encoder.encode(inputs)) == inputs)
        var parameters = ForecastParameters.initial
        parameters.theta = 0.31
        parameters.a12 = 0.12
        #expect(try decoder.decode(ForecastParameters.self, from: encoder.encode(parameters)) == parameters)
        #expect(try decoder.decode(ForecastParameters.self, from: encoder.encode(ForecastParameters.initial)) == .initial)
        let transitions = GoldenDay.timeline(inputs)
        #expect(try decoder.decode([WeatherTransition].self, from: encoder.encode(transitions)) == transitions)
        #expect(try decoder.decode(Weather.self, from: encoder.encode(Weather.rain)) == .rain)
        #expect(Weather.allCases.map(\.rank) == [0, 1, 2])
    }
}
