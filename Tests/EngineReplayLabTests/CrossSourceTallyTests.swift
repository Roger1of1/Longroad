import Foundation
import Ingestion
import Testing
import TestSupport
@testable import EngineReplayLab

/// 阶段 7 Task 5 的 X 表跨源行（`CrossSourceTally`，裁定 R-P7-22）：预注册条件、三种判据的口径、成对对齐。
/// 完整规模的数（120 人、调参与留出种子）在 `docs/replay-results.md` 第 17 节；这里是缩小版与结构性质。
@Suite("X 表：跨源 RHR 个人偏移（阶段 7 Task 5）")
struct CrossSourceTallyTests {

    /// 两个种子各两人（完整模式各四人）、约 460 夜：放得下学习期、WHOOP 阶跃的开始 + 112 夜。
    private static let configuration = ReplayConfiguration(
        populationSeeds: [20_260_923, 20_260_926], usersPerSeed: SlowTests.scale(quick: 2, full: 4), dayRange: 460...470,
        calibrationSimulations: 100, scenarios: [.null, .acute, .whoopStep]
    )

    /// 连续日历日（第 0 天 = 2026-09-01）：Apple 恒 60，WHOOP 第 `step` 天之前 50、起 50 + `bpm`（WHOOP 读数阶跃）。
    private static func stepDays(count: Int, step: Int, bpm: Double) -> [CrossSourceRHRDay] {
        (0..<count).map { day in
            let key = WhoopRequestBudget.dayKey(
                for: Date(timeIntervalSince1970: 1_788_220_800 + Double(day) * 86_400), calendar: Calendar.deterministic(offset: 0)
            )
            return CrossSourceRHRDay(date: key, apple: 60, whoop: day < step ? 50 : 50 + bpm)
        }
    }

    @Test("X 表：空跑 shifted 段数 / 人年 ≤ 0.5（预注册，缩小版）；学习期内不抑制；三种判据共用一个 D_d")
    func nullShiftedSegmentsWithinBudget() throws {
        let results = ReplayLab.runSequentially(Self.configuration)
        let tally = results.crossSource
        #expect(tally.users == results.outcomes.count)
        let production = try #require(tally.rules[.production])
        #expect(production.days > 0)
        let perYear = Double(production.suppressedSegments) / (Double(production.days) / 365.25)
        #expect(perYear <= 0.5, "预注册：空跑偏移变化段 ≤ 0.5 / 人年（完整版见第 17 节）")
        // 学完的用户都在第 55 天（满 56 天）或之后学完：学完前没有偏移，也就不可能抑制。
        #expect(production.learningDays.allSatisfy { $0 >= CrossSourceRHRCheck.learningDays - 1 })
        // 三种判据看的是同一批日历日与同一批红色事件（只换判据）。
        let legacy = try #require(tally.rules[.legacyFixedBand])
        let fallback = try #require(tally.rules[.preregisteredFallback])
        #expect(legacy.days == production.days && fallback.days == production.days)
        #expect(legacy.nullRedEvents == production.nullRedEvents && fallback.nullRedEvents == production.nullRedEvents)
        #expect(legacy.postStepRedEvents == production.postStepRedEvents && production.steps == legacy.steps)
        // 备选的带更宽：学到的偏移相同，半宽不窄于生产。
        #expect(fallback.learnedOffsets == production.learnedOffsets)
        #expect(zip(fallback.halfWidths, production.halfWidths).allSatisfy { $0 >= $1 })

        // 第 17 节（`--cross-source`）的排版：运行信息 + X 表，小标题带节前缀；表的每一行与表头同宽（四列）。
        let report = ReplayReport.crossSourceMarkdown(results, command: "test", section: .p7CrossSourceHoldout)
        #expect(report.contains("### 17h.A. 运行信息") && report.contains("### 17h.X. 跨源 RHR"))
        let rows = report.split(separator: "\n").filter { $0.hasPrefix("|") }
        #expect(rows.count == 16)
        #expect(rows.allSatisfy { $0.filter { $0 == "|" }.count == 5 })
    }

    @Test("X 表：WHOOP 阶跃 +6 在 21 天内判 shifted ≥ 80% 的预注册条件结构上达不到——无噪声的阶跃最早第 36 天判出，备选带永远判不出")
    func whoopStepStructuralLatency() {
        // 偏移 10、带 [5, 15]（半宽取下限）；第 300 天起 WHOOP +6：第 300 + k 天 D = 10 − 6(k + 1)/28，k = 23 起 < 5，
        // 再连续 14 天 → k = 36。计划的「21 天内」要求 28 日窗均值在第 8 天前就移过 5 bpm，+6 的阶跃做不到。
        let days = Self.stepDays(count: 420, step: 300, bpm: 6)
        let production = CrossSourceRHRCheck.timeline(days: days, restarts: [])
        let first = production.firstIndex { $0.suppressesRHRAlerts }
        #expect(first == 336)
        #expect(production[299].state == .consistent(offset: 10, band: 5...15))
        if case .shifted(let since, _, _, _) = production[336].state {
            #expect(since == days[336].date)
        } else {
            Issue.record("第 336 天应判 shifted")
        }
        // 备选带 [4, 16]：阶跃走完后 D = 4 恰在带沿（端点算带内）——无噪声时永远判不出。
        let fallback = CrossSourceRHRCheck.timeline(days: days, restarts: [], tuning: .preregisteredFallback)
        #expect(fallback.allSatisfy { !$0.suppressesRHRAlerts })
        // 旧固定带：D 从 10 到 4 始终在 [0, 10] 里，也判不出（第 16 节 X 表里判出的 65 人是偏移本来就贴着带沿的）。
        #expect(CrossSourceRule.legacyFixedBand.evaluate(days: days, restarts: []).suppressed.allSatisfy { !$0 })
    }

    @Test("旧固定带（对照列）：最近 14 天 D_d 全在且全在 [0, 10] 之外才抑制；缺一天不判；端点算带内")
    func legacyFixedBandRule() {
        func flags(apple: Double, whoop: Double, count: Int) -> [Bool] {
            let days = (0..<count).map { day in
                CrossSourceRHRDay(date: CrossSourceTally.dateKey(year: 2026, month: 9, day: 1 + day), apple: apple, whoop: whoop)
            }
            return CrossSourceRule.legacyFixedBand.evaluate(days: days, restarts: []).suppressed
        }
        // D = 20：第 13 天起有 D，第 26 天是第 14 个 → 起抑制。
        let out = flags(apple: 70, whoop: 50, count: 28)
        #expect(out[..<26].allSatisfy { !$0 } && out[26...].allSatisfy { $0 })
        #expect(flags(apple: 60, whoop: 50, count: 28).allSatisfy { !$0 }, "D = 10 在带内")
        #expect(flags(apple: 50, whoop: 50, count: 28).allSatisfy { !$0 }, "D = 0 在带内")
        #expect(CrossSourceRule.legacyFixedBand.evaluate(days: [], restarts: []).statuses == nil)
    }
}
