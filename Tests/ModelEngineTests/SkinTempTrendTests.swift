import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// `RobustBaseline.SkinTempTrend`（皮温 60 日趋势的滑动有序窗）与单窗参考实现 `RobustBaseline.rollingMedian(endingAt:)`
/// 逐位相同：同一行序列与改标，任意终点序列（逐日前进、基线窗的升序子集再跳到 t、大跨度跳跃与回退）上两者的
/// `Double?` 比特完全一致，含合格夜不足 14 返回 nil、下标 0 截断、相等值成串（皮温按 0.01 °C 量化）。
@Suite("皮温趋势：滑动有序窗 == 逐窗中位数")
struct SkinTempTrendTests {

    /// 皮温量化到 0.01 °C（大量相等值），约 15% 缺观测、5% 未打分、5% 校准夜、5% 旅行 / EXOGENOUS 标签，
    /// 另有两段 50 天的全不合格区间（窗内合格值跌破 14 → nil 再恢复）。改标覆盖 5% 的下标。
    private static func fixture(seed: UInt64, days: Int = 320) -> (rows: [FeatureRow], overrides: [Int: ContextLabel]) {
        var generator = SeededGenerator(seed: seed)
        var rows: [FeatureRow] = []
        var overrides: [Int: ContextLabel] = [:]
        let epoch = Date(timeIntervalSince1970: 1_767_538_800)
        for day in 0..<days {
            let blackout = (100..<150).contains(day) || (230..<280).contains(day)
            let skin: Double? = generator.nextUnitOpen() < 0.15
                ? nil
                : ((33.2 + (generator.nextUnitOpen() - 0.5) * 0.8) * 100).rounded() / 100
            let scored = !blackout && generator.nextUnitOpen() >= 0.05
            let calibrating = generator.nextUnitOpen() < 0.05
            var labels: Set<ContextLabel> = []
            let labelDraw = generator.nextUnitOpen()
            if labelDraw < 0.03 {
                labels.insert(.travel)
            } else if labelDraw < 0.05 {
                labels.insert(.exogenous)
            } else if labelDraw < 0.10 {
                labels.insert(.training)                  // 不剔除，照常进窗
            }
            if generator.nextUnitOpen() < 0.05 {
                overrides[day] = generator.nextUnitOpen() < 0.5 ? .exogenous : .transientImmune
            }
            rows.append(FeatureRow(
                cycleID: CycleID("skin-\(seed)-\(day)"),
                cycleStart: epoch.addingTimeInterval(TimeInterval(day) * 86_400),
                timezoneOffset: 8 * 3600, labels: labels,
                lnRMSSD: 4.0, sleepRHR: 52, spo2: 96, skinTemp: skin,
                isCalibrating: calibrating, isScored: scored,
                totalSleepTime: 7 * 3600, remTime: nil, slowWaveTime: nil, respiratoryRate: 14.5,
                sleepOnset: nil, sleepEnd: nil, strain: nil,
                steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil
            ))
        }
        return (rows, overrides)
    }

    private static func bits(_ value: Double?) -> UInt64? {
        value.map(\.bitPattern)
    }

    @Test("逐日前进：每个终点的滑动结果与逐窗中位数比特相同（多种子，含 nil 段与下标 0 截断）")
    func slidingDayByDayMatchesPerWindow() {
        for seed: UInt64 in [1, 29, 404] {
            let (rows, overrides) = Self.fixture(seed: seed)
            var trend = RobustBaseline.SkinTempTrend(rows: rows, overrides: overrides)
            var nilCount = 0
            for end in rows.indices {
                let expected = RobustBaseline.rollingMedian(rows: rows, endingAt: end, overrides: overrides)
                #expect(Self.bits(trend.median(endingAt: end)) == Self.bits(expected), "seed \(seed) end \(end)")
                if expected == nil { nilCount += 1 }
            }
            // 夹具确实覆盖了「不足 14 个合格值」的窗（开头与两段全不合格区间之后）
            #expect(nilCount > 30, "seed \(seed)")
        }
    }

    @Test("基线的调用形状：每个 t 新建一次，终点取标准窗或黄体期式稀疏窗的升序子集再跳到 t；另含大跨度跳跃与回退")
    func baselineCallPatternMatchesPerWindow() {
        let (rows, overrides) = Self.fixture(seed: 77)
        var generator = SeededGenerator(seed: 78)
        for t in 21..<rows.count {
            let lower = generator.nextUnitOpen() < 0.5 ? t - 21 : max(0, t - 49)
            let window = (lower...(t - 7)).filter { _ in generator.nextUnitOpen() < 0.6 }
            var trend = RobustBaseline.SkinTempTrend(rows: rows, overrides: overrides)
            for end in window + [t] {
                let expected = RobustBaseline.rollingMedian(rows: rows, endingAt: end, overrides: overrides)
                #expect(Self.bits(trend.median(endingAt: end)) == Self.bits(expected), "t \(t) end \(end)")
            }
        }

        var trend = RobustBaseline.SkinTempTrend(rows: rows, overrides: overrides)
        for end in [5, 70, 69, 130, 131, 190, 250, 10, 319, 260, 261, 262] {
            let expected = RobustBaseline.rollingMedian(rows: rows, endingAt: end, overrides: overrides)
            #expect(Self.bits(trend.median(endingAt: end)) == Self.bits(expected), "end \(end)")
        }
    }

    @Test("非有限皮温不越界：窗内混进 NaN / ±∞ 时滑动版照常返回（逐窗实现对 NaN 结果未定义但不崩，滑动版不能更脆）；窗内没有 NaN 的终点仍与逐窗比特相同")
    func nonFiniteValuesDoNotTrap() {
        var generator = SeededGenerator(seed: 99)
        var nanFreeChecked = 0
        for trial in 0..<200 {
            // 非有限值只撒在前 90 行：第 149 行起的窗里已没有 NaN，检验「NaN 移出后回到逐窗结果」。
            var rows = makeSyntheticRows(days: 180, seed: UInt64(trial % 7 + 1))
            for index in 0..<90 where generator.nextUnitOpen() < 0.3 {
                let draw = generator.nextUnitOpen()
                let value: Double = draw < 0.4 ? .nan : draw < 0.45 ? .infinity : draw < 0.5 ? -.infinity : 33 + draw
                rows = rows.editing(index) { $0.skinTemp = value }
            }
            var trend = RobustBaseline.SkinTempTrend(rows: rows, overrides: [:])
            for end in rows.indices {
                let sliding = trend.median(endingAt: end)
                let start = max(0, end - (EngineParameters.Baseline.skinTempDetrendWindowDays - 1))
                guard rows[start...end].allSatisfy({ !($0.skinTemp?.isNaN ?? false) }) else { continue }
                let expected = RobustBaseline.rollingMedian(rows: rows, endingAt: end, overrides: [:])
                #expect(Self.bits(sliding) == Self.bits(expected), "trial \(trial) end \(end)")
                nanFreeChecked += 1
            }
        }
        // 每个试次第 149…179 行的终点都是 NaN 移出后的无 NaN 窗（否则第二半句没有钉住）
        #expect(nanFreeChecked >= 200 * 31)
    }
}
