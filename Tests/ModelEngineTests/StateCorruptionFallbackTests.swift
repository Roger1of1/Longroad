import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 规格 12「模型状态损坏（NaN、协方差非正定）→ 该特征回退到上一周快照；若无快照则重新初始化并标『校准中』」（ModelEngine 2.9.0，
/// 阶段 4 收口）。2.8.0 的 `.regressionOnly` 修法之后正常序列里已经复现不出坏状态（R4-5-2 之前的旧行为），所以这里直接构造坏快照：
/// 在一份正常快照上把某个特征的协方差改成不定、或把均值改成 NaN，再逐日推进。
@Suite("模型状态损坏兜底（规格 12）")
struct StateCorruptionFallbackTests {

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_924
    private let simulations = 500
    private let rows = makeSyntheticRows(days: 100, seed: 7)

    private func replay(_ rows: [FeatureRow]) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations)
    }

    /// 从 `snapshot` 起逐日推进 `range`；`roundTrip` 时每天之间把快照 JSON 编解码一次（模拟落盘再读回）。
    private func advance(
        _ snapshot: inout EngineSnapshot, over range: Range<Int>, rows: [FeatureRow], roundTrip: Bool = false
    ) throws -> [Int: DailyEngineOutput] {
        var outputs: [Int: DailyEngineOutput] = [:]
        for t in range {
            outputs[t] = EngineRunner.advance(&snapshot, rows: rows, at: t)
            if roundTrip {
                snapshot = try JSONDecoder().decode(EngineSnapshot.self, from: try JSONEncoder().encode(snapshot))
            }
        }
        return outputs
    }

    private func keys(_ output: DailyEngineOutput?, for feature: FeatureKey) -> [String] {
        (output?.degradations ?? []).map(\.key).filter { $0.hasPrefix(feature.rawValue + ".") }
    }

    /// 睡眠 RHR 的趋势块 [水平, 斜率] 的相关系数改成 3（|ρ| > 1）：对角全正、水平方差照样为正，但矩阵不定。
    private func makingTrendBlockIndefinite(_ dlm: DLMState) -> DLMState {
        var broken = dlm
        let dimension = dlm.mean.count
        let cross = 3 * (dlm.covariance[0] * dlm.covariance[dimension + 1]).squareRoot()
        broken.covariance[1] = cross
        broken.covariance[dimension] = cross
        return broken
    }

    // MARK: - 正定判定

    @Test("正定判定：Cholesky 主元全 > 0；不定、半正定奇异、负对角、非有限、长度不符都不算")
    func positiveDefiniteCheck() {
        #expect(EngineRunner.isPositiveDefinite([1], dimension: 1))
        #expect(EngineRunner.isPositiveDefinite([4, 1, 1, 3], dimension: 2))
        #expect(EngineRunner.isPositiveDefinite([2, -1, 0, -1, 2, -1, 0, -1, 2], dimension: 3))
        #expect(!EngineRunner.isPositiveDefinite([1, 2, 2, 1], dimension: 2), "特征值 3 与 −1")
        #expect(!EngineRunner.isPositiveDefinite([1, 1, 1, 1], dimension: 2), "半正定奇异")
        #expect(!EngineRunner.isPositiveDefinite([-1], dimension: 1))
        #expect(!EngineRunner.isPositiveDefinite([0], dimension: 1))
        #expect(!EngineRunner.isPositiveDefinite([1, .nan, .nan, 1], dimension: 2))
        #expect(!EngineRunner.isPositiveDefinite([.infinity], dimension: 1))
        #expect(!EngineRunner.isPositiveDefinite([1, 0, 0], dimension: 2))
        #expect(!EngineRunner.isPositiveDefinite([], dimension: 0))
    }

    // MARK: - 健康序列不触发

    @Test("健康序列上兜底从不触发：没有一步被拒、没有回退或重新初始化、没有特征在校准中；每个特征留最近两份每周状态（行下标 7 的倍数）")
    func healthySequenceNeverTriggers() {
        let result = replay(rows)
        let guardKeys = ["notPositiveDefinite", "nonFinite", "restored", "reinitialized"]
        for output in result.outputs {
            #expect(!output.degradations.contains { degradation in guardKeys.contains { degradation.key.hasSuffix("." + $0) } })
            #expect(output.recalibratingFeatures == nil)
            #expect(output.features.count == FeatureKey.allCases.count, "第 \(output.dayIndex) 天")
        }
        #expect(Set(result.snapshot.stateGuards.keys) == Set(FeatureKey.allCases))
        for key in FeatureKey.allCases {
            let state = result.snapshot.stateGuards[key]
            #expect(state?.rejectedStreak == 0)
            #expect(state?.reinitializedAtDay == nil)
            #expect(state?.checkpoints.map(\.day) == [91, 98], "\(key.rawValue)")
        }
        // 第 98 天记下的就是那天处理完的状态。
        let through98 = replay(Array(rows[0...98])).snapshot
        #expect(result.snapshot.stateGuards[.sleepRHR]?.checkpoints.last?.dlm == through98.filters[.sleepRHR]?.dlm)
    }

    // MARK: - 回退到上一周

    @Test("睡眠 RHR 协方差不定（对角全正，只有相关 > 1）：第 60–62 天每步被拒（非正定）、当天无输出；第 62 天回退到第 49 天的状态、中间 13 天按缺失推进；此后恢复输出、水平追回平静序列")
    func indefiniteCovarianceRestoresLastWeek() throws {
        var snapshot = replay(Array(rows[0..<60])).snapshot
        #expect(snapshot.stateGuards[.sleepRHR]?.checkpoints.map(\.day) == [49, 56])
        let checkpoint49 = try #require(snapshot.stateGuards[.sleepRHR]?.checkpoints.first?.dlm)
        let dlm = try #require(snapshot.filters[.sleepRHR]?.dlm)
        snapshot.filters[.sleepRHR]?.dlm = makingTrendBlockIndefinite(dlm)
        #expect(!EngineRunner.isPositiveDefinite(snapshot.filters[.sleepRHR]?.dlm.covariance ?? [], dimension: dlm.mean.count))
        #expect((snapshot.filters[.sleepRHR]?.dlm.covariance.first ?? -1) > 0, "水平方差为正：R-2-2 的有限性检查挡不住它")
        let injected = snapshot

        let outputs = try advance(&snapshot, over: 60..<100, rows: rows)

        // 第 62 天换进去的 = 第 49 天的状态按缺失推进 13 天（后验 = 折扣先验）；计数照当前的留着（被拒的三天不计，R-2-2 不写回）。
        var through62 = injected
        _ = try advance(&through62, over: 60..<63, rows: rows)
        let model = DLMModel(spec: FeatureModelSpecs.spec(for: .sleepRHR, profile: profile))
        let missing = DLMObservation(value: nil, regressors: Array(repeating: 0, count: model.regressionIndices.count))
        var evolved = checkpoint49
        for _ in 0..<13 {
            _ = DiscountDLM.step(&evolved, model: model, observation: missing, mask: .none, processNoiseMultiplier: 1)
        }
        #expect(through62.filters[.sleepRHR]?.dlm == evolved)
        #expect(through62.filters[.sleepRHR]?.scoredNightCount == injected.filters[.sleepRHR]?.scoredNightCount)
        #expect(through62.stateGuards[.sleepRHR]?.checkpoints.map(\.day) == [49])

        for t in 60...62 {
            #expect(outputs[t]?.features[.sleepRHR] == nil, "第 \(t) 天")
            #expect(keys(outputs[t], for: .sleepRHR).contains("sleepRHR.notPositiveDefinite"), "第 \(t) 天")
        }
        #expect(!keys(outputs[61], for: .sleepRHR).contains("sleepRHR.restored"))
        let restored = try #require(outputs[62]?.degradations.first { $0.key == "sleepRHR.restored" })
        #expect(restored.reason.contains("第 49 天") && restored.reason.contains("13 天"))
        #expect(!keys(outputs[62], for: .sleepRHR).contains("sleepRHR.reinitialized"))
        // 其余特征不受影响。
        for t in 60..<100 {
            #expect(outputs[t]?.features.count == FeatureKey.allCases.count - (t <= 62 ? 1 : 0), "第 \(t) 天")
            #expect(outputs[t]?.recalibratingFeatures == nil)
        }
        // 第 63 天起睡眠 RHR 照常输出，状态正定；比第 49 天新的那份（第 56 天）已丢，之后逢 7 的倍数照记。
        let guardState = try #require(snapshot.stateGuards[.sleepRHR])
        #expect(guardState.rejectedStreak == 0)
        #expect(guardState.checkpoints.map(\.day) == [91, 98])
        #expect(EngineRunner.isPositiveDefinite(snapshot.filters[.sleepRHR]?.dlm.covariance ?? [], dimension: dlm.mean.count))
        let reference = replay(rows).outputs
        for t in 63..<100 {
            let level = try #require(outputs[t]?.features[.sleepRHR]?.level, "第 \(t) 天")
            #expect(level.isFinite)
        }
        let recovered = try #require(outputs[99]?.features[.sleepRHR]?.level)
        let untouched = try #require(reference[99].features[.sleepRHR]?.level)
        #expect(abs(recovered - untouched) < 0.05, "回退后 37 天：\(recovered) vs 未损坏 \(untouched)")
    }

    @Test("均值被写成 NaN：R-2-2 每步被拒（非有限）；连续 3 天后回退到一周前的状态并恢复输出")
    func nanMeanRestoresLastWeek() throws {
        var snapshot = replay(Array(rows[0..<60])).snapshot
        snapshot.filters[.lnRMSSD]?.dlm.mean[0] = .nan
        let outputs = try advance(&snapshot, over: 60..<80, rows: rows)
        for t in 60...62 {
            #expect(outputs[t]?.features[.lnRMSSD] == nil)
            #expect(keys(outputs[t], for: .lnRMSSD).contains("lnRMSSD.nonFinite"))
        }
        #expect(keys(outputs[62], for: .lnRMSSD).contains("lnRMSSD.restored"))
        for t in 63..<80 {
            #expect(outputs[t]?.features[.lnRMSSD]?.level.isFinite == true, "第 \(t) 天")
        }
    }

    @Test("兜底判定只依赖行与快照：逐日推进之间把快照 JSON 编解码一次（落盘再读回），输出与快照逐位相同")
    func fallbackSurvivesSnapshotRoundTrip() throws {
        var base = replay(Array(rows[0..<60])).snapshot
        let dlm = try #require(base.filters[.sleepRHR]?.dlm)
        base.filters[.sleepRHR]?.dlm = makingTrendBlockIndefinite(dlm)
        var direct = base
        var persisted = base
        let directOutputs = try advance(&direct, over: 60..<75, rows: rows)
        let persistedOutputs = try advance(&persisted, over: 60..<75, rows: rows, roundTrip: true)
        #expect(directOutputs == persistedOutputs)
        #expect(direct == persisted)
        #expect(keys(directOutputs[62], for: .sleepRHR).contains("sleepRHR.restored"))
    }

    // MARK: - 没有上一周：重新初始化

    @Test("第 3 天起坏、还没有一周前的状态：第 5 天重新初始化为先验，第 5–60 天「校准中」（56 天），此后清除；输出第 6 天起恢复")
    func noWeekOldStateReinitializes() throws {
        var snapshot = replay(Array(rows[0..<3])).snapshot
        #expect(snapshot.stateGuards[.lnRMSSD]?.checkpoints.map(\.day) == [0])
        snapshot.filters[.lnRMSSD]?.dlm.mean[0] = .nan
        let outputs = try advance(&snapshot, over: 3..<70, rows: rows)

        let reinitialized = try #require(outputs[5]?.degradations.first { $0.key == "lnRMSSD.reinitialized" })
        #expect(reinitialized.reason.contains("校准中"))
        #expect(!keys(outputs[5], for: .lnRMSSD).contains("lnRMSSD.restored"))
        for t in 3...4 {
            #expect(outputs[t]?.recalibratingFeatures == nil, "第 \(t) 天还没判损坏")
        }
        for t in 5...60 {
            #expect(outputs[t]?.recalibratingFeatures == [.lnRMSSD], "第 \(t) 天")
        }
        for t in 61..<70 {
            #expect(outputs[t]?.recalibratingFeatures == nil, "第 \(t) 天")
        }
        for t in 6..<70 {
            #expect(outputs[t]?.features[.lnRMSSD]?.level.isFinite == true, "第 \(t) 天")
        }
        let guardState = try #require(snapshot.stateGuards[.lnRMSSD])
        #expect(guardState.reinitializedAtDay == nil)
        #expect(guardState.checkpoints.map(\.day) == [56, 63])
        // 重新初始化换进去的是冷启动的那份先验，计数（打分夜数）照当前的留着。
        var probe = replay(Array(rows[0..<3])).snapshot
        probe.filters[.lnRMSSD]?.dlm.mean[0] = .nan
        _ = try advance(&probe, over: 3..<6, rows: rows)
        #expect(probe.filters[.lnRMSSD]?.dlm == FeatureModelSpecs.prior(for: .lnRMSSD, profile: profile, warmup: []))
        #expect(probe.filters[.lnRMSSD]?.scoredNightCount == 3, "第 0–2 天计了 3 夜，被拒的三天不计（R-2-2 不写回），重新初始化不清零")
    }

    // MARK: - 校准中：长期层不评估

    @Test("「校准中」的键长期层不评估：缓慢上升夹具第 294 天本该报睡眠 RHR 升高；同一份快照标它在第 284 天重新初始化过，第 294 天就不报，VO2 max 与步速照常评估")
    func recalibratingKeySkipsLongTerm() throws {
        let slowRise = SyntheticRows.rampingRHR(makeSyntheticRows(days: 300, seed: 7), from: 214, perDay: 0.1)
        let before = replay(Array(slowRise[0..<294])).snapshot
        var reference = before
        let expected = EngineRunner.advance(&reference, rows: slowRise, at: 294)
        #expect(expected.longTermFindings.contains { $0.key == .sleepRHR && !$0.isImprovement }, "前提：第 294 天本该报")

        var marked = before
        marked.stateGuards[.sleepRHR, default: FeatureStateGuard()].reinitializedAtDay = 284
        let output = EngineRunner.advance(&marked, rows: slowRise, at: 294)
        #expect(output.recalibratingFeatures == [.sleepRHR])
        #expect(!output.longTermFindings.contains { $0.key == .sleepRHR })
        #expect(output.longTermFindings.filter { $0.key != .sleepRHR } == expected.longTermFindings.filter { $0.key != .sleepRHR })
        #expect(output.features == expected.features, "只挡长期层，特征输出照出")
    }

    // MARK: - Codable

    @Test("2.8.0 的快照 JSON 没有 stateGuards：解出空字典；输出没有 recalibratingFeatures 键时解出 nil，正常日子编码不写这个键")
    func codableBackwardCompatibility() throws {
        let result = replay(Array(rows[0..<10]))
        var object = try #require(
            try JSONSerialization.jsonObject(with: try JSONEncoder().encode(result.snapshot)) as? [String: Any]
        )
        #expect(object["stateGuards"] != nil)
        object.removeValue(forKey: "stateGuards")
        let legacy = try JSONDecoder().decode(EngineSnapshot.self, from: try JSONSerialization.data(withJSONObject: object))
        #expect(legacy.stateGuards.isEmpty)

        let encoded = try JSONEncoder().encode(result.outputs[9])
        #expect(!(String(bytes: encoded, encoding: .utf8) ?? "").contains("recalibratingFeatures"))
        #expect(try JSONDecoder().decode(DailyEngineOutput.self, from: encoded) == result.outputs[9])
    }
}
