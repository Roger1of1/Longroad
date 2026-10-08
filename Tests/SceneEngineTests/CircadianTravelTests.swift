import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// 跨时区之后的相位过渡（规格 10.3「TRAVEL 期间相位按标签持续天数线性过渡到新时区的习惯起床时刻」，SceneEngine 3.6.0）。
@Suite("精神预报：TRAVEL 相位过渡（CircadianTravel）")
struct CircadianTravelTests {

    private static let hour: TimeInterval = 3_600
    private static let day: TimeInterval = 86_400

    /// 第 `endDay` 天当地 07:00 醒来的一夜（8 小时），偏移 `offsetHours`。`endDay` 按 UTC 日数，醒来时刻 = 当地 07:00。
    private static func night(endDay: Int, offsetHours: Double, isNap: Bool = false, id: String? = nil) -> SleepRecord {
        let offset = offsetHours * hour
        let end = Date(timeIntervalSince1970: Double(endDay) * day + 7 * hour - offset)
        return SleepRecord(
            sleepID: SleepID(id ?? "n\(endDay)"), start: end.addingTimeInterval(-8 * hour), end: end, timezoneOffset: offset,
            isNap: isNap, scoreState: .scored, totalSleepTime: nil, remTime: nil, slowWaveTime: nil, awakeTime: nil,
            respiratoryRate: nil, sleepNeeded: nil, updatedAt: end
        )
    }

    /// 第 0…`travelDay − 1` 夜在 `from`，第 `travelDay`… 夜在 `to`（整数小时偏移），到第 `lastDay` 夜。
    private static func trip(from: Double, to: Double, travelDay: Int, lastDay: Int) -> [SleepRecord] {
        var sleeps: [SleepRecord] = []
        for endDay in 0...lastDay {
            sleeps.append(night(endDay: endDay, offsetHours: endDay < travelDay ? from : to))
        }
        return sleeps
    }

    @Test("落后量折到 (−12 h, 12 h]：+14 h 与 −10 h 同一钟面；起点之前整段、中间线性、走完为 0")
    func wrappingAndLinearDecay() {
        #expect(CircadianTravel.wrapped(14 * Self.hour) == -10 * Self.hour)
        #expect(CircadianTravel.wrapped(-14 * Self.hour) == 10 * Self.hour)
        #expect(CircadianTravel.wrapped(12 * Self.hour) == 12 * Self.hour)
        #expect(CircadianTravel.wrapped(-12 * Self.hour) == 12 * Self.hour)
        #expect(CircadianTravel.wrapped(26 * Self.hour) == 2 * Self.hour)
        #expect(CircadianTravel.wrapped(-5 * Self.hour) == -5 * Self.hour)

        let start = Date(timeIntervalSince1970: 1_000_000)
        let travel = CircadianTravel(start: start, initialLag: 8 * Self.hour, transitionDays: 4)
        #expect(travel.remainingLag(at: start.addingTimeInterval(-Self.day)) == 8 * Self.hour)
        #expect(travel.remainingLag(at: start) == 8 * Self.hour)
        #expect(travel.remainingLag(at: start.addingTimeInterval(Self.day)) == 6 * Self.hour)
        #expect(travel.remainingLag(at: start.addingTimeInterval(2 * Self.day)) == 4 * Self.hour)
        #expect(travel.remainingLag(at: start.addingTimeInterval(4 * Self.day)) == 0)
        #expect(travel.remainingLag(at: start.addingTimeInterval(9 * Self.day)) == 0)
        #expect(!travel.isFinished(at: start.addingTimeInterval(3.9 * Self.day)))
        #expect(travel.isFinished(at: start.addingTimeInterval(4 * Self.day)))
    }

    @Test("东飞 +8 h：持续天数按 TRAVEL 标签（每时区 1 天、封顶 7 天），起点 = 第一段新偏移的醒来，落后 +8 h；西飞 −6 h：3 天、−6 h")
    func detectsEastAndWest() throws {
        let east = Self.trip(from: 0, to: 8, travelDay: 5, lastDay: 6)
        let travel = try #require(CircadianTravel.current(sleeps: east, wakeTime: east[6].end))
        #expect(travel.start == east[5].end)
        #expect(travel.initialLag == 8 * Self.hour)
        #expect(travel.transitionDays == ContextLabeler.travelDurationDays(offsetChangeSeconds: 8 * Self.hour))
        #expect(travel.transitionDays == 7)

        let west = Self.trip(from: 2, to: -4, travelDay: 3, lastDay: 4)
        let westward = try #require(CircadianTravel.current(sleeps: west, wakeTime: west[4].end))
        #expect(westward.initialLag == -6 * Self.hour)
        #expect(westward.transitionDays == 3)
        #expect(westward.start == west[3].end)

        // 落地当天（第一段新偏移就是今晨的睡眠）：进度 0，整段落后。
        let firstMorning = try #require(CircadianTravel.current(sleeps: Array(east.prefix(6)), wakeTime: east[5].end))
        #expect(firstMorning.remainingLag(at: east[5].end) == 8 * Self.hour)
    }

    @Test("没有跨时区、只差 1 小时（夏令时）、过渡已走完 → nil；小睡的偏移不算；输入顺序不影响")
    func noTravelCases() {
        let home = Self.trip(from: 8, to: 8, travelDay: 3, lastDay: 6)
        #expect(CircadianTravel.current(sleeps: home, wakeTime: home[6].end) == nil)

        let dst = Self.trip(from: 1, to: 2, travelDay: 3, lastDay: 6)
        #expect(CircadianTravel.current(sleeps: dst, wakeTime: dst[6].end) == nil)

        // 西飞 −6 h 走 3 天：第 3 夜落地，第 6 天早晨正好走完。
        let west = Self.trip(from: 2, to: -4, travelDay: 3, lastDay: 6)
        #expect(CircadianTravel.current(sleeps: west, wakeTime: west[5].end) != nil)
        #expect(CircadianTravel.current(sleeps: west, wakeTime: west[6].end) == nil)

        // 白天在另一个时区打的小睡不开过渡。
        let nap = Self.night(endDay: 5, offsetHours: -5, isNap: true, id: "nap")
        #expect(CircadianTravel.current(sleeps: home + [nap], wakeTime: home[6].end) == nil)

        let east = Self.trip(from: 0, to: 8, travelDay: 5, lastDay: 6)
        #expect(CircadianTravel.current(sleeps: east.reversed(), wakeTime: east[6].end)
            == CircadianTravel.current(sleeps: east, wakeTime: east[6].end))
        // 醒来时刻晚于 `wakeTime` 的睡眠不看（还没发生）。
        #expect(CircadianTravel.current(sleeps: east, wakeTime: east[4].end) == nil)
    }

    @Test("多段行程：上一段没走完的落后量带进下一段，天数取剩下的与新一段的较大者（同 TRAVEL 标签的倒计时）")
    func chainedLegs() throws {
        // 第 2 夜东飞 +6 h（6 天），第 5 夜再西飞 −6 h 回家（3 天）：两次醒来都是各自当地的 07:00，相隔 3.25 天，
        // 第一段还剩 6 × (1 − 3.25/6) = 2.75 小时没调过来 → 落后 2.75 − 6 = −3.25 h，天数取 max(3, 6 − 3.25) = 3。
        var sleeps: [SleepRecord] = []
        for endDay in 0...6 {
            let offset: Double = (2...4).contains(endDay) ? 6 : 0
            sleeps.append(Self.night(endDay: endDay, offsetHours: offset))
        }
        let travel = try #require(CircadianTravel.current(sleeps: sleeps, wakeTime: sleeps[6].end))
        #expect(travel.start == sleeps[5].end)
        let firstLegElapsed = sleeps[5].end.timeIntervalSince(sleeps[2].end) / Self.day
        let carried = 6 * Self.hour * (1 - firstLegElapsed / 6)
        #expect(abs(travel.initialLag - (carried - 6 * Self.hour)) < 1e-6)
        #expect(travel.transitionDays == max(3, 6 - firstLegElapsed))
    }

    @Test("两过程模型：有过渡时 φ₂₄ 加上起床那一刻剩下的落后量；走完或没有时与新时区的习惯起床逐位相同；东飞第一天午后更容易入雨")
    func phaseShiftsWithLag() {
        let settled = GoldenDay.inputs()
        let settledPhase = TwoProcessModel.circadianPhase(inputs: settled)

        let start = settled.wakeTime.addingTimeInterval(-Self.day)
        func with(_ travel: CircadianTravel?) -> ForecastInputs {
            ForecastInputs(
                episodes: settled.episodes, wakeTime: settled.wakeTime, habitualWakeSecondsOfDay: settled.habitualWakeSecondsOfDay,
                lastWorkoutEnd: nil, timezoneOffset: settled.timezoneOffset, usesSteadyStateStart: false, travel: travel
            )
        }
        let halfway = with(CircadianTravel(start: start, initialLag: 8 * Self.hour, transitionDays: 2))
        #expect(TwoProcessModel.circadianPhase(inputs: halfway) == settledPhase.addingTimeInterval(4 * Self.hour))
        let finished = with(CircadianTravel(start: start, initialLag: 8 * Self.hour, transitionDays: 1))
        #expect(TwoProcessModel.circadianPhase(inputs: finished) == settledPhase)
        #expect(TwoProcessModel.circadianPhase(inputs: with(nil)) == settledPhase)

        // 东飞 +8 h 的第一天：身体钟的最低点（习惯起床 − 2 h）落在当地 13:00，午后的阻力比已经倒过来的人高。
        let landed = with(CircadianTravel(start: settled.wakeTime, initialLag: 8 * Self.hour, transitionDays: 7))
        let afternoon = GoldenDay.at(day: 0, hour: 13)
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: settled, parameters: .initial)
        let travelR = TwoProcessModel.resistance(at: afternoon, inputs: landed, s0: s0, parameters: .initial)
        let settledR = TwoProcessModel.resistance(at: afternoon, inputs: settled, s0: s0, parameters: .initial)
        #expect(travelR > settledR)
        let travelC = TwoProcessModel.components(at: afternoon, inputs: landed, s0: s0, parameters: .initial).c
        #expect(abs(travelC - ForecastParameters.initial.a24 - ForecastParameters.initial.a12 * cos(2 * .pi * -9.5 / 12)) < 1e-9,
                "身体钟的 φ₂₄ 正好落在 13:00：A₂₄ 分量取峰值")
    }

    @Test("ForecastInputs：没有过渡时不编码 travel 键（旧标签的字节不变）；有过渡时往返相等")
    func codable() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let plain = GoldenDay.inputs()
        let json = try #require(String(data: try encoder.encode(plain), encoding: .utf8))
        #expect(!json.contains("travel"))

        let travelling = ForecastInputs(
            episodes: plain.episodes, wakeTime: plain.wakeTime, habitualWakeSecondsOfDay: plain.habitualWakeSecondsOfDay,
            lastWorkoutEnd: nil, timezoneOffset: plain.timezoneOffset, usesSteadyStateStart: false,
            travel: CircadianTravel(start: plain.wakeTime, initialLag: -3 * Self.hour, transitionDays: 1.5)
        )
        let decoded = try JSONDecoder().decode(ForecastInputs.self, from: try encoder.encode(travelling))
        #expect(decoded == travelling)
    }
}
