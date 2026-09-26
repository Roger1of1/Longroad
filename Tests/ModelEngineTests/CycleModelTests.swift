import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 阶段 7 Task 12 的相位与门控（裁定 R-P7-17、R-P7-18、R-P7-M1…M3；审计第 3 项，缺陷 6）。日子用 UTC 零点（夜锚点是当地日零点，
/// 这里时区偏移 0）；「第 d 夜」= 第 0 天 + d 天。
@Suite("月经周期模型：黄体窗、超期、门控（阶段 7 Task 12）")
struct CycleModelTests {

    private static let origin = Date(timeIntervalSince1970: 1_767_225_600)   // 2026-01-01T00:00:00Z

    private static func day(_ d: Int) -> Date {
        origin.addingTimeInterval(Double(d) * 86_400)
    }

    /// 起点每 `length` 天一次，从第 0 天起 `count` 次。
    private static func starts(every length: Int, count: Int, from first: Int = 0) -> [Date] {
        (0..<count).map { day(first + $0 * length) }
    }

    private func available(_ starts: [Date], fallback: Double? = 28, _ intervals: [ReproductiveStatusInterval] = []) -> CycleModel {
        CycleModel(periodStarts: starts, fallbackCycleLengthDays: fallback, reproductiveStatus: .available(intervals))
    }

    // MARK: - 相位（R-P7-17）

    @Test("按时开始的周期：黄体 = 下次前 13 天（第 15–27 夜，daysToNext 13…1），之前是卵泡期")
    func onTimeCycle() {
        let model = CycleModel(periodStarts: Self.starts(every: 28, count: 4), fallbackCycleLengthDays: 28)
        let start = 84   // 第 4 次开始（前面 3 个 28 天周期）
        #expect(model.phase(at: Self.day(start)) == .follicular(day: 0))
        #expect(model.phase(at: Self.day(start + 14)) == .follicular(day: 14))
        #expect(model.phase(at: Self.day(start + 15)) == .luteal(daysToNext: 13))
        #expect(model.phase(at: Self.day(start + 27)) == .luteal(daysToNext: 1))
        let luteal = (0..<28).filter { model.phase(at: Self.day(start + $0)).isLuteal }
        #expect(luteal == Array(15...27))
    }

    @Test("周期拉长 5 天（卵泡延长）：预测日之后的 5 夜仍是黄体（超期第 1–5 天），不绕回卵泡；旧口径（取模）在这里绕回卵泡（缺陷 6，变异验证 1 的对象）")
    func lengthenedCycleDoesNotWrap() {
        let model = CycleModel(periodStarts: Self.starts(every: 28, count: 4), fallbackCycleLengthDays: 28)
        let start = 84
        for night in (start + 28)...(start + 32) {
            #expect(model.phase(at: Self.day(night)).isLuteal, "第 \(night) 夜应仍为黄体（超期）")
        }
        #expect(model.phase(at: Self.day(start + 28)) == .luteal(daysToNext: 0))
        // 下次开始在第 33 夜登记后：那一夜起是新周期的卵泡期。
        let logged = CycleModel(periodStarts: Self.starts(every: 28, count: 4) + [Self.day(start + 33)], fallbackCycleLengthDays: 28)
        #expect(logged.phase(at: Self.day(start + 33)) == .follicular(day: 0))
        // 旧口径：第 28 夜起按 28 取模回到相位 0（卵泡），正是要修的。
        let legacy = model.legacyAnchor
        #expect(!legacy.isLuteal(at: Self.day(start + 29)))
    }

    @Test("超期 3 天 → 黄体；超期 8 天 → unknown(.overdue)，且回归 Fourier 该夜无角度")
    func overdue() {
        let model = CycleModel(periodStarts: Self.starts(every: 28, count: 4), fallbackCycleLengthDays: 28)
        let predicted = 84 + 28
        #expect(model.phase(at: Self.day(predicted + 2)) == .luteal(daysToNext: -2))   // 超期第 3 天
        #expect(model.phase(at: Self.day(predicted + 6)).isLuteal)                     // 超期第 7 天
        #expect(model.phase(at: Self.day(predicted + 7)) == .unknown(.overdue))        // 超期第 8 天
        #expect(model.phaseAngle(at: Self.day(predicted + 7)) == nil)
    }

    @Test("最近一次开始 61 天前 → unknown(.stale)（旧锚点外推长达 180 天）")
    func staleAnchor() {
        // 档案周期长 58（超出登记周期的范围，只为让「超期」晚于「过期」）：第 61 夜是 stale 而不是 overdue。
        let model = available([Self.day(0)], fallback: 58)
        #expect(model.phase(at: Self.day(60)).isLuteal)
        #expect(model.phase(at: Self.day(61)) == .unknown(.stale))
        // 旧口径在 180 天后仍给相位。
        #expect(model.legacyAnchor.phase(at: Self.day(170)) != nil)
    }

    @Test("读到区间且已登记周期 < 3 → 用档案周期长；≥ 3 → 取最近已登记周期的中位")
    func cycleLengthSource() {
        let two = available([Self.day(0), Self.day(30), Self.day(60)], fallback: 26)
        // 2 个已登记周期（30、30）：用档案 26 → 黄体第 13…25 夜。
        #expect(two.phase(at: Self.day(60 + 12)) == .follicular(day: 12))
        #expect(two.phase(at: Self.day(60 + 13)) == .luteal(daysToNext: 13))
        let three = available([Self.day(0), Self.day(30), Self.day(61), Self.day(92)], fallback: 26)
        // 3 个已登记周期（30、31、31）：中位 31 → 黄体第 18…30 夜。
        #expect(three.phase(at: Self.day(92 + 17)) == .follicular(day: 17))
        #expect(three.phase(at: Self.day(92 + 18)) == .luteal(daysToNext: 13))
        #expect(three.medianCycleLength == 31)
    }

    @Test("周期长取已登记周期中位：越界的间隔（漏登一次 ≈ 两个周期）不算已登记周期、也不进中位")
    func medianIgnoresOutOfRange() {
        let starts = [0, 29, 58, 87, 145].map(Self.day)   // 87 → 145 = 58 天：漏登了一次
        let model = CycleModel(periodStarts: starts, fallbackCycleLengthDays: 28)
        #expect(model.loggedCycleLengths == [29, 29, 29])
        #expect(model.medianCycleLength == 29)
        #expect(model.phase(at: Self.day(145 + 16)) == .luteal(daysToNext: 13))
    }

    @Test("as-of：第 n 夜的相位只看不晚于 n 的起点——之后才登记的开始不改写更早的夜（R-P7-M1）")
    func asOfSemantics() {
        let before = CycleModel(periodStarts: Self.starts(every: 28, count: 4), fallbackCycleLengthDays: 28)
        let after = CycleModel(periodStarts: Self.starts(every: 28, count: 4) + [Self.day(118)], fallbackCycleLengthDays: 28)
        for night in 0..<118 {
            #expect(before.nightState(at: Self.day(night)) == after.nightState(at: Self.day(night)))
        }
        #expect(before.nightState(at: Self.day(118)) != after.nightState(at: Self.day(118)))
        #expect(CycleModel.earliestDifference(before, after) == Self.day(118))
    }

    // MARK: - Q2 未获批（R-P7-G1、R-P7-M3）

    @Test("没读到生殖区间：已登记周期 < 3 → unknown(.fewLoggedCycles)；CV ≥ 20% → unknown(.irregularCycles)；规律的照常建")
    func unavailableCoverageAppliesIntrauterineRuleToEveryone() {
        let few = CycleModel(periodStarts: Self.starts(every: 28, count: 3), fallbackCycleLengthDays: 28)
        #expect(few.phase(at: Self.day(56 + 20)) == .unknown(.fewLoggedCycles))
        let irregular = CycleModel(periodStarts: [0, 21, 60, 81, 124].map(Self.day), fallbackCycleLengthDays: 28)
        #expect(irregular.phase(at: Self.day(124 + 20)) == .unknown(.irregularCycles))
        let regular = CycleModel(periodStarts: Self.starts(every: 28, count: 4), fallbackCycleLengthDays: 28)
        #expect(regular.phase(at: Self.day(84 + 20)).isLuteal)
    }

    // MARK: - 门控（R-P7-18，读到了区间）

    @Test("口服避孕区间内 → suppressed(.hormonalContraception)，不打 LUTEAL、没有角度；未写方式同样；区间外恢复")
    func hormonalContraception() {
        let pill = ReproductiveStatusInterval(kind: .contraceptionOral, start: Self.day(100), end: Self.day(200))
        let model = available(Self.starts(every: 28, count: 10), [pill])
        #expect(model.phase(at: Self.day(100 + 20)) == .suppressed(.hormonalContraception))
        #expect(!model.phase(at: Self.day(100 + 20)).isLuteal)
        #expect(model.phaseAngle(at: Self.day(120)) == nil)
        #expect(model.phase(at: Self.day(84 + 15)).isLuteal)                 // 区间之前照常
        #expect(model.phase(at: Self.day(224 + 20)).isLuteal)                // 区间之后恢复
        let unspecified = available(Self.starts(every: 28, count: 10), [
            ReproductiveStatusInterval(kind: .contraceptionUnspecified, start: Self.day(100), end: nil),
        ])
        #expect(unspecified.phase(at: Self.day(120)) == .suppressed(.hormonalContraception))
    }

    @Test("宫内节育器 + 规律周期 → 照常建；宫内节育器 + 周期 CV 25% → suppressed(.irregularIntrauterine)")
    func intrauterine() {
        let iud = ReproductiveStatusInterval(kind: .contraceptionIntrauterine, start: Self.day(0), end: nil)
        let regular = available(Self.starts(every: 28, count: 5), [iud])
        #expect(regular.phase(at: Self.day(112 + 20)).isLuteal)
        // 20、36、20、36：均值 28、样本 SD 9.24，CV 33% ≥ 20%。
        let irregular = available([0, 20, 56, 76, 112].map(Self.day), [iud])
        #expect(irregular.phase(at: Self.day(112 + 20)) == .suppressed(.irregularIntrauterine))
        // 已登记周期 < 3 也不建（R-P7-18）。
        let few = available([0, 28].map(Self.day), [iud])
        #expect(few.phase(at: Self.day(28 + 20)) == .suppressed(.irregularIntrauterine))
    }

    @Test("妊娠区间内 → suppressed(.pregnancy)；结束后 84 天内 → .postpartum（妊娠相关、长期层不评估）；之后恢复")
    func pregnancyAndPostpartum() {
        let pregnancy = ReproductiveStatusInterval(kind: .pregnancy, start: Self.day(100), end: Self.day(370))
        let model = available(Self.starts(every: 28, count: 4) + [Self.day(460), Self.day(488), Self.day(516), Self.day(544)], [pregnancy])
        #expect(model.phase(at: Self.day(200)) == .suppressed(.pregnancy))
        #expect(model.isPregnancyRelatedGate(at: Self.day(200)))
        #expect(model.phase(at: Self.day(370 + 83)) == .suppressed(.postpartum))
        #expect(model.isPregnancyRelatedGate(at: Self.day(370 + 83)))
        #expect(!model.isPregnancyRelatedGate(at: Self.day(370 + 84)))
        #expect(model.phase(at: Self.day(544 + 20)).isLuteal)
        let lactation = available(Self.starts(every: 28, count: 4), [
            ReproductiveStatusInterval(kind: .lactation, start: Self.day(90), end: nil),
        ])
        #expect(lactation.phase(at: Self.day(95)) == .suppressed(.lactation))
    }

    // MARK: - 日、编码与差异

    @Test("nightDate 与 FeatureRow.nightAnchorDate(calendar: .deterministic(offset:)) 逐位相同（整点、半点时区、跨午夜入睡）")
    func nightDateMatchesCalendar() {
        let offsets: [TimeInterval] = [-10 * 3600, -3 * 3600 - 1800, 0, 5 * 3600 + 1800, 8 * 3600, 13 * 3600]
        for offset in offsets {
            for minute in stride(from: 0, to: 48 * 60, by: 37) {
                let start = Self.origin.addingTimeInterval(Double(minute) * 60)
                let row = FeatureRow.missing(cycleID: CycleID("x"), cycleStart: start, timezoneOffset: offset)
                #expect(CycleModel.nightDate(of: row) == row.nightAnchorDate(calendar: .deterministic(offset: offset)))
            }
        }
    }

    @Test("Codable 往返只存三样输入、相等；差异：起点、区间、档案周期长、读没读到区间")
    func codingAndDifference() throws {
        let interval = ReproductiveStatusInterval(kind: .lactation, start: Self.day(50), end: nil)
        let model = available(Self.starts(every: 28, count: 3), [interval])
        let data = try JSONEncoder().encode(model)
        let decoded = try JSONDecoder().decode(CycleModel.self, from: data)
        #expect(decoded == model)
        #expect(decoded.phase(at: Self.day(40)) == model.phase(at: Self.day(40)))
        #expect(CycleModel.earliestDifference(model, model) == nil)
        #expect(CycleModel.earliestDifference(model, available(Self.starts(every: 28, count: 3), [])) == Self.day(50))
        #expect(CycleModel.earliestDifference(model, available(Self.starts(every: 28, count: 3), fallback: 30, [interval])) == .distantPast)
        let unread = CycleModel(periodStarts: Self.starts(every: 28, count: 3), fallbackCycleLengthDays: 28)
        #expect(CycleModel.earliestDifference(unread, available(Self.starts(every: 28, count: 3))) == .distantPast)
        #expect(CycleModel.earliestDifference(nil, CycleModel(periodStarts: [], fallbackCycleLengthDays: 28)) == nil)
    }
}
