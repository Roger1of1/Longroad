import Foundation
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures

@Suite("动作参数 N / X / M（规格 8.2；R-A7、R-A10）")
struct ActionParameterTests {

    static func walk(_ days: [ActionDay], age: Double = 40, scoredNights: Int = 200) -> Int {
        guard let today = days.last else { return -1 }
        return ActionParameterCalculator.walkMinutes(
            today: today, history: Array(days.dropLast()), ageYears: age, scoredNights: scoredNights
        )
    }

    static func bedtime(_ days: [ActionDay]) -> Int? {
        guard let today = days.last else { return nil }
        return ActionParameterCalculator.bedtime(today: today, history: Array(days.dropLast()))
    }

    @Test("N 黄金值：打分夜 89 → 25；中位 5,200 → 30；8,500 → 15；2,000 → 45；≥ 60 岁目标 6,000")
    func walkMinutesGolden() {
        let t = 100
        func typical(_ steps: Double) -> [ActionDay] {
            F.series((t - 27)...t) { _, draft in draft.steps = steps }
        }
        // 打分夜 < 90：恒 25（R-A7），不看典型步数。
        #expect(Self.walk(typical(5_200), scoredNights: 89) == 25)
        #expect(Self.walk(typical(5_200), scoredNights: 90) == 30)
        // 缺口 2,800 → 28 分钟 → 向上取到 5 的倍数 30。
        #expect(Self.walk(typical(5_200)) == 30)
        // 已达标：缺口 ≤ 0 取下限 15；缺口很小也截到 15。
        #expect(Self.walk(typical(8_500)) == 15)
        #expect(Self.walk(typical(8_000)) == 15)
        #expect(Self.walk(typical(7_500)) == 15)
        // 缺口 6,000 → 60 → 截到 45。
        #expect(Self.walk(typical(2_000)) == 45)
        // 恰为 5 的倍数不再进位：缺口 2,500 → 25。
        #expect(Self.walk(typical(5_500)) == 25)
        // ≥ 60 岁目标 6,000：典型 4,000 → 缺口 2,000 → 20（< 60 岁同一典型步数是 40）。
        #expect(Self.walk(typical(4_000), age: 65) == 20)
        #expect(Self.walk(typical(4_000), age: 59) == 40)
        #expect(Self.walk(typical(6_500), age: 60) == 15)

        // 典型步数 = [t − 27, t] 非 TRAVEL 日的中位：14 个 TRAVEL 日的 100 步不入（入了中位就成 2,650 → 45）。
        let withTravel = F.series((t - 27)...t) { index, draft in
            if index % 2 == 0 {
                draft.steps = 100
                draft.labels = [.travel]
            } else {
                draft.steps = 5_200
            }
        }
        #expect(Self.walk(withTravel) == 30)
        let quantities = F.evaluate(withTravel).quantities
        #expect(isApproximatelyEqual(quantities.typicalSteps, 5_200))
        // 样本 < 14：取冷启动值 25。
        let sparse = F.replacing(withTravel, at: t - 1) { $0.steps = nil }
        #expect(Self.walk(sparse) == 25)
        #expect(F.evaluate(sparse).quantities.typicalSteps == nil)
        // 窗外（更早）的日子不算。
        let old = F.series((t - 60)...(t - 28)) { _, draft in draft.steps = 100 }
        #expect(Self.walk(old + typical(5_200)) == 30)
    }

    @Test("The walk's length from a typical day and an age alone is the one the full rule gives; the goal is 8,000, and 6,000 from sixty")
    func walkFromATypicalDay() {
        let t = 100
        for typical: Double in [2_000, 4_000, 5_200, 5_500, 7_500, 8_000, 8_500] {
            let days = F.series((t - 27)...t) { _, draft in draft.steps = typical }
            for age: Double in [40, 59, 60, 65] {
                #expect(ActionParameterCalculator.walkMinutes(typicalSteps: typical, ageYears: age) == Self.walk(days, age: age))
            }
        }
        #expect(ActionParameterCalculator.walkGoal(ageYears: 59) == 8_000)
        #expect(ActionParameterCalculator.walkGoal(ageYears: 60) == 6_000)
    }

    @Test("X 黄金值：中点中位 03:15、TST 中位 7 h 20 min → 00:05 → 00:00（并列取早的格另测 23:45 → 23:30）；TRAVEL 夜按各自当地钟点")
    func bedtimeGolden() {
        let t = 100
        // 在床 8 h、23:15 入睡 → 中点 03:15；TST 7 h 20 min → 03:15 − 3:40 + 0:30 = 00:05 → 最近的格 00:00。
        let days = F.series((t - 59)...t) { _, draft in
            draft.onset = 23 * 60 + 15
            draft.inBed = F.duration(hours: 8)
            draft.tst = F.duration(hours: 7, minutes: 20)
        }
        #expect(days.last?.lastNight?.localMidpointMinute == 3 * 60 + 15)
        #expect(Self.bedtime(days) == 0)

        // 并列取早：中点 03:00、TST 7.5 h → 03:00 − 3:45 + 0:30 = 23:45，在 23:30 与 00:00 正中 → 23:30。
        let tie = F.series((t - 59)...t) { _, draft in
            draft.onset = 23 * 60
            draft.inBed = F.duration(hours: 8)
            draft.tst = F.duration(hours: 7, minutes: 30)
        }
        #expect(Self.bedtime(tie) == 23 * 60 + 30)
        // 结果落在 [0, 1440)：中点 01:00、TST 8 h → 01:00 − 4:00 + 0:30 = 21:30。
        let wrapped = F.series((t - 59)...t) { _, draft in
            draft.onset = 21 * 60
            draft.inBed = F.duration(hours: 8)
            draft.tst = F.duration(hours: 8)
        }
        #expect(Self.bedtime(wrapped) == 21 * 60 + 30)

        // TRAVEL：一半的夜在东京（+09:00）、洛杉矶（−07:00），当地钟点同为 23:15 入睡——各夜按自己的偏移算，X 仍是当地 00:00。
        let travel = F.series((t - 59)...t) { index, draft in
            draft.onset = 23 * 60 + 15
            draft.inBed = F.duration(hours: 8)
            draft.tst = F.duration(hours: 7, minutes: 20)
            if index % 3 == 1 { draft.offset = 9 * 3_600 }
            if index % 3 == 2 { draft.offset = -7 * 3_600 }
            if index % 3 != 0 { draft.labels = [.travel] }
        }
        #expect(Self.bedtime(travel) == 0)

        // 窗 [t − 59, t] 内 < 14 夜：nil（B 不可出）；恰 14 夜可算。更早的夜不算。
        let thirteen = F.series((t - 80)...t) { index, draft in
            draft.onset = index > t - 13 || index < t - 59 ? 23 * 60 + 15 : nil
            draft.inBed = F.duration(hours: 8)
            draft.tst = F.duration(hours: 7, minutes: 20)
        }
        #expect(Self.bedtime(thirteen) == nil)
        let fourteen = F.replacing(thirteen, at: t - 13) { draft in
            draft.onset = 23 * 60 + 15
            draft.inBed = F.duration(hours: 8)
            draft.tst = F.duration(hours: 7, minutes: 20)
        }
        #expect(Self.bedtime(fourteen) == 0)
        // 有中点但 TST 都缺：中位 TST 取不到 → nil。
        let noTST = F.series((t - 59)...t) { _, draft in draft.tst = nil }
        #expect(Self.bedtime(noTST) == nil)
    }

    @Test("M 黄金值：44 → 40；45 → 50；130 → 90；30 → 30")
    func extraSleepGolden() {
        let tst = F.duration(hours: 6, minutes: 30)
        func m(_ debtMinutes: Double) -> Int? {
            ActionParameterCalculator.extraSleep(lastNight: F.night(day: 0, onset: 23 * 60, tst: tst, need: tst + debtMinutes * 60))
        }
        #expect(m(44) == 40)
        #expect(m(45) == 50)
        #expect(m(130) == 90)
        #expect(m(30) == 30)
        #expect(m(64.9) == 60)
        // 任一缺：nil。
        #expect(ActionParameterCalculator.extraSleep(lastNight: F.night(day: 0, onset: 23 * 60, tst: nil)) == nil)
        #expect(ActionParameterCalculator.extraSleep(lastNight: F.night(day: 0, onset: 23 * 60, need: nil)) == nil)
    }
}
