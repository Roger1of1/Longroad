import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import ModelEngine

/// 确认层冻结上限（控制者裁定 R4-5-1）：规格 7.1「CUSUM 统计量 > 0 期间冻结 DLM 水平更新」加上限 L——本段统计量连续 > 0 的第
/// 1…L 天冻结，第 L + 1 天起水平恢复更新；统计量照常累积，越阈、确认、门与报红都不变。
///
/// 夹具：平静男性序列（`makeSyntheticRows`，RHR 残差 SD ≈ 0.55 bpm）从第 214 天起 RHR 每天 +0.1 bpm。滞后基线落后约 1.4 bpm，
/// RHR z ≈ 1.6 > k，统计量从第 219 天起一直 > 0；呼吸率与皮温平静，确认成立全被次要通道门挡下、不清零——2.6.0 下水平从第 219 天
/// 冻到末尾（111 天），长期层学不到这段 +11.6 bpm 的上升。这是 Task 5 实现者报告的复现。
@Suite("确认层冻结上限：引擎")
struct LevelFreezeCapTests {

    /// 35 岁男性、非训练者、无月经记录（与 `HardwareChangeEngineTests` 同一档案与种子）。
    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_924
    private let simulations = 500

    /// 缓慢上升夹具（见类型说明）。
    private let slowRise = SyntheticRows.rampingRHR(makeSyntheticRows(days: 330, seed: 7), from: 214, perDay: 0.1)
    /// 夹具上统计量连续 > 0 的那一段的第一天（之前是平静期的零星短段）。
    private let streakStart = 219

    private func replay(
        _ rows: [FeatureRow], cap: Int?, tuning: AcuteTuning = .production
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        EngineRunner.replay(
            rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations, levelFreezeCapDays: cap, tuning: tuning
        )
    }

    /// 缓慢上升夹具在 L = ∞ 上的整份指纹（2.10.0 源码；2.8.0–2.9.0 是 7_391_842_576_680_021_059，R-F1 的 SWC 带每日重算改了其中的
    /// `band` 与 `swc`）与九个无回归块特征的指纹（2.7.0 源码 4f27b38，修法之前；不含带，R-F1 不动它），见 `unboundedMatchesTwoPointSix`。
    /// TS-4 (1 November 2026): the macOS values stay the authority; the glibc values beside them (`PlatformFingerprint`) were
    /// computed on Linux from the ModelEngine 2.19.0 source and only guard the Linux check.
    private static let unboundedFingerprint: UInt64 = PlatformFingerprint.expected(
        macOS: 7_445_242_546_659_505_794, linux: 12_213_476_243_032_540_097
    )
    private static let unboundedWithoutRegressionTwoPointSeven: UInt64 = PlatformFingerprint.expected(
        macOS: 13_078_778_261_321_384_991, linux: 8_509_203_956_676_676_708
    )

    private func sleepRHRFindings(_ outputs: [DailyEngineOutput]) -> [LongTermFinding] {
        outputs.flatMap(\.longTermFindings).filter { $0.key == .sleepRHR }
    }

    // MARK: - L = ∞ 与 2.6.0

    /// L = ∞ 的每一步都与 2.6.0 同一冻结规则：冻结信号 = 统计量 > 0；新加的本段天数只记不用，不进指纹（`EngineFingerprint` 按 2.6.0
    /// 的形状编码确认层状态）。2.7.0 在这里钉的是 2.6.0 源码（2242d25）算出的整份指纹 11_305_586_125_875_791_958，逐位相等。
    ///
    /// 2.8.0（R4-5-2）起整份指纹换成 2.8.0 源码的值：夹具从第 219 天冻到末尾，睡眠 RHR 天天走 `.regressionOnly`，跨块协方差的修法
    /// 正改了它的数值。「L = ∞ 的冻结规则仍是 2.6.0 的」改由九特征指纹钉住：没有回归块的九个特征（含冻结期不更新水平的呼吸率、皮温、
    /// SpO2）只读冻结信号、不读有回归块的两个键，它们的指纹等于 2.7.0 源码（4f27b38）在 L = ∞ 上算出的值——而 2.7.0 在 L = ∞ 上与
    /// 2.6.0 逐位相同（上面的旧常量）。
    @Test("L = ∞（不设上限）的冻结规则与 2.6.0 相同：九个无回归块特征的指纹等于 2.7.0（= 2.6.0）源码的值，整份指纹是 2.10.0 的；水平从第 219 天冻到末尾，长期层一次不报")
    func unboundedMatchesTwoPointSix() throws {
        // 2.14.0（A3 采纳，裁定 R-P7-C13）只改急性层的设置；这条历史对照（与更早版本逐位相同）在 A3 之前的急性层上核，
        // `AcuteTuning.legacy` 在当前源码上与上一版逐位相同由 `AcuteTuningParityTests` 钉住。
        let result = replay(slowRise, cap: nil, tuning: .legacy)
        let whole = try EngineFingerprint.of(result)
        #expect(whole == Self.unboundedFingerprint)
        let withoutRegression = try EngineFingerprint.featuresWithoutRegression(result)
        #expect(withoutRegression == Self.unboundedWithoutRegressionTwoPointSeven)
        #expect(sleepRHRFindings(result.outputs).isEmpty)
        #expect(result.outputs[streakStart - 1].cusumStatistic == 0)
        #expect(result.outputs[streakStart...].allSatisfy { $0.cusumStatistic > 0 && !$0.cusumIsRed })
        #expect(result.outputs[streakStart...].contains { $0.cusumGateWithheld })
        #expect(result.snapshot.cusum.positiveStreakDays == 330 - streakStart)
    }

    // MARK: - 生产默认：L = 28（裁定 R4-5-1）

    /// 规格 7.1、15：冻结上限 28 天（`docs/replay-results.md` 第 11 节回放；控制者裁定 R4-5-1，2026-09-24）。写字面量：
    /// 常量或引擎默认任何一边走样都在这里翻红。
    @Test("生产默认 L = 28 天：常量是裁定值；不传上限的重放与显式传 28 逐位相同、与 L = ∞（2.6.0）不同；缓慢上升夹具第 294 天起报「睡眠 RHR 升高」")
    func productionDefaultIsRuledCap() throws {
        #expect(EngineParameters.CUSUM.levelFreezeCapDays == 28)
        let production = EngineRunner.replay(rows: slowRise, profile: profile, seed: seed, calibrationSimulations: simulations)
        let explicit = replay(slowRise, cap: 28)
        #expect(production.snapshot == explicit.snapshot)
        #expect(production.outputs == explicit.outputs)
        #expect(try EngineFingerprint.of(production) != Self.unboundedFingerprint)
        #expect(sleepRHRFindings(production.outputs).map(\.evaluatedAtDay) == [294, 322])
        // 逐日推进（EngineService 的增量路径）同样取默认上限。
        var snapshot = EngineRunner.replay(
            rows: Array(slowRise[0..<(streakStart + 28)]), profile: profile, seed: seed, calibrationSimulations: simulations
        ).snapshot
        var outputs: [DailyEngineOutput] = []
        for t in (streakStart + 28)..<slowRise.count {
            outputs.append(EngineRunner.advance(&snapshot, rows: slowRise, at: t))
        }
        #expect(snapshot == production.snapshot)
        #expect(outputs == Array(production.outputs[(streakStart + 28)...]))
    }

    // MARK: - 上限只放开冻结

    @Test("上限只放开冻结：统计量、越阈、红色、门、急性判定、基线 z 与行为层对任何 L 逐夜相同；DLM 水平与长期层不同")
    func capOnlyReleasesFreeze() {
        // 缓慢上升之外，第 120–122 天加三个感染样夜：确认层要有真的红色（门开、清零），也要有被门挡下的确认。
        var rows = slowRise
        for day in 120...122 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        let unbounded = replay(rows, cap: nil).outputs
        #expect(unbounded.contains { $0.cusumIsRed })
        #expect(unbounded.contains { $0.cusumGateWithheld })
        for cap in [0, 14] {
            let capped = replay(rows, cap: cap).outputs
            #expect(capped.map(\.cusumStatistic) == unbounded.map(\.cusumStatistic), "L = \(cap)")
            #expect(capped.map(\.cusumIsRed) == unbounded.map(\.cusumIsRed), "L = \(cap)")
            #expect(capped.map(\.cusumGateWithheld) == unbounded.map(\.cusumGateWithheld), "L = \(cap)")
            #expect(capped.map(\.acute) == unbounded.map(\.acute), "L = \(cap)")
            #expect(capped.map(\.acuteIsYellow) == unbounded.map(\.acuteIsYellow), "L = \(cap)")
            #expect(capped.map(\.labels) == unbounded.map(\.labels), "L = \(cap)")
            #expect(capped.map(\.baselineZ) == unbounded.map(\.baselineZ), "L = \(cap)")
            #expect(capped.map(\.behaviorFindings) == unbounded.map(\.behaviorFindings), "L = \(cap)")
            // 不是空测：水平确实走了不同的路。
            #expect(capped.map { $0.features[.sleepRHR]?.level } != unbounded.map { $0.features[.sleepRHR]?.level }, "L = \(cap)")
            #expect(sleepRHRFindings(capped) != sleepRHRFindings(unbounded), "L = \(cap)")
        }
    }

    // MARK: - 冻结的天数

    /// spo2 只有水平块（G = I、无回归）：冻结日的掩码 `.regressionOnly` 退化为不更新，水平 = 折扣先验 a = m，与前一日逐位相同；
    /// 不冻结且有观测的日子水平必然移动。夹具每夜都有 spo2、没有 TRAVEL，所以「水平与前一日相同」就是引擎当天的冻结信号。
    @Test("冻结上限在引擎里：本段第 1…L 天 spo2（单水平块）水平逐位不变，第 L + 1 天起逐日更新；不设上限时整段不变", arguments: [10, 14, 21, 28])
    func spo2LevelFrozenExactlyCapDays(cap: Int) throws {
        let outputs = replay(slowRise, cap: cap).outputs
        let unbounded = replay(slowRise, cap: nil).outputs
        func level(_ outputs: [DailyEngineOutput], _ t: Int) throws -> Double {
            try #require(outputs[t].features[.spo2]?.level)
        }
        #expect(try level(outputs, streakStart - 1) != level(outputs, streakStart - 2))
        for t in streakStart..<outputs.count {
            let frozen = t - streakStart + 1 <= cap
            #expect(try (level(outputs, t) == level(outputs, t - 1)) == frozen, "L = \(cap)，第 \(t) 天（本段第 \(t - streakStart + 1) 天）")
            #expect(try level(unbounded, t) == level(unbounded, t - 1), "L = ∞，第 \(t) 天")
        }
    }

    // MARK: - 缓慢上升被学到

    @Test("缓慢上升：上限 10 / 14 / 21 天在第 266 天、28 天在第 294 天首报「睡眠 RHR 升高」（此后每次评估都报）；不设上限一次不报")
    func slowRiseIsLearnedUnderCap() {
        let expectedFirst: [Int: Int] = [10: 266, 14: 266, 21: 266, 28: 294]
        for (cap, first) in expectedFirst.sorted(by: { $0.key < $1.key }) {
            let findings = sleepRHRFindings(replay(slowRise, cap: cap).outputs)
            #expect(findings.first?.evaluatedAtDay == first, "L = \(cap)")
            #expect(findings.map(\.evaluatedAtDay) == Array(stride(from: first, through: 322, by: 28)), "L = \(cap)")
            #expect(findings.allSatisfy { $0.cumulativeChange > EngineParameters.LongTerm.mcid[.sleepRHR] ?? 0 && !$0.isImprovement })
        }
        #expect(sleepRHRFindings(replay(slowRise, cap: nil).outputs).isEmpty)
    }

    // MARK: - 增量 = 全量

    /// 生产路径（`EngineService` 的检查点续跑）：不传上限，取裁定值 28；另跑一遍显式 L = 14，切点换成它的越限日。
    @Test("增量 = 全量：在越过冻结上限的前一天、当天、后一天（与本段第一天）切开、快照经 JSON 往返后续跑，快照与逐日输出与整段重放逐位相同（生产默认 28 与显式 14）", arguments: [nil, 14] as [Int?])
    func incrementalEqualsFullAcrossCap(explicitCap: Int?) throws {
        let cap = explicitCap ?? EngineParameters.CUSUM.levelFreezeCapDays
        let crossing = streakStart + cap   // 本段第 L + 1 天：第一个不冻结的日子
        func run(_ rows: [FeatureRow]) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
            explicitCap.map { replay(rows, cap: $0) }
                ?? EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations)
        }
        let full = run(slowRise)
        // 越限日前后冻结信号确实翻转（spo2 单水平块：冻结日水平与前一日相同）。
        #expect(full.outputs[crossing - 1].features[.spo2]?.level == full.outputs[crossing - 2].features[.spo2]?.level)
        #expect(full.outputs[crossing].features[.spo2]?.level != full.outputs[crossing - 1].features[.spo2]?.level)
        for split in [streakStart, crossing - 1, crossing, crossing + 1] {
            let partial = run(Array(slowRise[0..<split]))
            // 切点前一天记下的本段天数：第 219 天开段，所以切在 s 时已有 s − 219 天（切在 219 时为 nil）。
            #expect(partial.snapshot.cusum.positiveStreakDays == (split > streakStart ? split - streakStart : nil))
            var snapshot = try JSONDecoder().decode(EngineSnapshot.self, from: JSONEncoder().encode(partial.snapshot))
            #expect(snapshot == partial.snapshot)
            var outputs = partial.outputs
            for t in split..<slowRise.count {
                if let explicitCap {
                    outputs.append(EngineRunner.advance(&snapshot, rows: slowRise, at: t, levelFreezeCapDays: explicitCap))
                } else {
                    outputs.append(EngineRunner.advance(&snapshot, rows: slowRise, at: t))
                }
            }
            #expect(snapshot == full.snapshot, "L = \(cap)，从第 \(split) 天续跑")
            #expect(outputs == full.outputs, "L = \(cap)，从第 \(split) 天续跑")
        }
    }

    @Test("2.6.0 的快照（确认层状态没有 positiveStreakDays 键）解得开：本段天数解出 nil，其余字段不变")
    func legacySnapshotDecodes() throws {
        let snapshot = replay(Array(slowRise[0..<240]), cap: 14).snapshot
        #expect(snapshot.cusum.positiveStreakDays == 21)
        let encoded = try JSONEncoder().encode(snapshot)
        var json = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        var cusum = try #require(json["cusum"] as? [String: Any])
        #expect(cusum["positiveStreakDays"] as? Int == 21)
        cusum.removeValue(forKey: "positiveStreakDays")
        json["cusum"] = cusum
        let legacy = try JSONDecoder().decode(EngineSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        var expected = snapshot
        expected.cusum.positiveStreakDays = nil
        #expect(legacy == expected)
    }
}
