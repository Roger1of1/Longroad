import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

@Suite("EngineRunner：流水线、快照、重放确定性、增量 = 全量")
struct EngineRunnerTests {

    // MARK: - 夹具

    /// 35 岁男性、非训练者、无月经记录：状态布局最简（lnRMSSD 4 维、sleepRHR 5 维，无 Fourier 块）。
    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    /// 引擎种子（只用于 AR(1) 校准）。
    private let seed: UInt64 = 20_260_918

    private func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
        abs(a - b) <= tolerance
    }

    private func scoredNights(_ snapshot: EngineSnapshot, _ key: FeatureKey) throws -> Int {
        try #require(snapshot.filters[key]).scoredNightCount
    }

    private func degradationKeys(_ output: DailyEngineOutput) -> [String] {
        output.degradations.map(\.key)
    }

    // MARK: - 重放确定性与增量 = 全量

    @Test("同一 120 天序列重放两次：快照与逐日输出逐位相同；平静序列上急性层与确认层从不触发")
    func replayTwiceIsIdentical() {
        let rows = makeSyntheticRows(days: 120, seed: 7)
        let first = EngineRunner.replay(rows: rows, profile: profile, seed: seed)
        let second = EngineRunner.replay(rows: rows, profile: profile, seed: seed)
        #expect(first.snapshot == second.snapshot)
        #expect(first.outputs == second.outputs)
        #expect(first.outputs.count == 120)
        #expect(first.outputs.map(\.dayIndex) == Array(0..<120))
        #expect(first.outputs.map(\.cycleID) == rows.map(\.cycleID))
        #expect(first.snapshot.lastDayIndex == 119)
        #expect(first.snapshot.lastCycleID == rows[119].cycleID)
        #expect(first.snapshot.firstScoredDay == 0)
        #expect(first.snapshot.engineVersion == ModelEngine.version)
        #expect(first.snapshot.seed == seed)
        // 夹具承诺（文件顶部的 |z| 上界）：全程无判定、无黄、无红；第 28 天起带可用。其它测试的「只在注入日出事」都靠这条。
        #expect(first.outputs.allSatisfy { $0.acute == .none && !$0.acuteIsYellow && !$0.cusumIsRed })
        #expect(first.outputs[28...].allSatisfy { $0.band != .unavailable })
        #expect(first.outputs.allSatisfy { $0.features.count == FeatureKey.allCases.count })
    }

    @Test("重放到第 120 天 == 重放到第 100 天再 advance 20 次（advance 不得偷看 t 之后的行）")
    func incrementalEqualsFullReplay() {
        let rows = makeSyntheticRows(days: 120, seed: 7)
        let full = EngineRunner.replay(rows: rows, profile: profile, seed: seed)
        let partial = EngineRunner.replay(rows: Array(rows[0..<100]), profile: profile, seed: seed)
        var snapshot = partial.snapshot
        var outputs = partial.outputs
        for t in 100..<120 {
            outputs.append(EngineRunner.advance(&snapshot, rows: rows, at: t, profile: profile))
        }
        #expect(snapshot == full.snapshot)
        #expect(outputs == full.outputs)
        // 第 100…119 天里有一次重校准（第 115 天）：增量路径与全量路径的种子都来自快照
        #expect(snapshot.lastCalibrationDay == 115)
    }

    @Test("含缺失行的序列同样逐位可重放、增量 = 全量：缺失日 11 条 <key>.missing 的顺序由 FeatureKey.allCases 固定，无序遍历字典会在这里翻红")
    func replayWithMissingRowsIsDeterministic() {
        // 平静序列每天最多一条 .missing（vo2Max 非 7 的倍数日），第 6 步的遍历顺序在 degradations 里看不出来；
        // 缺失行让 11 个特征同日各记一条，顺序 = 遍历顺序。Swift 对每个 Dictionary 实例独立播种哈希表，
        // 无序遍历连同一进程内两次 replay 都不相同（变异 (b) 实测 0/20 相同）。
        let rows = SyntheticRows.replacingWithMissing(
            SyntheticRows.replacingWithMissing(makeSyntheticRows(days: 70, seed: 19), at: 40..<41), at: 60..<62
        )
        let first = EngineRunner.replay(rows: rows, profile: profile, seed: seed)
        let second = EngineRunner.replay(rows: rows, profile: profile, seed: seed)
        #expect(first.snapshot == second.snapshot)
        #expect(first.outputs == second.outputs)
        let expectedOrder = ["regressors.missing"] + FeatureKey.allCases.map { "\($0.rawValue).missing" }
        #expect(degradationKeys(first.outputs[40]) == expectedOrder)
        #expect(degradationKeys(first.outputs[61]) == expectedOrder)

        let partial = EngineRunner.replay(rows: Array(rows[0..<50]), profile: profile, seed: seed)
        var snapshot = partial.snapshot
        var outputs = partial.outputs
        for t in 50..<70 {
            outputs.append(EngineRunner.advance(&snapshot, rows: rows, at: t, profile: profile))
        }
        #expect(snapshot == first.snapshot)
        #expect(outputs == first.outputs)
    }

    @Test("EngineSnapshot 与 [DailyEngineOutput] JSON 编解码往返后 ==，且往返后的快照继续推进结果不变")
    func snapshotCodableRoundTrip() throws {
        let rows = makeSyntheticRows(days: 121, seed: 11)
        let result = EngineRunner.replay(rows: Array(rows[0..<120]), profile: profile, seed: seed)
        // 120 天已经过了第 56 个打分夜：校准结果与 lastCalibrationDay 非 nil，往返要覆盖到它们
        #expect(result.snapshot.calibration != nil)
        #expect(result.snapshot.lastCalibrationDay != nil)

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        let decodedSnapshot = try decoder.decode(EngineSnapshot.self, from: encoder.encode(result.snapshot))
        #expect(decodedSnapshot == result.snapshot)
        let decodedOutputs = try decoder.decode([DailyEngineOutput].self, from: encoder.encode(result.outputs))
        #expect(decodedOutputs == result.outputs)

        // 编解码没有丢掉任何影响计算的状态：往返后的快照与原快照各推进一天，输出与快照都相同
        var continued = decodedSnapshot
        var original = result.snapshot
        let fromDecoded = EngineRunner.advance(&continued, rows: rows, at: 120, profile: profile)
        let fromOriginal = EngineRunner.advance(&original, rows: rows, at: 120, profile: profile)
        #expect(fromDecoded == fromOriginal)
        #expect(continued == original)

        // `_snapshot` 的 JSON 形状（Task 17 落盘）：filters / features 按 FeatureKey.rawValue 编成对象，不是交替键值数组
        let json = try #require(JSONSerialization.jsonObject(with: encoder.encode(result.snapshot)) as? [String: Any])
        let filters = try #require(json["filters"] as? [String: Any])
        #expect(Set(filters.keys) == Set(FeatureKey.allCases.map(\.rawValue)))
        let relabels = try #require(json["relabels"] as? [String: Any])
        #expect(relabels.isEmpty)   // 平静序列没有改标；Int 键同样编成对象
    }

    // MARK: - 急性层标签与事后改标

    @Test("第 30 天饮酒夜：当夜 acute = exogenousSingleNight、有效标签含 EXOGENOUS、HRV/RHR 滤波器不计该夜；第 31 天确认后 relabels[30] = EXOGENOUS 并在此后的基线窗里生效")
    func exogenousNightIsHiddenAndRelabeled() throws {
        let rows = SyntheticRows.injectingDrinkingNight(makeSyntheticRows(days: 45, seed: 3), at: 30)
        var snapshot = EngineRunner.replay(rows: Array(rows[0..<30]), profile: profile, seed: seed).snapshot
        let snapshotAt29 = snapshot
        let hrvBefore = try scoredNights(snapshot, .lnRMSSD)
        let rhrBefore = try scoredNights(snapshot, .sleepRHR)
        #expect(hrvBefore == 30)
        #expect(rhrBefore == 30)

        let day30 = EngineRunner.advance(&snapshot, rows: rows, at: 30, profile: profile)
        #expect(day30.acute == .exogenousSingleNight)
        #expect(day30.acuteIsYellow == false)
        #expect(day30.labels.contains(.exogenous))                // R-8-4：判定当夜按临时 EXOGENOUS 处理
        // 第 7 步：临时 EXOGENOUS 也要进 SWC 的 labelOverrides[t]（7 日均值含当夜；ln 3.3 入窗会把均值拉到带下方）
        var swcMasked = snapshotAt29.swc
        let maskedBand = SWCBand.step(&swcMasked, rows: rows, at: 30, labelOverrides: [30: .exogenous]).position
        var swcUnmasked = snapshotAt29.swc
        let unmaskedBand = SWCBand.step(&swcUnmasked, rows: rows, at: 30, labelOverrides: [:]).position
        #expect(day30.band == maskedBand)
        #expect(day30.band == .within)
        #expect(unmaskedBand == .below)
        // 规格 5.2：EXOGENOUS 让 HRV/RHR 观测视为缺失，睡眠字段照常记录
        #expect(day30.features[.lnRMSSD]?.deviationFromLevel == nil)
        #expect(day30.features[.sleepRHR]?.deviationFromLevel == nil)
        #expect(day30.features[.respiratoryRate]?.deviationFromLevel != nil)
        #expect(degradationKeys(day30).contains("lnRMSSD.missing"))
        #expect(degradationKeys(day30).contains("sleepRHR.missing"))
        #expect(try scoredNights(snapshot, .lnRMSSD) == hrvBefore)
        #expect(try scoredNights(snapshot, .sleepRHR) == rhrBefore)
        #expect(snapshot.acute.pendingExogenous == 30)
        // 未经次夜确认，不写入永久改标
        #expect(snapshot.relabels[30] == nil)

        let day31 = EngineRunner.advance(&snapshot, rows: rows, at: 31, profile: profile)
        #expect(day31.acute == .none)
        #expect(!day31.labels.contains(.exogenous))
        #expect(snapshot.relabels[30] == .exogenous)
        #expect(snapshot.acute.pendingExogenous == nil)
        #expect(try scoredNights(snapshot, .lnRMSSD) == hrvBefore + 1)

        // 第 40 天的基线窗（19…33）含第 30 夜：runner 必须把 relabels 作为 labelOverrides 传给 RobustBaseline
        var day40: DailyEngineOutput?
        for t in 32...40 {
            day40 = EngineRunner.advance(&snapshot, rows: rows, at: t, profile: profile)
        }
        let output40 = try #require(day40)
        let withOverrides = try #require(RobustBaseline.assess(rows: rows, at: 40, labelOverrides: snapshot.relabels))
        let withoutOverrides = try #require(RobustBaseline.assess(rows: rows, at: 40, labelOverrides: [:]))
        #expect(output40.baselineZ == withOverrides.z)
        #expect(output40.baselineZ != withoutOverrides.z)
    }

    @Test("第 80–81 天疫苗样簇：第 81 天 R2 候选（黄）并确认红；第 82 天（簇第 3 夜）四通道回带 → R3 把 80…81 改标 TRANSIENT_IMMUNE（半开，回带的 82 不标），改标在此后的基线窗里生效")
    func transientImmuneClusterIsRelabelledRetroactively() throws {
        var rows = makeSyntheticRows(days: 100, seed: 41)
        rows = SyntheticRows.injectingIllnessNight(rows, at: 80)
        rows = SyntheticRows.injectingIllnessNight(rows, at: 81)
        let result = EngineRunner.replay(rows: rows, profile: profile, seed: seed)
        let outputs = result.outputs

        #expect(outputs[80].acute == .none)                       // streak 1，尚不是候选
        #expect(outputs[81].acute == .illnessCandidate)
        #expect(outputs[81].acuteIsYellow == true)
        #expect(outputs[81].cusumIsRed == true)                  // CUSUM 自第 56 夜起激活，连续两夜越阈
        #expect(result.snapshot.acute.lastRedDay == 81)
        #expect(outputs[82].acute == .none)
        #expect(outputs[83].acute == .none)
        // Task 8：簇起点 80 为第 1 夜，R3 窗口是第 3–4 夜 = 第 82/83 天；第 82 天四通道已回带 → 当天撤销。
        // R-8-2：clusterStartDay..<dayIndex = 80..<82，回带的那夜不标
        #expect(result.snapshot.relabels[80] == .transientImmune)
        #expect(result.snapshot.relabels[81] == .transientImmune)
        #expect(result.snapshot.relabels[82] == nil)
        #expect(result.snapshot.relabels[83] == nil)
        #expect(result.snapshot.relabels.count == 2)
        #expect(!outputs[82].labels.contains(.transientImmune))
        #expect(!outputs[81].labels.contains(.transientImmune))   // 改标是事后的：第 81 天当天的输出不知道
        // 第 90 天的基线窗（69…83）含被改标的 80…81：与 labelOverrides 版本一致，与不传版本不同
        let withOverrides = try #require(RobustBaseline.assess(rows: rows, at: 90, labelOverrides: result.snapshot.relabels))
        let withoutOverrides = try #require(RobustBaseline.assess(rows: rows, at: 90, labelOverrides: [:]))
        #expect(outputs[90].baselineZ == withOverrides.z)
        #expect(outputs[90].baselineZ != withoutOverrides.z)
    }

    @Test("R-9-3：R3 撤销簇时确认层清零——第 80 夜 WEEKEND（R0 不置黄、不喂 CUSUM）、第 81 夜首次越阈未确认、第 82 夜回带撤销 → 统计量归零、第 82 夜不是红")
    func transientImmuneRevocationResetsCUSUM() throws {
        var rows = makeSyntheticRows(days: 90, seed: 41)
        rows = SyntheticRows.injectingIllnessNight(rows, at: 80)
        rows = SyntheticRows.injectingIllnessNight(rows, at: 81)
        rows = rows.editing(80) { $0.labels = [.weekend] }
        let result = EngineRunner.replay(rows: rows, profile: profile, seed: seed)
        let outputs = result.outputs
        let threshold = try #require(result.snapshot.calibration).threshold

        #expect(outputs[80].cusumStatistic == 0)                 // WEEKEND 夜不喂：统计量与前夜相同（0）
        #expect(outputs[80].acuteIsYellow == false)              // R0：带标签的夜不允许单独触发
        #expect(outputs[81].acute == .illnessCandidate)          // 簇仍然存在（簇起点不受 R0 压制）
        #expect(outputs[81].cusumStatistic > threshold)          // 首次越阈
        #expect(outputs[81].cusumIsRed == false)
        // 第 82 天：R3 撤销簇（80..<82）→ resetDetector() 在第 5 步之前；否则 S_82 = S_81 + z − k ≈ 10.7 仍越阈 → 红
        #expect(result.snapshot.relabels[80] == .transientImmune)
        #expect(result.snapshot.relabels[81] == .transientImmune)
        #expect(outputs[82].cusumStatistic == 0)
        #expect(outputs[82].cusumIsRed == false)
        #expect(result.snapshot.acute.lastRedDay == nil)
        #expect(outputs.allSatisfy { !$0.cusumIsRed })
    }

    // MARK: - 冷启动门控

    @Test("冷启动前 28 天：急性层与 SWC 带不激活——注入的两夜感染样簇不产生判定、状态不推进；第 28 天两层激活")
    func coldStartSilencesAcuteAndBand() {
        var rows = makeSyntheticRows(days: 40, seed: 5)
        rows = SyntheticRows.injectingIllnessNight(rows, at: 24)
        rows = SyntheticRows.injectingIllnessNight(rows, at: 25)
        let result = EngineRunner.replay(rows: rows, profile: profile, seed: seed)
        for t in 0..<28 {
            let day = result.outputs[t]
            #expect(day.acute == .none, "第 \(t) 天")
            #expect(day.acuteIsYellow == false, "第 \(t) 天")
            #expect(day.band == .unavailable, "第 \(t) 天")
            #expect(day.cusumStatistic == 0, "第 \(t) 天")
            #expect(day.cusumIsRed == false, "第 \(t) 天")
            #expect(day.activeLayers.acuteRules == false, "第 \(t) 天")
            #expect(day.activeLayers.swcBand == false, "第 \(t) 天")
            #expect(day.activeLayers.acuteCUSUM == false, "第 \(t) 天")
        }
        // 基线不是层，照常输出：第 25 夜 RHR_z ≥ 2，若急性层激活它就是 R2 候选——所以上面的 .none 是门控的功劳
        #expect(result.outputs[25].baselineZ[.sleepRHR].map { $0 >= 2 } == true)
        let snapshotAt27 = EngineRunner.replay(rows: Array(rows[0..<28]), profile: profile, seed: seed).snapshot
        #expect(snapshotAt27.acute == AcuteRuleState())
        #expect(snapshotAt27.swc == SWCState())
        #expect(snapshotAt27.cusum == CUSUMState.initial())   // R-9-5：未激活不调 step——第 24/25 夜 z ≈ 11 若入了确认层，alarmDay 与统计量都不会是初值

        // 第 28 天（第 5 周第一天，规格 7.5 / 14）：急性规则与 SWC 带激活，带用 rows[0..<28] 建立
        let day28 = result.outputs[28]
        #expect(day28.activeLayers.acuteRules == true)
        #expect(day28.activeLayers.swcBand == true)
        #expect(day28.band != .unavailable)
        #expect(result.snapshot.swc.lastRecomputeDay == 28)
    }

    @Test("门控按打分夜数与首个打分日：前 5 行缺失时 SWC 带与急性规则到第 33 天才激活，firstScoredDay = 5")
    func gatesCountScoredNights() {
        let rows = SyntheticRows.replacingWithMissing(makeSyntheticRows(days: 40, seed: 5), at: 0..<5)
        let result = EngineRunner.replay(rows: rows, profile: profile, seed: seed)
        #expect(result.snapshot.firstScoredDay == 5)
        for t in 28...32 {
            #expect(result.outputs[t].activeLayers.swcBand == false, "第 \(t) 天")
            #expect(result.outputs[t].activeLayers.acuteRules == false, "第 \(t) 天")
            #expect(result.outputs[t].band == .unavailable, "第 \(t) 天")
        }
        let snapshotAt32 = EngineRunner.replay(rows: Array(rows[0..<33]), profile: profile, seed: seed).snapshot
        #expect(snapshotAt32.swc == SWCState())
        #expect(result.outputs[33].activeLayers.swcBand == true)
        #expect(result.outputs[33].activeLayers.acuteRules == true)
        #expect(result.outputs[33].band != .unavailable)
        #expect(degradationKeys(result.outputs[4]).contains("sleepRHR.missing"))
    }

    // MARK: - 校准与确认层

    @Test("第 56 个打分夜当天校准：此前 calibration 为 nil、阈值为 iid 起点 3.0（R-9-2）；之后阈值取校准值，CUSUM 从次日起激活")
    func calibratesAtFiftySixthScoredNight() throws {
        let rows = makeSyntheticRows(days: 60, seed: 13)
        var snapshot = EngineRunner.replay(rows: Array(rows[0..<55]), profile: profile, seed: seed).snapshot
        #expect(snapshot.calibration == nil)
        #expect(snapshot.lastCalibrationDay == nil)
        #expect(snapshot.cusum.threshold == 3.0)   // R-9-2：Siegmund 近似下 k = 0.5、ARL0 = 120 对应 h ≈ 3.0
        #expect(snapshot.cusum.threshold == EngineParameters.CUSUM.iidInitialThreshold)

        let day55 = EngineRunner.advance(&snapshot, rows: rows, at: 55, profile: profile)
        #expect(day55.activeLayers.acuteCUSUM == false)   // 门控看到 t−1 为止的 55 夜
        #expect(day55.cusumStatistic == 0)
        let calibration = try #require(snapshot.calibration)
        #expect(snapshot.lastCalibrationDay == 55)
        #expect(calibration.simulations == EngineParameters.CUSUM.calibrationSimulations)
        #expect(calibration.phi.isFinite)
        // 合成序列的 15 日模式带强负自相关（残基序列的一阶自相关 −94/118 ≈ −0.80）：φ 必须是从真实残差序列估出来的
        //（空序列或全 nil → φ = 0）；负 φ 让统计量难以累积，校准出的 h 必然低于 iid 起点 3.0；二分下限 1.0 处
        // 单步越阈概率 P(z > 1.5) ≈ 6.7% → ARL0 ≈ 15 ≪ 120，h 必然高于下限。
        #expect(calibration.phi < -0.5)
        #expect(calibration.threshold > EngineParameters.Calibration.thresholdLowerBound)
        #expect(calibration.threshold < EngineParameters.CUSUM.iidInitialThreshold)
        #expect(abs(calibration.achievedARL0 - EngineParameters.CUSUM.targetARL0Days) <= 5)   // 10⁴ 条的抽样误差 ≈ 1.2 天
        #expect(snapshot.cusum.threshold == calibration.threshold)

        let day56 = EngineRunner.advance(&snapshot, rows: rows, at: 56, profile: profile)
        #expect(day56.activeLayers.acuteCUSUM == true)
        #expect(snapshot.calibration == calibration)
        #expect(snapshot.lastCalibrationDay == 55)
    }

    @Test("R-10-3：RHR 常数序列 → 基线 MAD = 0、RHR 通道缺席、残差序列为空 → φ 估不出用 0 照常校准，阈值落在 iid 区间")
    func calibratesWithPhiZeroWhenResidualsUnavailable() throws {
        let rows = SyntheticRows.constantRHR(makeSyntheticRows(days: 57, seed: 53), value: 52)
        let result = EngineRunner.replay(rows: rows, profile: profile, seed: seed)
        #expect(result.outputs.allSatisfy { $0.baselineZ[.sleepRHR] == nil })   // MAD = 0：通道不入字典
        #expect(result.outputs[56].cusumStatistic == 0)                          // 激活后残差恒为 nil，统计量不动
        let calibration = try #require(result.snapshot.calibration)
        #expect(result.snapshot.lastCalibrationDay == 55)
        #expect(calibration.phi == 0)
        // R-10-1：iid（φ = 0）、k = 0.5、ARL0 = 120 的校准阈值落在 [2.7, 3.5]
        #expect(calibration.threshold >= 2.7 && calibration.threshold <= 3.5)
        #expect(result.snapshot.cusum.threshold == calibration.threshold)
    }

    @Test("R-10-2 重校准：每 28 天且新增 ≥30 个有效残差——第 55 天首次，第 83/84 天不重做（新增 28/29），第 85 天重做，第 115 天再重做")
    func recalibratesEveryTwentyEightDaysWithThirtyNewResiduals() throws {
        let rows = makeSyntheticRows(days: 120, seed: 13)
        var snapshot = EngineRunner.replay(rows: Array(rows[0..<83]), profile: profile, seed: seed).snapshot
        let first = try #require(snapshot.calibration)
        #expect(snapshot.lastCalibrationDay == 55)

        _ = EngineRunner.advance(&snapshot, rows: rows, at: 83, profile: profile)   // t − 55 = 28，但新增残差 56…83 = 28
        #expect(snapshot.lastCalibrationDay == 55)
        #expect(snapshot.calibration == first)
        _ = EngineRunner.advance(&snapshot, rows: rows, at: 84, profile: profile)   // 新增 29
        #expect(snapshot.lastCalibrationDay == 55)
        _ = EngineRunner.advance(&snapshot, rows: rows, at: 85, profile: profile)   // 新增 30 → 重做
        #expect(snapshot.lastCalibrationDay == 85)
        let second = try #require(snapshot.calibration)
        #expect(snapshot.cusum.threshold == second.threshold)

        let full = EngineRunner.replay(rows: rows, profile: profile, seed: seed)
        #expect(full.snapshot.lastCalibrationDay == 115)
    }

    @Test("确认层连续两夜越阈为红：写 lastRedDay、统计量归零、次夜重新首次越阈；冻结期间生理特征水平不动；红色后 14 天内行为层屏蔽，之后恢复")
    func confirmedRedResetsCUSUMFreezesLevelsAndSuppressesBehavior() throws {
        var rows = SyntheticRows.decliningSteps(makeSyntheticRows(days: 100, seed: 17), perDay: 50)
        for day in 70...75 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        let result = EngineRunner.replay(rows: rows, profile: profile, seed: seed)
        let outputs = result.outputs
        let threshold = try #require(result.snapshot.calibration).threshold

        // 第 70 夜首次越阈（未确认）；第 71 夜仍越阈 → 红，同时 R2 候选（连续 2 夜 RHR 升高 + 呼吸率同向）
        #expect(outputs[70].cusumStatistic > threshold)
        #expect(outputs[70].cusumIsRed == false)
        #expect(outputs[71].cusumIsRed == true)
        #expect(outputs[71].acute == .illnessCandidate)
        #expect(outputs[71].acuteIsYellow == true)
        // 红色后统计量归零：第 72 夜只是重新首次越阈，第 73、75 夜再次确认
        #expect(outputs[72].cusumStatistic > threshold)
        #expect(outputs[72].cusumIsRed == false)
        #expect(outputs[73].cusumIsRed == true)
        #expect(outputs[74].cusumIsRed == false)
        #expect(outputs[75].cusumIsRed == true)
        #expect(result.snapshot.acute.lastRedDay == 75)
        // 恢复后统计量从零起步，不再越阈
        #expect(outputs[76].cusumStatistic < threshold)
        #expect(outputs[76].cusumIsRed == false)

        // 规格 7.1「统计量 > 0 期间冻结第 5 节 DLM 的水平更新」，且冻结信号先于 DLM 生效（第 5 步在第 6 步之前）：
        // spo2 只有水平块，冻结 = 水平取折扣先验 a[0] = m[0]（G = I），第 70…75 天的水平与第 69 天逐位相同。
        let frozenLevel = try #require(outputs[69].features[.spo2]).level
        for t in 70...75 {
            let level = try #require(outputs[t].features[.spo2]).level
            #expect(level == frozenLevel, "第 \(t) 天")
        }
        // 解冻严格跟随「统计量 > 0」：第 76 夜残差回落但仍为正（RHR 残基 +4 → z ≈ +0.9 > k），归零后的统计量 ≈ 0.4 > 0，
        // 仍冻结；第 77 夜残基 −3 → z ≈ −0.9，S = max(0, 0.4 − 0.9 − 0.5) = 0 → 解冻，水平重新更新。
        // 逐日核对 76…80：水平不变 ⟺ 当日 cusumStatistic > 0（有观测且不冻结时水平必然变动）。
        for t in 76...80 {
            let previous = try #require(outputs[t - 1].features[.spo2]).level
            let current = try #require(outputs[t].features[.spo2]).level
            #expect((current == previous) == (outputs[t].cusumStatistic > 0), "第 \(t) 天")
        }
        #expect(outputs[76].cusumStatistic > 0)
        #expect(outputs[77].cusumStatistic == 0)
        let thawedLevel = try #require(outputs[77].features[.spo2]).level
        #expect(thawedLevel != frozenLevel)
        // 行为特征不受冻结影响（R-6-1）：步数水平在第 70 天照常更新
        let steps69 = try #require(outputs[69].features[.steps]).level
        let steps70 = try #require(outputs[70].features[.steps]).level
        #expect(steps70 != steps69)

        // 行为层：第 56 天起在起床日为周一的行（第 7k 天）评估；步数每日 −50 → 累计 ≈ −2,450 步/8 周 > 1,000 且 P(slope<0) > 0.95
        #expect(outputs[56].behaviorFindings.contains { $0.key == .steps })
        #expect(outputs[63].behaviorFindings.contains { $0.key == .steps })
        #expect(outputs[70].behaviorFindings.contains { $0.key == .steps })
        #expect(outputs[57].behaviorFindings.isEmpty)   // 非周界日不评估
        #expect(outputs[77].behaviorFindings.isEmpty)   // 77 − 75 = 2 ≤ 14：屏蔽
        #expect(outputs[84].behaviorFindings.isEmpty)   // 84 − 75 = 9 ≤ 14：屏蔽
        #expect(outputs[91].behaviorFindings.contains { $0.key == .steps })   // 91 − 75 = 16 > 14：恢复
        #expect(result.snapshot.lastBehaviorEvalWeek == 202_616)   // 第 98 行起床于 2026-04-13 周一，ISO 2026 年第 16 周（屏蔽周也推进）
        // 激活前不评估：第 49 天也是周一，但 daysSinceFirstScored = 49 < 56
        #expect(outputs[49].behaviorFindings.isEmpty)
    }

    // MARK: - 长期层节奏、降级、重置

    @Test("长期层第 182 天首次评估、此后每 28 天一次：lastLongTermEvalDay 182 → 210；非评估日 longTermFindings 为空")
    func longTermEvaluatesEveryTwentyEightDays() {
        let rows = makeSyntheticRows(days: 211, seed: 23)
        var snapshot = EngineRunner.replay(rows: Array(rows[0..<181]), profile: profile, seed: seed).snapshot
        #expect(snapshot.lastLongTermEvalDay == nil)
        let day181 = EngineRunner.advance(&snapshot, rows: rows, at: 181, profile: profile)
        #expect(day181.activeLayers.longTerm == false)
        #expect(snapshot.lastLongTermEvalDay == nil)
        let day182 = EngineRunner.advance(&snapshot, rows: rows, at: 182, profile: profile)
        #expect(day182.activeLayers.longTerm == true)
        #expect(snapshot.lastLongTermEvalDay == 182)
        for t in 183...209 {
            let output = EngineRunner.advance(&snapshot, rows: rows, at: t, profile: profile)
            #expect(snapshot.lastLongTermEvalDay == 182, "第 \(t) 天")
            #expect(output.longTermFindings.isEmpty, "第 \(t) 天")
        }
        _ = EngineRunner.advance(&snapshot, rows: rows, at: 210, profile: profile)
        #expect(snapshot.lastLongTermEvalDay == 210)
    }

    @Test("缺失行：每个特征记 <key>.missing、回归项记 regressors.missing；基线不足记 baseline.insufficient；次日只剩回归项缺失")
    func degradationsAreRecorded() {
        let rows = SyntheticRows.replacingWithMissing(makeSyntheticRows(days: 50, seed: 19), at: 40..<41)
        let result = EngineRunner.replay(rows: rows, profile: profile, seed: seed)

        let keys40 = degradationKeys(result.outputs[40])
        for key in FeatureKey.allCases {
            #expect(keys40.contains("\(key.rawValue).missing"), Comment(rawValue: key.rawValue))
        }
        #expect(keys40.contains("regressors.missing"))
        #expect(!keys40.contains("baseline.insufficient"))   // t = 40 ≥ 21，窗内 15 夜齐全
        #expect(result.outputs[40].features[.sleepRHR]?.deviationFromLevel == nil)
        #expect(result.outputs[40].features[.sleepRHR]?.level != nil)   // 规格 5.1：缺失日 DLM 仍按日历推进

        let keys41 = degradationKeys(result.outputs[41])
        #expect(keys41.contains("regressors.missing"))   // z(strain_{t−1})：第 40 天的 strain 缺失
        #expect(!keys41.contains("sleepRHR.missing"))

        #expect(degradationKeys(result.outputs[10]).contains("baseline.insufficient"))   // t < 21
        #expect(degradationKeys(result.outputs[5]).contains("regressors.missing"))        // 60 日 z 化历史 < 14
        let keys30 = degradationKeys(result.outputs[30])
        #expect(!keys30.contains("baseline.insufficient"))
        #expect(!keys30.contains("regressors.missing"))
        #expect(keys30.contains("vo2Max.missing"))                                          // 30 % 7 ≠ 0：当日无估计
        #expect(!degradationKeys(result.outputs[28]).contains("vo2Max.missing"))            // 28 % 7 == 0
        #expect(!keys30.contains("sleepRHR.missing"))
    }

    @Test("连续缺失 >14 天重置检测器（保留校准）、>60 天重新冷启动（丢弃校准、firstScoredDay 重设、打分夜计数与 SWC 带回到初值）")
    func longGapResetsDetectorsThenColdStart() throws {
        let rows = SyntheticRows.replacingWithMissing(makeSyntheticRows(days: 180, seed: 31), at: 70..<131)
        let result = EngineRunner.replay(rows: rows, profile: profile, seed: seed)
        // 第 70…84 天缺失 15 天：第 85 天看到的连续缺失 = 15 > 14 → 重置检测器；第 84 天看到 14 → 不重置
        #expect(!degradationKeys(result.outputs[84]).contains("engine.reset.detectors"))
        #expect(degradationKeys(result.outputs[85]).contains("engine.reset.detectors"))
        // .detectors 保留校准与阈值（R-10-2 第 5 条）：第 100 天（缺失期内）快照仍带第 55 天的校准
        let inGap = EngineRunner.replay(rows: Array(rows[0..<101]), profile: profile, seed: seed).snapshot
        let calibration = try #require(inGap.calibration)
        #expect(inGap.lastCalibrationDay == 55)
        #expect(inGap.cusum.threshold == calibration.threshold)
        #expect(inGap.cusum.statistic == 0)
        // 第 131 天看到的连续缺失 = 61 > 60 → 重新冷启动；第 130 天看到 60 → 仍只是重置检测器
        #expect(degradationKeys(result.outputs[130]).contains("engine.reset.detectors"))
        #expect(!degradationKeys(result.outputs[130]).contains("engine.reset.coldStart"))
        #expect(degradationKeys(result.outputs[131]).contains("engine.reset.coldStart"))
        #expect(result.snapshot.firstScoredDay == 131)
        #expect(result.outputs[131].activeLayers.acuteRules == false)
        #expect(result.outputs[131].activeLayers.swcBand == false)
        #expect(result.outputs[131].activeLayers.acuteCUSUM == false)
        #expect(result.outputs[131].activeLayers.behavior == false)
        #expect(result.outputs[131].band == .unavailable)
        #expect(result.snapshot.calibration == nil)
        #expect(result.snapshot.lastCalibrationDay == nil)
        #expect(result.snapshot.cusum.threshold == EngineParameters.CUSUM.iidInitialThreshold)
        let afterReset = EngineRunner.replay(rows: Array(rows[0..<132]), profile: profile, seed: seed).snapshot
        #expect(afterReset.swc == SWCState())
        #expect(try scoredNights(afterReset, .sleepRHR) == 1)   // 计数从 0 重数，第 131 天是第 1 个
        #expect(afterReset.lastBehaviorEvalWeek == nil)
        // 冷启动后 28 天（第 131…158 天）才重新激活急性规则：第 159 天
        #expect(result.outputs[158].activeLayers.acuteRules == false)
        #expect(result.outputs[159].activeLayers.acuteRules == true)
    }

    @Test("advance 的 t 不是 lastDayIndex + 1：照常处理并记 engine.dayIndexGap")
    func nonContiguousAdvanceIsFlagged() {
        let rows = makeSyntheticRows(days: 10, seed: 29)
        var skipped = EngineRunner.replay(rows: Array(rows[0..<4]), profile: profile, seed: seed).snapshot
        let output = EngineRunner.advance(&skipped, rows: rows, at: 5, profile: profile)
        #expect(degradationKeys(output).contains("engine.dayIndexGap"))
        #expect(skipped.lastDayIndex == 5)

        var contiguous = EngineRunner.replay(rows: Array(rows[0..<5]), profile: profile, seed: seed).snapshot
        let next = EngineRunner.advance(&contiguous, rows: rows, at: 5, profile: profile)
        #expect(!degradationKeys(next).contains("engine.dayIndexGap"))
    }

    // MARK: - R-4-6 与 R-2-2

    @Test("规格 5.6 / R-4-6：第 15 个 SCORED 夜用前 14 夜均值替换 lnRMSSD 先验均值，只换 mean[0]；第 14 夜不换")
    func lnRMSSDPriorMeanReplacedOnFifteenthScoredNight() throws {
        let rows = makeSyntheticRows(days: 16, seed: 37)
        let spec = FeatureModelSpecs.spec(for: .lnRMSSD, profile: profile)

        // 第 14 夜（下标 13）：计数 13 → 14，不替换——runner 与直接调 FeatureFilter.step 结果逐位相同
        var before14 = EngineRunner.replay(rows: Array(rows[0..<13]), profile: profile, seed: seed).snapshot
        var plain13 = try #require(before14.filters[.lnRMSSD])
        #expect(plain13.scoredNightCount == 13)
        _ = FeatureFilter.step(
            &plain13, key: .lnRMSSD, spec: spec, row: rows[13],
            regressors: CovariateBuilder.regressors(rows: rows, at: 13, profile: profile), cusumFrozen: false
        )
        _ = EngineRunner.advance(&before14, rows: rows, at: 13, profile: profile)
        #expect(before14.filters[.lnRMSSD] == plain13)

        // 第 15 夜（下标 14）：计数已是 14 → 先把 mean[0] 换成前 14 夜均值，再 step
        var snapshot = EngineRunner.replay(rows: Array(rows[0..<14]), profile: profile, seed: seed).snapshot
        let counted = try #require(snapshot.filters[.lnRMSSD])
        #expect(counted.scoredNightCount == 14)
        let warmup = rows[0..<14].compactMap { FeatureFilter.observationValue(key: .lnRMSSD, row: $0) }
        #expect(warmup.count == 14)
        let empiricalMean = FeatureModelSpecs.prior(for: .lnRMSSD, profile: profile, warmup: warmup).mean[0]
        let tableMean = FeatureModelSpecs.lnRMSSDPriorMean(sex: .male, age: 35)
        // 合成序列均值 4.0 vs Natarajan 表值 3.76：替换必须可见（tolerance 0.05 远小于 0.24 的差）
        #expect(!isApproximatelyEqual(empiricalMean, tableMean, tolerance: 0.05))

        let regressors = CovariateBuilder.regressors(rows: rows, at: 14, profile: profile)
        var expected = counted
        expected.dlm.mean[0] = empiricalMean                     // 协方差、n、S 保留
        _ = FeatureFilter.step(&expected, key: .lnRMSSD, spec: spec, row: rows[14], regressors: regressors, cusumFrozen: false)
        var unreplaced = counted
        _ = FeatureFilter.step(&unreplaced, key: .lnRMSSD, spec: spec, row: rows[14], regressors: regressors, cusumFrozen: false)

        _ = EngineRunner.advance(&snapshot, rows: rows, at: 14, profile: profile)
        let actual = try #require(snapshot.filters[.lnRMSSD])
        #expect(actual == expected)
        #expect(actual != unreplaced)
        // 只发生一次：第 16 夜（下标 15）计数 15，不再替换
        var plain15 = actual
        _ = FeatureFilter.step(
            &plain15, key: .lnRMSSD, spec: spec, row: rows[15],
            regressors: CovariateBuilder.regressors(rows: rows, at: 15, profile: profile), cusumFrozen: false
        )
        _ = EngineRunner.advance(&snapshot, rows: rows, at: 15, profile: profile)
        #expect(snapshot.filters[.lnRMSSD] == plain15)
    }

    @Test("R-2-2：滤波器状态含非有限值时，该特征当日无输出、状态不推进、记 <key>.nonFinite；其它特征照常")
    func nonFiniteStateIsQuarantined() throws {
        let rows = makeSyntheticRows(days: 12, seed: 43)
        var snapshot = EngineRunner.replay(rows: Array(rows[0..<10]), profile: profile, seed: seed).snapshot
        var corrupted = try #require(snapshot.filters[.spo2])
        corrupted.dlm.mean[0] = .nan
        snapshot.filters[.spo2] = corrupted

        let output = EngineRunner.advance(&snapshot, rows: rows, at: 10, profile: profile)
        #expect(degradationKeys(output).contains("spo2.nonFinite"))
        #expect(!degradationKeys(output).contains("spo2.missing"))   // 观测在，是状态坏了
        #expect(output.features[.spo2] == nil)
        #expect(output.features[.sleepRHR] != nil)
        #expect(output.features[.lnRMSSD] != nil)
        #expect(output.features.count == FeatureKey.allCases.count - 1)
        // 状态回退到步前：连 scoredNightCount / consecutiveMissing 都不动
        let after = try #require(snapshot.filters[.spo2])
        #expect(after.scoredNightCount == corrupted.scoredNightCount)
        #expect(after.consecutiveMissing == corrupted.consecutiveMissing)
        #expect(after.dlm.mean[0].isNaN)
        #expect(after.dlm.covariance == corrupted.dlm.covariance)
        #expect(after.dlm.degreesOfFreedom == corrupted.dlm.degreesOfFreedom)
        // 没有传播：其它特征与快照的其余部分和一条干净的推进逐位相同
        var clean = EngineRunner.replay(rows: Array(rows[0..<10]), profile: profile, seed: seed).snapshot
        let cleanOutput = EngineRunner.advance(&clean, rows: rows, at: 10, profile: profile)
        #expect(output.features[.sleepRHR] == cleanOutput.features[.sleepRHR])
        #expect(snapshot.filters[.sleepRHR] == clean.filters[.sleepRHR])
        #expect(snapshot.acute == clean.acute)
        #expect(snapshot.cusum == clean.cusum)
    }

    // MARK: - 确认层的喂入规则与常量

    @Test("R0 标记夜不喂确认层：第 70 夜 WEEKEND + 感染样偏离时统计量原样、不越阈；第 71 夜无标签才首次越阈，第 72 夜确认红")
    func contextLabelledNightIsNotFedToCUSUM() throws {
        var rows = makeSyntheticRows(days: 80, seed: 47)
        for day in 70...72 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        rows = rows.editing(70) { $0.labels = [.weekend] }
        let result = EngineRunner.replay(rows: rows, profile: profile, seed: seed)
        let outputs = result.outputs
        let threshold = try #require(result.snapshot.calibration).threshold

        // 偏离在、基线照常算——不喂是 runner 的裁定，不是基线缺席
        #expect(outputs[70].baselineZ[.sleepRHR].map { $0 >= 2 } == true)
        #expect(outputs[70].labels.contains(.weekend))
        #expect(outputs[70].cusumStatistic == outputs[69].cusumStatistic)   // residual nil：统计量与前一夜逐位相同
        #expect(outputs[70].cusumStatistic < threshold)
        #expect(outputs[70].cusumIsRed == false)
        // 第 71 夜无标签：z ≈ +11 → 首次越阈但未确认（第 70 夜没有进入确认层）；第 72 夜仍越阈 → 红
        #expect(outputs[71].cusumStatistic > threshold)
        #expect(outputs[71].cusumIsRed == false)
        #expect(outputs[72].cusumIsRed == true)
        #expect(result.snapshot.acute.lastRedDay == 72)
    }

    @Test("Runner 常量：剔除集合 = R0 四标签 ∪ {EXOGENOUS, TRANSIENT_IMMUNE}，门控主通道 sleepRHR，长期层三特征固定顺序，区间 90%")
    func runnerConstants() {
        #expect(EngineParameters.Runner.calibrationExcludedLabels
                == [.travel, .training, .late, .weekend, .exogenous, .transientImmune])
        #expect(EngineParameters.Runner.calibrationExcludedLabels.isSuperset(of: EngineParameters.AcuteRules.contextLabels))
        #expect(EngineParameters.Runner.gateFeatureKey == .sleepRHR)
        #expect(EngineParameters.Runner.longTermKeys == [.vo2Max, .walkingSpeed, .sleepRHR])
        #expect(EngineParameters.Runner.levelIntervalCredibleLevel == 0.90)
    }
}
