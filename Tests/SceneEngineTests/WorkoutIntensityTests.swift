import Foundation
import Testing
@testable import SceneEngine

/// 运动后项分两类（阶段 7 Task 26，裁定 R-P7-32、R-P7-F3；审计第 9 项、缺陷 15）。
@Suite("E 分两类：长或高强度 +0.20 固定，一般锻炼初值 0、可学成提神")
struct WorkoutIntensityTests {

    private let p = ForecastParameters.initial

    @Test("时长 ≥ 60 分钟算长；zone 4–5 ≥ 10 分钟算高强度（边界含等号）")
    func classifyBoundaries() {
        let minute: TimeInterval = 60
        #expect(WorkoutIntensity.classify(duration: 59 * minute + 59, highIntensitySeconds: nil) == .general)
        #expect(WorkoutIntensity.classify(duration: 60 * minute, highIntensitySeconds: nil) == .longOrHard)
        #expect(WorkoutIntensity.classify(duration: 30 * minute, highIntensitySeconds: 9 * minute + 59) == .general)
        #expect(WorkoutIntensity.classify(duration: 30 * minute, highIntensitySeconds: 10 * minute) == .longOrHard)
        #expect(WorkoutIntensity.classify(duration: 0, highIntensitySeconds: nil) == .general)
    }

    @Test("zone 4–5 ≥ 10 分算高强度：区间合计 4 + 5，区间不可用 → nil（只看时长）")
    func highIntensityFromZones() {
        #expect(WorkoutIntensity.highIntensitySeconds(zoneDurations: [0, 300, 300, 300, 300, 300]) == 600)
        #expect(WorkoutIntensity.highIntensitySeconds(zoneDurations: [0, 0, 0, 0, 480]) == 480, "只有到 zone 4 的区间")
        #expect(WorkoutIntensity.highIntensitySeconds(zoneDurations: [0, 900, 900, 0, 0, 0]) == 0)
        #expect(WorkoutIntensity.highIntensitySeconds(zoneDurations: []) == nil)
        #expect(WorkoutIntensity.highIntensitySeconds(zoneDurations: [0, 0, 0, 0, 0, 0]) == nil)
        #expect(WorkoutIntensity.highIntensitySeconds(zoneDurations: [0, -1, 0, 0, 600, 0]) == nil)
        #expect(WorkoutIntensity.highIntensitySeconds(zoneDurations: [0, .nan, 0, 0, 600, 0]) == nil)
        let hard = WorkoutIntensity.highIntensitySeconds(zoneDurations: [0, 600, 600, 300, 400, 200])
        #expect(WorkoutIntensity.classify(duration: 35 * 60, highIntensitySeconds: hard) == .longOrHard)
        let easy = WorkoutIntensity.highIntensitySeconds(zoneDurations: [0, 600, 600, 300, 300, 200])
        #expect(WorkoutIntensity.classify(duration: 35 * 60, highIntensitySeconds: easy) == .general)
    }

    @Test("一般锻炼 E₀ = 0 → 运动后不加阻力：R 与时刻表与没有运动逐位相同（没有类别的旧标签同）")
    func generalWorkoutAddsNothing() {
        let plain = GoldenDay.inputs()
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: plain, parameters: p)
        for intensity in [WorkoutIntensity.general, nil] {
            let exercised = GoldenDay.inputs(workoutEnd: GoldenDay.at(day: 0, hour: 9), workoutIntensity: intensity)
            #expect(GoldenDay.timeline(exercised) == GoldenDay.timeline(plain))
            for hour in stride(from: 9.0, through: 12, by: 0.25) {
                let t = GoldenDay.at(day: 0, hour: hour)
                #expect(TwoProcessModel.resistance(at: t, inputs: exercised, s0: s0, parameters: p).bitPattern
                    == TwoProcessModel.resistance(at: t, inputs: plain, s0: s0, parameters: p).bitPattern)
                #expect(TwoProcessModel.components(at: t, inputs: exercised, s0: s0, parameters: p).e == 0)
            }
            // 09:00 本是晴，运动后照样晴。
            #expect(GoldenDay.weather(in: GoldenDay.timeline(exercised), at: GoldenDay.at(day: 0, hour: 9.5)) == .clear)
        }
    }

    @Test("长锻炼 E₀ = +0.20：结束那一刻 E = 0.20、入雨，≥ 75 分钟不给晴；不随个人参数的一般 E₀ 变")
    func longWorkoutKeepsTheDip() {
        let end = GoldenDay.at(day: 0, hour: 9)
        let hard = GoldenDay.inputs(workoutEnd: end, workoutIntensity: .longOrHard)
        #expect(TwoProcessModel.components(at: end, inputs: hard, s0: 0.09, parameters: p).e == 0.20)
        var refreshing = p
        refreshing.e0General = -0.2
        #expect(TwoProcessModel.components(at: end, inputs: hard, s0: 0.09, parameters: refreshing).e == 0.20, "长或高强度不校准")
        let timeline = GoldenDay.timeline(hard)
        #expect(GoldenDay.weather(in: timeline, at: end) == .rain)
        for minutes in stride(from: 0, through: 75, by: 5) {
            #expect(GoldenDay.weather(in: timeline, at: end.addingTimeInterval(Double(minutes) * 60)) != .clear, "+\(minutes) min")
        }
    }

    @Test("网格可取负 E₀，负值时运动后更晴：天气档处处不比没有运动差，且有一段由多云转晴")
    func negativeGeneralE0Brightens() {
        var refreshing = p
        refreshing.e0General = SceneConstants.Forecast.Calibration.e0GeneralGrid.range.lowerBound   // −0.2
        #expect(refreshing.e0General == -0.2)
        // 黄金日 11:25 转多云；11:30 结束一次一般锻炼。
        let end = GoldenDay.at(day: 0, hour: 11.5)
        let plain = GoldenDay.timeline(GoldenDay.inputs(), parameters: refreshing)
        let exercised = GoldenDay.timeline(GoldenDay.inputs(workoutEnd: end, workoutIntensity: .general), parameters: refreshing)
        var brighter = 0
        for minutes in stride(from: 0, through: 180, by: 5) {
            let t = end.addingTimeInterval(Double(minutes) * 60)
            let with = GoldenDay.weather(in: exercised, at: t)?.rank ?? -1
            let without = GoldenDay.weather(in: plain, at: t)?.rank ?? -1
            #expect(with <= without, "+\(minutes) min")
            if with < without { brighter += 1 }
        }
        #expect(brighter > 0, "负的 E₀ 确实让运动后更晴")
        #expect(GoldenDay.weather(in: plain, at: end) == .cloudy)
        #expect(GoldenDay.weather(in: exercised, at: end.addingTimeInterval(5 * 60)) == .clear)
    }
}
