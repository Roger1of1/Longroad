import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

/// 冻结上限变体的实验室端（R4-5-1）：按轨迹重算「本段第几天」「哪几天冻结」「段长」，手搭轨迹上逐日核对规则。
/// 与引擎逐夜一致的核对（SpO2 水平）在 `UserReplayTests`。
@Suite("LevelFreezeCapVariant：本段天数、冻结日、段长")
struct LevelFreezeCapVariantTests {

    private typealias F = TraceFixtures

    private static let inactive = ActiveLayers(acuteRules: true, acuteCUSUM: false, longTerm: false, behavior: false, swcBand: false)

    /// 未激活 → 1, 2 → 回 0 → 红色当夜 → 红色后新段 → 步前清零 → 缺失夜（统计量仍 > 0）→ 回 0。
    private let days: [DayTrace] = [
        F.day(0, layers: inactive),
        F.day(1, statistic: 1),
        F.day(2, statistic: 2),
        F.day(3, statistic: 0),
        F.day(4, statistic: 3, isRed: true),
        F.day(5, statistic: 1),
        F.day(6, statistic: 2, resetBeforeStep: true),
        F.day(7, statistic: 5),
        F.day(8, statistic: 5, residual: nil),
        F.day(9, statistic: 0),
    ]

    @Test("本段第几天：统计量 > 0 逐日加一（缺失夜照计），回 0、红色当夜之后、步前清零都让下一段从 1 起；未激活记 0")
    func streaks() {
        // 牙齿：红色后不清 → 第 5 天 2；步前清零不看 → 第 6 天 3；缺失夜不计 → 第 8 天 2。
        #expect(LevelFreezeCapVariant.positiveStreaks(in: days) == [0, 1, 2, 0, 1, 1, 1, 2, 3, 0])
        #expect(LevelFreezeCapVariant.streakLengths(in: days) == [2, 1, 1, 3])
    }

    @Test("冻结日：确认层激活、统计量 > 0、本段第几天 ≤ L；L = ∞ 即统计量 > 0；L = 0 从不冻结")
    func frozenDays() {
        let two = LevelFreezeCapVariant(capDays: 2).frozenDays(in: days)
        #expect(two == [false, true, true, false, true, true, true, true, false, false])
        let unbounded = LevelFreezeCapVariant(capDays: nil).frozenDays(in: days)
        #expect(unbounded == [false, true, true, false, true, true, true, true, true, false])
        #expect(LevelFreezeCapVariant(capDays: 0).frozenDays(in: days).allSatisfy { !$0 })
    }

    @Test("候选按 L 升序、∞ 在最后；名字")
    func catalog() {
        #expect(LevelFreezeCapVariant.catalog.map(\.capDays) == [10, 14, 21, 28, nil])
        #expect(LevelFreezeCapVariant.catalog == LevelFreezeCapVariant.catalog.sorted())
        #expect(LevelFreezeCapVariant(capDays: 14).name == "L = 14 天")
        #expect(LevelFreezeCapVariant(capDays: nil).name == "L = ∞（2.6.0）")
    }
}
