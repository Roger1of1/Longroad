import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// 标签序列器：把 `ContextLabeler` 逐周期跑一遍，统计量（P90、28 日中位入睡、旅行余量）按行下标取。
/// 夹具的纪元 2026-09-01 是星期二：第 d 天 = 2026-09-(1+d)，周五 = d ∈ {3, 10, 17}，周六 = d ∈ {4, 11, 18}。
@Suite("上下文标签序列器")
struct ContextLabelSequencerTests {

    /// 第一遍（无标签）建行，再跑序列器。
    private func labels(
        _ set: EngineFixtures.DaySet, anchor: MenstrualAnchor? = nil
    ) -> (rows: [FeatureRow], labels: [CycleID: Set<ContextLabel>]) {
        let rows = FeatureRowBuilder.rows(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, appleDailies: [:], labels: [:]
        )
        let result = ContextLabelSequencer.labels(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, rows: rows, anchor: anchor
        )
        return (rows, result)
    }

    @Test("LUTEAL 按锚点打在夜的日历锚点日上：经期起点第 0 天、周期 28 → 第 14…27 天的夜带 LUTEAL，第 28 天归零；无锚点不打；23:00 入睡的夜锚点日 = 当天（cycleStart − 12 h）")
    func lutealFollowsAnchor() {
        // 第 d 天 23:00 UTC 入睡 → 夜的锚点 = 第 d 天零点；经期起点 = 第 0 天零点、第 28 天零点。
        let set = EngineFixtures.consecutiveDays(30)
        let anchor = MenstrualAnchor(
            periodStarts: [EngineFixtures.date(day: 0), EngineFixtures.date(day: 28)], cycleLengthDays: 28
        )
        let labelled = labels(set, anchor: anchor).labels
        for day in 0..<14 {
            #expect(labelled[CycleID("\(day + 1)")]?.contains(.luteal) == false, "第 \(day) 天")
        }
        for day in 14..<28 {
            #expect(labelled[CycleID("\(day + 1)")]?.contains(.luteal) == true, "第 \(day) 天")
        }
        #expect(labelled[CycleID("29")]?.contains(.luteal) == false)   // 第 28 天：新经期，相位 0
        #expect(labelled[CycleID("30")]?.contains(.luteal) == false)

        // 无锚点：一夜都不打
        let plain = labels(set).labels
        #expect(plain.values.allSatisfy { !$0.contains(.luteal) })

        // 锚点日按 R-1-13：第 13 天的夜在第 14 天 01:00 才入睡（凌晨）→ 锚点日仍是第 13 天 → 卵泡期；
        // 直接取 cycleStart 的日历日（第 14 天）会误打 LUTEAL
        let earlyMorning = EngineFixtures.consecutiveDays(30, onsetHour: { $0 == 13 ? 25 : 23 })
        let shifted = labels(earlyMorning, anchor: anchor).labels
        #expect(shifted[CycleID("14")]?.contains(.luteal) == false)
        #expect(shifted[CycleID("15")]?.contains(.luteal) == true)
    }

    @Test("LUTEAL 按周期模型打（阶段 7 Task 12，R-P7-17）：黄体 = 预测下次前 13 夜；超期仍打、不绕回；相位未知（已登记周期不足）不打；给了模型就不看旧锚点")
    func lutealFollowsCycleModel() {
        let set = EngineFixtures.consecutiveDays(120)
        func run(_ model: CycleModel) -> [CycleID: Set<ContextLabel>] {
            let rows = FeatureRowBuilder.rows(
                cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, appleDailies: [:], labels: [:]
            )
            return ContextLabelSequencer.labels(
                cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, rows: rows,
                anchor: MenstrualAnchor(periodStarts: [EngineFixtures.date(day: 0)], cycleLengthDays: 10), cycle: model
            )
        }
        // 起点第 0、28、56、84 天：第 84 天起已登记 3 个周期（28 天）→ 黄体第 99…111 夜；第 112–118 夜超期仍打；第 119 夜未知。
        let model = CycleModel(periodStarts: [0, 28, 56, 84].map { EngineFixtures.date(day: $0) }, fallbackCycleLengthDays: 28)
        let labelled = run(model)
        func luteal(_ day: Int) -> Bool { labelled[CycleID("\(day + 1)")]?.contains(.luteal) == true }
        #expect((84...98).allSatisfy { !luteal($0) })
        #expect((99...118).allSatisfy { luteal($0) })
        #expect(!luteal(119))
        // 第 84 天之前已登记周期不足 3 个（没读到生殖区间，宫内节育器规则对所有人）：一夜都不打。
        #expect((0..<84).allSatisfy { !luteal($0) })
    }

    /// 前 14 天按 [8, 10, 12, 14, 16] 循环，第 14 天 20，第 15 天 15，之后 8。
    private func strainPattern(_ day: Int) -> Double? {
        switch day {
        case 0..<14: [8, 10, 12, 14, 16][day % 5]
        case 14: 20
        case 15: 15
        default: 8
        }
    }

    @Test("P90 取 t 之前 60 个周期、秩 0.9·(n−1) 线性插值：75 天递增劳损在 t = 75 得 68.1")
    func strainPercentileUsesSixtyCycleWindow() throws {
        // rows[d].strain = d。窗 rows[15..<75] = 15…74（60 个值），秩 = 0.9 × 59 = 53.1 → 68 + 0.1 × (69 − 68) = 68.1。
        // 窗改 61 个 → 秩 54 → 68.0；改 59 个 → 秩 52.2 → 68.2；分位改 0.8 → 秩 47.2 → 62.2。三种改法都不等于 68.1。
        let set = EngineFixtures.consecutiveDays(75, strain: { Double($0) })
        let rows = labels(set).rows
        let p90 = try #require(ContextLabelSequencer.strainPercentile90(rows: rows, at: 75))
        // 浮点：53.1 的小数部分在二进制里是 0.1000000000000014，容差 1e-9 足够区分 68.0 / 68.1 / 68.2。
        #expect(abs(p90 - 68.1) < 1e-9)
    }

    @Test("P90 最少 14 个样本：13 个返回 nil，14 个给 11.7")
    func strainPercentileNeedsFourteenSamples() throws {
        let set = EngineFixtures.consecutiveDays(14, strain: { Double($0) })
        let rows = labels(set).rows
        #expect(ContextLabelSequencer.strainPercentile90(rows: rows, at: 13) == nil)
        // 0…13 共 14 个值，秩 = 0.9 × 13 = 11.7 → 11 + 0.7 × (12 − 11) = 11.7。
        let p90 = try #require(ContextLabelSequencer.strainPercentile90(rows: rows, at: 14))
        #expect(abs(p90 - 11.7) < 1e-9)
    }

    @Test("TRAINING 打当夜与次夜：前一周期或前两周期的劳损 ≥ P90 都算，再往前不算")
    func trainingCoversTwoNights() {
        // 第 15 行：P90(rows[0..<15]) = 16（排序后第 12、13 位都是 16），rows[14] = 20 ≥ 16 → 当夜。
        // 第 16 行：P90(rows[0..<16]) = 16，rows[15] = 15 < 16，rows[14] = 20 ≥ 16 → 次夜（去掉 strainTwoCyclesAgo 就红）。
        // 第 17 行：P90 = 16，rows[16] = 8、rows[15] = 15 都 < 16 → 不打。
        // 第 14 行：P90(rows[0..<14]) = 15.4，rows[13] = 14、rows[12] = 12 → 不打。
        let set = EngineFixtures.consecutiveDays(18, strain: strainPattern)
        let result = labels(set).labels
        #expect(result[CycleID("15")]?.contains(.training) == false)
        #expect(result[CycleID("16")]?.contains(.training) == true)
        #expect(result[CycleID("17")]?.contains(.training) == true)
        #expect(result[CycleID("18")]?.contains(.training) == false)
    }

    @Test("两天空洞：前一行与前两行都是占位时不打 TRAINING，占位行没有键")
    func twoDayGapBlocksTraining() {
        // 第 15、16 天缺；第 17 天回来。rows[15]、rows[16] 是占位（strain nil）。
        // 若把 previousCycle 传成「最近的真实周期」（第 14 天，strain 20）就会误打。
        var set = EngineFixtures.consecutiveDays(15, strain: strainPattern)
        set.append(EngineFixtures.consecutiveDays(2, from: 17, strain: strainPattern))
        let (rows, result) = labels(set)

        #expect(Array(rows.map(\.cycleID.rawValue)[15...16]) == ["missing-2026-09-16", "missing-2026-09-17"])
        #expect(result[CycleID("18")]?.contains(.training) == false)
        #expect(result[CycleID("19")]?.contains(.training) == false)
        #expect(result[CycleID("missing-2026-09-16")] == nil)
        #expect(result.count == 17)
    }

    @Test("一天空洞：前两行是真实周期且劳损 ≥ P90 时仍打 TRAINING（次夜规则跨过占位）")
    func oneDayGapStillTriggersSecondNight() {
        // 第 15 天缺；第 16 天回来：rows[15] 占位、rows[14].strain = 20 ≥ P90 = 16。
        var set = EngineFixtures.consecutiveDays(15, strain: strainPattern)
        set.append(EngineFixtures.consecutiveDays(2, from: 16, strain: strainPattern))
        let result = labels(set).labels
        #expect(result[CycleID("17")]?.contains(.training) == true)
        #expect(result[CycleID("18")]?.contains(.training) == false)
    }

    @Test("时区东移 3 小时：到达夜起连续 3 个周期 TRAVEL，第 4 个不再")
    func travelLastsThreeCycles() {
        let set = EngineFixtures.consecutiveDays(8, offset: { $0 >= 4 ? 3 * 3600 : 0 })
        let result = labels(set).labels
        #expect(result[CycleID("4")]?.contains(.travel) == false)
        #expect(result[CycleID("5")]?.contains(.travel) == true)
        #expect(result[CycleID("6")]?.contains(.travel) == true)
        #expect(result[CycleID("7")]?.contains(.travel) == true)
        #expect(result[CycleID("8")]?.contains(.travel) == false)
    }

    @Test("跨过缺失周期到达：偏移差对着最近的真实周期算，仍打 TRAVEL")
    func travelDetectedAcrossPlaceholder() {
        // 第 0–3 天 UTC，第 4 天缺，第 5–8 天 +03:00。rows[4] 是占位，rows[5] 的 previousCycle 为 nil，
        // 序列器必须自己对着第 3 天算偏移差，否则第 5 行不会有 TRAVEL。
        var set = EngineFixtures.consecutiveDays(4)
        set.append(EngineFixtures.consecutiveDays(4, from: 5, offset: { _ in 3 * 3600 }))
        let result = labels(set).labels
        #expect(result[CycleID("6")]?.contains(.travel) == true)
        #expect(result[CycleID("7")]?.contains(.travel) == true)
        #expect(result[CycleID("8")]?.contains(.travel) == true)
        #expect(result[CycleID("9")]?.contains(.travel) == false)
    }

    @Test("占位行消耗旅行余量：中间缺一天，TRAVEL 不会顺延到第 4 个真实周期")
    func placeholderConsumesTravelDays() {
        // 第 4 天到达（+03:00，余量 3 天 = 第 4、5、6 行），第 5 天缺，第 6、7 天回来。
        // 第 5 行占位消耗一天 → 第 6 行（第 6 天）还剩最后一天 TRAVEL，第 7 行（第 7 天）没有。
        var set = EngineFixtures.consecutiveDays(5, offset: { $0 >= 4 ? 3 * 3600 : 0 })
        set.append(EngineFixtures.consecutiveDays(2, from: 6, offset: { _ in 3 * 3600 }))
        let result = labels(set).labels
        #expect(result[CycleID("5")]?.contains(.travel) == true)
        #expect(result[CycleID("7")]?.contains(.travel) == true)
        #expect(result[CycleID("8")]?.contains(.travel) == false)
    }

    @Test("LATE 用前 28 行的环形中位入睡：15 夜 23:00 之后 00:30 入睡打 LATE，只有 13 夜历史时不打")
    func lateNeedsFourteenNightsOfHistory() {
        let enough = EngineFixtures.consecutiveDays(16, onsetHour: { $0 == 15 ? 24.5 : 23 })
        let tooFew = EngineFixtures.consecutiveDays(14, onsetHour: { $0 == 13 ? 24.5 : 23 })
        #expect(labels(enough).labels[CycleID("16")]?.contains(.late) == true)
        #expect(labels(enough).labels[CycleID("15")]?.contains(.late) == false)
        #expect(labels(tooFew).labels[CycleID("14")]?.contains(.late) == false)
    }

    @Test("WEEKEND 按周期自身时区判（锚点 = 入睡 − 12 小时的当地日，R-1-13）：+14:00 的周五 23:00 入睡在 UTC 还是周四")
    func weekendUsesCycleTimezone() {
        func single(day: Int, offset: TimeInterval) -> EngineFixtures.DaySet {
            EngineFixtures.DaySet(
                cycles: [EngineFixtures.cycle(day: day, offset: offset, onsetHour: 9)],
                sleeps: [EngineFixtures.sleep(day: day, onsetHour: 9)],
                recoveries: [CycleID("\(day + 1)"): EngineFixtures.recovery(day: day)]
            )
        }
        // 第 3 天 = 09-04 星期五 09:00Z = +14:00 的周五 23:00。锚点 09-03 21:00Z：+14:00 是周五 11:00 → WEEKEND；UTC 是周四 → 不打。
        #expect(labels(single(day: 3, offset: 14 * 3600)).labels[CycleID("4")] == [.weekend])
        #expect(labels(single(day: 3, offset: 0)).labels[CycleID("4")] == [])
        // 第 5 天 = 09-06 星期日 09:00Z = +14:00 的周日 23:00。锚点 09-05 21:00Z：+14:00 是周日 11:00 → 不打；UTC 是周六 → WEEKEND。
        #expect(labels(single(day: 5, offset: 14 * 3600)).labels[CycleID("6")] == [])
        #expect(labels(single(day: 5, offset: 0)).labels[CycleID("6")] == [.weekend])
    }
}
