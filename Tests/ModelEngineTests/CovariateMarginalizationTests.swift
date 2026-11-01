import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import ModelEngine

/// 阶段 7 Task 14（裁定 R-P7-23，缺陷 9）：协变量统计量已建立而当夜缺列时，对缺列做高斯边缘化——F_j 取该列的经验均值、
/// 观测方差加 Var(x_j)·(a_j² + R_jj)——HRV / 睡眠 RHR 的观测照常入滤波；统计量未建立（冷启动）时与 2.11.0 相同、整条不入滤波。
@Suite("协变量缺失的高斯边缘化（阶段 7 Task 14，裁定 R-P7-23，缺陷 9）")
struct CovariateMarginalizationTests {

    // MARK: - 夹具

    /// ln rMSSD 的布局：水平 + 3 个回归项（规格 5.3），规格 5.1 的折扣与稳健参数。
    private static let spec = DLMSpec(
        blocks: [.level(discount: 0.97), .regression(count: 3, discount: 0.995)],
        varianceDiscount: 0.98, robustDF: 4, residualClip: 3
    )

    /// 回归块有非零均值、与水平和彼此相关的先验（学过一段时间的样子），正定。
    private func learnedState() -> FeatureFilterState {
        FeatureFilterState(dlm: DLMState(
            prior: [4.1, 0.02, -0.015, 0.03],
            covariance: [
                0.0100, 0.0004, -0.0002, 0.0003,
                0.0004, 0.0009, 0.0001, -0.0001,
                -0.0002, 0.0001, 0.0016, 0.0002,
                0.0003, -0.0001, 0.0002, 0.0100,
            ],
            degreesOfFreedom: 20, scale: 0.0225
        ))
    }

    /// 回归块先验协方差**对角**（与水平、彼此都不相关）。
    private func diagonalState() -> FeatureFilterState {
        FeatureFilterState(dlm: DLMState(
            prior: [4.1, 0.02, -0.015, 0.03],
            covariance: [
                0.0100, 0, 0, 0,
                0, 0.0009, 0, 0,
                0, 0, 0.0016, 0,
                0, 0, 0, 0.0100,
            ],
            degreesOfFreedom: 20, scale: 0.0225
        ))
    }

    /// 一个打分、无标签的平静夜（ln rMSSD ≈ 4.0，慢波充足，噪声倍数 1）。
    private func night(lnRMSSD: Double = 4.3) -> FeatureRow {
        makeSyntheticRows(days: 1, seed: 3).editing(0) { $0.lnRMSSD = lnRMSSD }[0]
    }

    private func established(_ values: [Double?], means: [Double], variances: [Double]) -> Regressors {
        Regressors(values: values, columnMeans: means, columnVariances: variances, isEstablished: true, indicator: 1, phase: nil)
    }

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let female = UserProfile(sex: .female, ageYears: 31, isRegularlyTrained: true, menstrualCycleLengthDays: 28)

    private func replay(
        _ rows: [FeatureRow], profile: UserProfile? = nil, tuning: AcuteTuning = .production
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        EngineRunner.replay(
            rows: rows, profile: profile ?? self.profile, seed: 20_260_918, calibrationSimulations: 500, tuning: tuning
        )
    }

    private func keys(_ output: DailyEngineOutput) -> [String] {
        output.degradations.map(\.key)
    }

    // MARK: - 滤波器一步

    @Test("统计量未建立 → UpdateMask.none：与 2.11.0 的「values 为 nil」逐位相同（后验 = 折扣先验，n、S 不变）")
    func unestablishedSkipsTheFilterLikeBefore() throws {
        let row = night()
        var unestablished = learnedState()
        let step = try #require(FeatureFilter.step(
            &unestablished, key: .lnRMSSD, spec: Self.spec, row: row,
            regressors: Regressors(values: [], columnMeans: [], columnVariances: [], isEstablished: false, indicator: 1, phase: nil),
            cusumFrozen: false
        ))
        var legacy = learnedState()
        _ = FeatureFilter.step(
            &legacy, key: .lnRMSSD, spec: Self.spec, row: row, regressors: Regressors(values: nil, indicator: 1, phase: nil),
            cusumFrozen: false
        )
        var reference = learnedState().dlm
        _ = DiscountDLM.step(
            &reference, spec: Self.spec, observation: DLMObservation(value: 4.3, regressors: [0, 0, 0], indicator: 1),
            mask: .none, processNoiseMultiplier: 1
        )
        #expect(unestablished == legacy)
        #expect(unestablished.dlm == reference)
        #expect(step.innovation == nil)
        #expect(unestablished.dlm.degreesOfFreedom == learnedState().dlm.degreesOfFreedom)
        #expect(unestablished.scoredNightCount == 1)   // 观测在：照样算 SCORED 夜（规格 5.6 只累积）
    }

    @Test("三列齐全 → 与 2.11.0 逐位相同：经验矩不进计算，结果等于按 2.11.0 形状（values: [Double]）构造的一步")
    func completeColumnsMatchTwoPointEleven() throws {
        let row = night()
        var withMoments = learnedState()
        let first = try #require(FeatureFilter.step(
            &withMoments, key: .lnRMSSD, spec: Self.spec, row: row,
            regressors: established([0.8, -0.3, 0.5], means: [0, 0, 0.3], variances: [1, 1, 0.25]), cusumFrozen: false
        ))
        var legacy = learnedState()
        let second = try #require(FeatureFilter.step(
            &legacy, key: .lnRMSSD, spec: Self.spec, row: row,
            regressors: Regressors(values: [0.8, -0.3, 0.5], indicator: 1, phase: nil), cusumFrozen: false
        ))
        var reference = learnedState().dlm
        let third = DiscountDLM.step(
            &reference, spec: Self.spec, observation: DLMObservation(value: 4.3, regressors: [0.8, -0.3, 0.5], indicator: 1),
            mask: .all, processNoiseMultiplier: 1
        )
        #expect(withMoments == legacy && first == second)
        #expect(withMoments.dlm == reference && first == third)
    }

    @Test("缺 strain：F₁ = 0、V′ = S + 1·(a₁² + R₁₁)，一步预测按 F̄ 与 V′；水平与已知列照常更新")
    func missingStrainUsesZeroAndInflatesVariance() throws {
        let state = learnedState()
        let model = DLMModel(spec: Self.spec)
        let (a, R) = DiscountDLM.discountedPrior(state.dlm, model: model, processNoiseMultiplier: 1)
        let F = [1, 0, -0.4, 0.2]
        let V = state.dlm.scale + 1 * (a[1] * a[1] + R[1, 1])
        let expectedMean = Matrix.dot(F, a)
        let expectedScale = Matrix.dot(F, R.multiplied(by: F)) + V

        var filtered = state
        let step = try #require(FeatureFilter.step(
            &filtered, key: .lnRMSSD, spec: Self.spec, row: night(),
            regressors: established([nil, -0.4, 0.2], means: [0, 0, 0.1], variances: [1, 1, 0.3]), cusumFrozen: false
        ))
        #expect(isApproximatelyEqual(step.forecastMean, expectedMean, tolerance: 1e-12))
        #expect(isApproximatelyEqual(step.forecastScale, expectedScale, tolerance: 1e-15))
        // 加项确实非零：比 V = S 的预测方差大 a₁² + R₁₁。
        #expect(step.forecastScale - (Matrix.dot(F, R.multiplied(by: F)) + state.dlm.scale) > 1e-4)
        // 入了滤波：有创新、水平动了、方差学习走了一步（n′ = δ_v·n + 1）。
        #expect(step.innovation != nil)
        #expect(filtered.dlm.mean[0] != a[0])
        #expect(filtered.dlm.mean[2] != a[2] && filtered.dlm.mean[3] != a[3])
        #expect(isApproximatelyEqual(filtered.dlm.degreesOfFreedom, 0.98 * 20 + 1, tolerance: 1e-12))
    }

    @Test("缺入睡偏移：第三列的经验矩 = 近 28 夜对当夜 28 日中位的偏移的均值与样本方差；F₃ 取这个均值")
    func missingBedtimeShiftUsesTwentyEightNightMean() throws {
        // 第 12–39 行（第 40 夜的 28 日窗）入睡相对 23:00 的偏移：14 夜 0、7 夜 +30 分、7 夜 −10 分 → 环形中位 23:00；
        // 偏移（小时）均值 = (7·0.5 − 7/6) / 28 = 1/12，样本方差 = (7·(1/4)² + 14·(1/12)² + 7·(5/12)²) / 27 = 1.75 / 27。
        var rows = makeSyntheticRows(days: 41, seed: 5)
        for (k, day) in (12..<40).enumerated() {
            let minutes: TimeInterval = k < 14 ? 0 : (k < 21 ? 30 : -10)
            rows = rows.editing(day) { $0.sleepOnset = SyntheticRows.epoch.addingTimeInterval(TimeInterval(day) * 86_400 + minutes * 60) }
        }
        rows = rows.editing(40) { $0.sleepOnset = nil }
        let regressors = CovariateBuilder.regressors(rows: rows, at: 40, profile: profile)
        #expect(regressors.isEstablished)
        #expect(regressors.missingColumns == [2])
        #expect(regressors.columnMeans[0] == 0 && regressors.columnMeans[1] == 0)
        #expect(regressors.columnVariances[0] == 1 && regressors.columnVariances[1] == 1)
        #expect(isApproximatelyEqual(regressors.columnMeans[2], 1.0 / 12, tolerance: 1e-12))
        #expect(isApproximatelyEqual(regressors.columnVariances[2], 1.75 / 27, tolerance: 1e-12))

        let state = learnedState()
        let (a, _) = DiscountDLM.discountedPrior(state.dlm, model: DLMModel(spec: Self.spec), processNoiseMultiplier: 1)
        var filtered = state
        let step = try #require(FeatureFilter.step(
            &filtered, key: .lnRMSSD, spec: Self.spec, row: rows[40], regressors: regressors, cusumFrozen: false
        ))
        let known = try #require(regressors.values[0])
        let sleep = try #require(regressors.values[1])
        let expected = a[0] + known * a[1] + sleep * a[2] + regressors.columnMeans[2] * a[3]
        #expect(isApproximatelyEqual(step.forecastMean, expected, tolerance: 1e-12))
    }

    @Test("边缘化后的一步预测方差 ≥ 该列取均值时（单调）：方差 > 0 时严格更大，缺两列 ≥ 缺一列；方差为 0 时相等")
    func marginalizedForecastVarianceIsMonotone() throws {
        var generator = SeededGenerator(seed: 0x4D41_5247)
        for _ in 0..<50 {
            var state = learnedState()
            for i in state.dlm.mean.indices {
                state.dlm.mean[i] += 0.05 * generator.nextGaussian()
            }
            let mean = 0.3 * generator.nextGaussian()
            let variance = 0.05 + generator.nextUnitOpen()
            let present = established([0.5, 0, mean], means: [0, 0, mean], variances: [1, 1, variance])
            let oneMissing = established([0.5, 0, nil], means: [0, 0, mean], variances: [1, 1, variance])
            let twoMissing = established([0.5, nil, nil], means: [0, 0, mean], variances: [1, 1, variance])
            let zeroVariance = established([0.5, 0, nil], means: [0, 0, mean], variances: [1, 1, 0])
            func scale(_ regressors: Regressors) throws -> Double {
                var copy = state
                return try #require(FeatureFilter.step(
                    &copy, key: .lnRMSSD, spec: Self.spec, row: night(), regressors: regressors, cusumFrozen: false
                )).forecastScale
            }
            let q0 = try scale(present)
            let q1 = try scale(oneMissing)
            let q2 = try scale(twoMissing)
            #expect(q1 > q0)
            #expect(q2 > q1)
            #expect(try scale(zeroVariance) == q0)
        }
    }

    @Test("缺列的 β 只经协方差联动：对角先验下均值不动、方差只随 S 的重估缩放；相关先验下才动。数百步混合缺列（含冻结日）协方差始终正定")
    func missingBetaMovesOnlyThroughCovariance() throws {
        // 对角：缺第一列（μ = 0）→ 增益第 1 分量为 0。
        let diagonal = diagonalState()
        let model = DLMModel(spec: Self.spec)
        let (a, R) = DiscountDLM.discountedPrior(diagonal.dlm, model: model, processNoiseMultiplier: 1)
        var isolated = diagonal
        _ = try #require(FeatureFilter.step(
            &isolated, key: .lnRMSSD, spec: Self.spec, row: night(lnRMSSD: 4.6),
            regressors: established([nil, 0.7, -0.3], means: [0, 0, 0], variances: [1, 1, 0.2]), cusumFrozen: false
        ))
        #expect(isolated.dlm.mean[1] == a[1])
        let rescale = isolated.dlm.scale / diagonal.dlm.scale
        #expect(isApproximatelyEqual(isolated.dlm.covariance[1 * 4 + 1], R[1, 1] * rescale, tolerance: 1e-15))
        // 相关先验：同一夜 β₁ 经它与水平、别的 β 的协方差被推动。
        var coupled = learnedState()
        let (coupledPrior, _) = DiscountDLM.discountedPrior(coupled.dlm, model: model, processNoiseMultiplier: 1)
        _ = try #require(FeatureFilter.step(
            &coupled, key: .lnRMSSD, spec: Self.spec, row: night(lnRMSSD: 4.6),
            regressors: established([nil, 0.7, -0.3], means: [0, 0, 0], variances: [1, 1, 0.2]), cusumFrozen: false
        ))
        #expect(coupled.dlm.mean[1] != coupledPrior[1])

        // 400 步：每步随机缺 0–3 列、1/5 的夜冻结（`.regressionOnly`）、偶有离群；Joseph 形式下协方差始终正定、全部有限。
        var generator = SeededGenerator(seed: 0x4A4F_5345)
        var state = learnedState()
        for day in 0..<400 {
            var values: [Double?] = [generator.nextGaussian(), generator.nextGaussian(), 0.5 * generator.nextGaussian()]
            for column in 0..<3 where generator.nextUnitOpen() < 0.25 {
                values[column] = nil
            }
            let outlier = generator.nextUnitOpen() < 0.03 ? 1.5 : 0
            let row = night(lnRMSSD: 4.1 + 0.15 * generator.nextGaussian() + outlier)
            _ = try #require(FeatureFilter.step(
                &state, key: .lnRMSSD, spec: Self.spec, row: row,
                regressors: established(values, means: [0, 0, 0.05], variances: [1, 1, 0.3]),
                cusumFrozen: generator.nextUnitOpen() < 0.2
            ))
            #expect(EngineRunner.isAdmissible(state), "第 \(day) 步")
            #expect(state.dlm.mean.allSatisfy(\.isFinite) && state.dlm.scale > 0, "第 \(day) 步")
        }
    }

    @Test("观测方差学习（δ_v）照常：n′ = δ_v·n + 1，S′ = (δ_v·n·S + S·z²) / n′，z 按边缘化后的 Q′ 标准化、裁剪 ±3")
    func varianceLearningUsesMarginalizedScale() throws {
        let state = learnedState()
        var filtered = state
        let step = try #require(FeatureFilter.step(
            &filtered, key: .lnRMSSD, spec: Self.spec, row: night(lnRMSSD: 4.45),
            regressors: established([0.2, nil, nil], means: [0, 0, -0.05], variances: [1, 1, 0.4]), cusumFrozen: false
        ))
        let n = state.dlm.degreesOfFreedom
        let S = state.dlm.scale
        let innovation = try #require(step.innovation)
        let z = min(max(innovation / step.forecastScale.squareRoot(), -3), 3)
        #expect(isApproximatelyEqual(try #require(step.standardizedInnovation), z, tolerance: 1e-15))
        let nNew = 0.98 * n + 1
        #expect(isApproximatelyEqual(filtered.dlm.degreesOfFreedom, nNew, tolerance: 1e-12))
        #expect(isApproximatelyEqual(filtered.dlm.scale, (0.98 * n * S + S * z * z) / nNew, tolerance: 1e-15))
        #expect(step.robustWeight == 5 / (4 + z * z))
    }

    // MARK: - 引擎

    @Test("占位行之后的那一夜（缺陷 9 的原场景）：现在入滤波——ln rMSSD 与睡眠 RHR 有标准化创新、n 走一步，记 regressors.marginalized")
    func nightAfterPlaceholderNowEntersTheFilter() throws {
        let rows = SyntheticRows.covariateGaps()
        var snapshot = EngineSnapshot.initial(profile: profile, seed: 20_260_918, calibrationSimulations: 500)
        var outputs: [DailyEngineOutput] = []
        var before: [FeatureKey: Double] = [:]
        for t in rows.indices {
            if t == 113 {
                for key in [FeatureKey.lnRMSSD, .sleepRHR] { before[key] = snapshot.filters[key]?.dlm.degreesOfFreedom }
            }
            outputs.append(EngineRunner.advance(&snapshot, rows: rows, at: t))
            if t == 113 {
                for key in [FeatureKey.lnRMSSD, .sleepRHR] {
                    #expect(snapshot.filters[key]?.dlm.degreesOfFreedom != before[key], "\(key)")
                }
            }
        }
        // 第 110–112 行是占位行：协变量已建立（缺 TST 与入睡），记 marginalized（没有观测，本来也不入滤波）。
        #expect(keys(outputs[111]).contains("regressors.marginalized") && keys(outputs[111]).contains("night.unscored"))
        for t in [41, 60, 75, 91, 113, 130, 151, 170, 180, 220] {
            let output = outputs[t]
            #expect(keys(output).contains("regressors.marginalized"), "第 \(t) 夜")
            #expect(!keys(output).contains("regressors.missing"), "第 \(t) 夜")
            #expect(output.features[.lnRMSSD]?.standardizedInnovation != nil, "第 \(t) 夜")
            #expect(output.features[.sleepRHR]?.standardizedInnovation != nil, "第 \(t) 夜")
        }
        // 冷启动前的夜仍是「未建立」，整条不入滤波。
        #expect(keys(outputs[5]).contains("regressors.missing"))
        #expect(outputs[5].features[.lnRMSSD]?.standardizedInnovation == nil)
        // 缺列之外的夜不记任何协变量降级。
        #expect(!keys(outputs[100]).contains { $0.hasPrefix("regressors.") })
        // 数值完好：没有一天一步被拒。
        #expect(outputs.allSatisfy { output in !output.degradations.contains { $0.key.hasSuffix(".nonFinite") || $0.key.hasSuffix(".notPositiveDefinite") } })
    }

    @Test("长期层专用趋势滤波器（R-F2）共用 FeatureFilter.step，同一规则自动生效：缺列的夜它也入滤波")
    func longTermTrendFilterAlsoMarginalizes() {
        let rows = SyntheticRows.covariateGaps()
        var snapshot = EngineSnapshot.initial(profile: profile, seed: 20_260_918, calibrationSimulations: 500)
        for t in 0..<113 {
            _ = EngineRunner.advance(&snapshot, rows: rows, at: t)
        }
        let before = snapshot.longTermTrends[.lnRMSSD]?.filter.dlm
        _ = EngineRunner.advance(&snapshot, rows: rows, at: 113)
        let after = snapshot.longTermTrends[.lnRMSSD]?.filter.dlm
        #expect(before != nil && after != nil)
        #expect(after?.degreesOfFreedom != before?.degreesOfFreedom)   // .none 不动 n；入滤波才走 n′ = δ_v·n + 1
    }

    @Test("增量 = 全量（检查点 JSON 往返续跑）；快照带的是新版本号，2.11.0 的快照版本对不上 → EngineService 全量重放一次（EngineCheckpointTests）")
    func incrementalEqualsFullAcrossCheckpoints() throws {
        let rows = SyntheticRows.covariateGaps()
        let full = replay(rows)
        var snapshot = EngineSnapshot.initial(profile: profile, seed: 20_260_918, calibrationSimulations: 500)
        var outputs: [DailyEngineOutput] = []
        for t in rows.indices {
            if t % 30 == 0 {
                snapshot = try JSONDecoder().decode(EngineSnapshot.self, from: JSONEncoder().encode(snapshot))
            }
            outputs.append(EngineRunner.advance(&snapshot, rows: rows, at: t))
        }
        #expect(outputs == full.outputs)
        #expect(snapshot == full.snapshot)
        #expect(full.snapshot.engineVersion == ModelEngine.version)
        let oldJSON = try String(decoding: JSONEncoder().encode(full.snapshot), as: UTF8.self)
            .replacingOccurrences(of: "\"engineVersion\":\"\(ModelEngine.version)\"", with: "\"engineVersion\":\"2.11.0\"")
        let old = try JSONDecoder().decode(EngineSnapshot.self, from: Data(oldJSON.utf8))
        #expect(old.engineVersion == "2.11.0" && old.engineVersion != ModelEngine.version)
    }

    @Test("Regressors 旧形状兼容：values: [Double]? 的构造 = 已建立且齐全 / 未建立；不是引擎状态，快照 JSON 的键在边缘化前后不变")
    func regressorsLegacyShapeAndSnapshotLayout() throws {
        let complete = Regressors(values: [0.1, 0.2, 0.3], indicator: 1, phase: 0.5)
        #expect(complete.isEstablished && complete.completeValues == [0.1, 0.2, 0.3] && complete.missingColumns.isEmpty)
        #expect(complete.values == [0.1, 0.2, 0.3] && complete.indicator == 1 && complete.phase == 0.5)
        let missing = Regressors(values: nil, indicator: 0, phase: nil)
        #expect(!missing.isEstablished && missing.completeValues == nil && !missing.isMarginalized && missing.values.isEmpty)

        let rows = SyntheticRows.covariateGaps()
        let beforeGap = replay(Array(rows[0..<41])).snapshot
        let afterGap = replay(Array(rows[0..<42])).snapshot
        func keys(_ snapshot: EngineSnapshot) throws -> Set<String> {
            let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(snapshot)) as? [String: Any]
            return Set(object?.keys.map { $0 } ?? [])
        }
        #expect(try keys(beforeGap) == keys(afterGap))
        let filterKeys = try JSONSerialization.jsonObject(with: JSONEncoder().encode(afterGap.filters[.lnRMSSD])) as? [String: Any]
        #expect(Set(filterKeys?.keys.map { $0 } ?? []) == ["dlm", "hardwareChangeDaysRemaining", "consecutiveMissing", "scoredNightCount"])
    }

    @Test("FeatureStateGuard 在边缘化步上照常：第 91 夜（缺 strain、7 的倍数）一步被采纳并记进每周状态")
    func stateGuardRecordsMarginalizedSteps() {
        let rows = SyntheticRows.covariateGaps()
        var snapshot = EngineSnapshot.initial(profile: profile, seed: 20_260_918, calibrationSimulations: 500)
        var output: DailyEngineOutput?
        for t in 0...91 {
            output = EngineRunner.advance(&snapshot, rows: rows, at: t)
        }
        #expect(output.map { $0.degradations.map(\.key) }?.contains("regressors.marginalized") == true)
        for key in [FeatureKey.lnRMSSD, .sleepRHR] {
            let guardState = snapshot.stateGuards[key]
            #expect(guardState?.checkpoints.last?.day == 91, "\(key)")
            #expect(guardState?.checkpoints.last?.dlm == snapshot.filters[key]?.dlm, "\(key)")
            #expect(guardState?.rejectedStreak == 0, "\(key)")
        }
    }

    // MARK: - 无关路径指纹（2.11.0 源码在同一夹具上算出）

    /// 急性层、确认层、SWC 带、行为层与没有回归块的九个特征都不读 ln rMSSD / 睡眠 RHR 的 DLM：去掉这两个键的 DLM 与长期发现后，
    /// 有缺列夜的序列（`mixed` 的第 103 夜；`covariateGaps` 的十余夜，含冻结期里的第 151 夜与三列全缺的第 220 夜）逐位不变。
    /// 常量是 2.11.0 源码（main 3252a45，改动之前）在同一夹具上算出的（跑两次相同）；女性档案（无锚点、dayIndex 占位的 Fourier 块）另钉一份。
    @Test("新版在 ln rMSSD / 睡眠 RHR 两个 DLM 之外逐位不变：三条有缺列夜的序列上不收这两个键的指纹等于 2.11.0 源码的值")
    func everythingButTheCovariateFiltersMatchesTwoPointEleven() throws {
        // 2.14.0（A3 采纳，裁定 R-P7-C13）只改急性层的设置；T14 相对 2.11.0 的这两条证据在 A3 之前的急性层（`.legacy`）上核，
        // `.legacy` 在 2.14.0 源码上与 2.13.0 逐位相同由 `AcuteTuningParityTests` 钉住。
        var mixed = makeSyntheticRows(days: 120, seed: 11)
        mixed = SyntheticRows.injectingDrinkingNight(mixed, at: 30)
        for day in 80...81 {
            mixed = SyntheticRows.injectingIllnessNight(mixed, at: day)
        }
        mixed = SyntheticRows.replacingWithMissing(mixed, at: 100..<103)
        let gaps = SyntheticRows.covariateGaps()
        let hashes = [
            try EngineFingerprint.withoutCovariateFilters(replay(mixed, tuning: .legacy)),
            try EngineFingerprint.withoutCovariateFilters(replay(gaps, tuning: .legacy)),
            try EngineFingerprint.withoutCovariateFilters(replay(gaps, profile: female, tuning: .legacy)),
        ]
        // TS-4: the macOS values (2.11.0) stay the authority; the glibc values (`PlatformFingerprint`, computed on Linux from the
        // 2.19.0 source) only guard the Linux check.
        let macOS: [UInt64] = [13_399_386_331_203_710_865, 6_730_417_136_727_371_705, 16_655_745_342_687_873_367]
        let linux: [UInt64] = [11_974_607_137_092_278_150, 319_391_421_030_654_201, 12_103_339_024_508_950_625]
        #expect(hashes == PlatformFingerprint.expected(macOS: macOS, linux: linux))
    }

    /// 同一夹具上整份指纹（含两个协变量键）必须变：边缘化正是要改这两个 DLM 在缺列夜的更新。新值在本任务源码上跑两次相同后钉住；
    /// 2.11.0 的旧值留在注释里：male 2_232_414_827_114_262_228、female 17_494_547_351_785_318_932、长期趋势 12_443_015_076_765_542_064。
    @Test("缺列夜的两个 DLM 确实变了：covariateGaps 的整份指纹与长期趋势指纹不等于 2.11.0 的，钉住新值")
    func covariateFiltersChangeOnGapNights() throws {
        // 2.14.0（A3 采纳，裁定 R-P7-C13）只改急性层的设置；T14 相对 2.11.0 的这两条证据在 A3 之前的急性层（`.legacy`）上核，
        // `.legacy` 在 2.14.0 源码上与 2.13.0 逐位相同由 `AcuteTuningParityTests` 钉住。
        let gaps = SyntheticRows.covariateGaps()
        let male = replay(gaps, tuning: .legacy)
        let female = replay(gaps, profile: female, tuning: .legacy)
        let old: [UInt64] = [2_232_414_827_114_262_228, 17_494_547_351_785_318_932, 12_443_015_076_765_542_064]
        let new = [try EngineFingerprint.of(male), try EngineFingerprint.of(female), try EngineFingerprint.longTermTrend(male)]
        // The 2.11.0 values are macOS values, so this inequality bites on macOS; on Linux the glibc bits differ from them anyway.
        #expect(zip(old, new).allSatisfy { $0 != $1 })
        // TS-4: the macOS values stay the authority; the glibc values (`PlatformFingerprint`, computed on Linux from the 2.19.0
        // source) only guard the Linux check. The long-term trend fingerprint has the same bits on both platforms.
        let macOS: [UInt64] = [6_341_519_827_248_992_955, 9_883_851_151_525_644_332, 1_496_017_733_922_003_900]
        let linux: [UInt64] = [16_971_729_951_090_917_563, 13_418_556_327_412_817_159, 1_496_017_733_922_003_900]
        #expect(new == PlatformFingerprint.expected(macOS: macOS, linux: linux))
    }
}
