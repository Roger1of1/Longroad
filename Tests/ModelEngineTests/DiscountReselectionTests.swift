import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 阶段 4 Task 5（ModelEngine 2.6.0）：δ_level 第 12 周重选（规格 5.1 / 14）。
/// 影子滤波器从第 0 天起与主滤波器同输入步进，累计燃烧期后的一步预测对数似然；首个打分日 + 84 天那天判定，
/// 对数贝叶斯因子 ≥ 1 nat 才换、换即把选中的影子状态整体换入。
@Suite("δ_level 第 12 周重选")
struct DiscountReselectionTests {

    private typealias P = EngineParameters.FeatureModel

    /// 35 岁男性、非训练者、无月经记录（与 `EngineRunnerTests` 同一档案）。
    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_925
    private let simulations = 500
    private let grid = [0.95, 0.96, 0.97, 0.98]
    /// 夹具第 0 行就打分，选定日 = 0 + 12 × 7。
    private let selectionDay = 84

    private func replay(_ rows: [FeatureRow]) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations)
    }

    /// 从 `snapshot` 起逐日 `advance` 过 `range`。
    private func advancing(
        _ snapshot: EngineSnapshot, rows: [FeatureRow], over range: ClosedRange<Int>
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        var state = snapshot
        var outputs: [DailyEngineOutput] = []
        for t in range {
            outputs.append(EngineRunner.advance(&state, rows: rows, at: t))
        }
        return (state, outputs)
    }

    /// 呼吸率与步数的真实水平各走一条随机游走（呼吸率每天 SD 0.3 rpm、步数每天 SD 900 步），其余通道是平静夹具。
    /// 水平的日间变异远大于夹具的观测噪声（呼吸率 SD ≈ 0.17 rpm、步数 ≈ 420 步），折扣越小越跟得上。
    /// 呼吸率从第 30 天起才游走：前 30 天攒出滞后基线的常态，急性层不会被一开始的漂移惊动；基线 z 大时顶多记 R4 之外的
    /// 次要通道证据，不改呼吸率的观测、也不冻结它（CUSUM 只喂 RHR）。
    private func randomWalkRows(days: Int, seed: UInt64) -> [FeatureRow] {
        var generator = SeededGenerator(seed: seed)
        var respiratory = 0.0
        var steps = 0.0
        var rows = makeSyntheticRows(days: days, seed: 7)
        for index in rows.indices {
            let respiratoryStep = generator.nextGaussian()
            let stepsStep = generator.nextGaussian()
            if index >= 30 { respiratory += 0.3 * respiratoryStep }
            steps += 900 * stepsStep
            let respiratoryOffset = respiratory
            let stepsOffset = steps
            rows = rows.editing(index) { row in
                row.respiratoryRate = row.respiratoryRate.map { $0 + respiratoryOffset }
                row.steps = row.steps.map { max(0, $0 + stepsOffset) }
            }
        }
        return rows
    }

    // MARK: - 常量与选择判据

    @Test("常量：网格 {0.95, 0.96, 0.97, 0.98}（规格 5.1 区间、步长 0.01）；只重选八个 .level 键；燃烧期 14、最少 42 步、门槛 1 nat；第 12 周 = 首个打分日 + 84 天")
    func constants() {
        #expect(P.levelDiscountGridValues == grid)
        #expect(P.levelDiscountGridValues.allSatisfy { P.levelDiscountGrid.contains($0) })
        #expect(P.levelDiscountGridValues.contains(P.levelDiscount))
        #expect(P.reselectedFeatureKeys == [.lnRMSSD, .respiratoryRate, .skinTemp, .spo2, .steps, .standHours, .sleepOnsetShift, .totalSleepTime])
        #expect(P.reselectionBurnInSteps == 14)
        #expect(P.reselectionMinimumSteps == 42)
        #expect(P.reselectionLogBayesFactorThreshold == 1.0)
        #expect(P.reselectionDaysAfterFirstScored == 84)
        // 重选键恰好是首块为 .level 的键
        for key in FeatureKey.allCases {
            let first = FeatureModelSpecs.spec(for: key, profile: profile).blocks.first
            let isLevel: Bool
            if case .level? = first { isLevel = true } else { isLevel = false }
            #expect(P.reselectedFeatureKeys.contains(key) == isLevel, "\(key.rawValue)")
        }
    }

    @Test("choose：领先 0.97 不足 1.0 nat 保持 0.97（notDecisive）；恰好 1.0 nat 即换（selected）")
    func chooseRequiresOneNat() {
        let short = DiscountReselector.choose(grid: grid, logLikelihoods: [-100, -100, -100, -99.5], observations: 60)
        #expect(short.chosen == 0.97)
        #expect(short.reason == .notDecisive)
        #expect(short.grid == grid)
        #expect(short.logLikelihoods == [-100, -100, -100, -99.5])
        #expect(short.observations == 60)
        let exact = DiscountReselector.choose(grid: grid, logLikelihoods: [-100, -100, -100, -99], observations: 60)
        #expect(exact.chosen == 0.98)
        #expect(exact.reason == .selected)
        // 0.97 自己最大：不换
        let best = DiscountReselector.choose(grid: grid, logLikelihoods: [-110, -105, -100, -103], observations: 60)
        #expect(best.chosen == 0.97)
        #expect(best.reason == .notDecisive)
    }

    @Test("choose：燃烧期后不足 42 步保持 0.97（insufficient），42 步起按对数似然选")
    func chooseRequiresFortyTwoSteps() {
        let lls: [Double] = [-50, -60, -80, -90]
        let insufficient = DiscountReselector.choose(grid: grid, logLikelihoods: lls, observations: 41)
        #expect(insufficient.chosen == 0.97)
        #expect(insufficient.reason == .insufficient)
        let enough = DiscountReselector.choose(grid: grid, logLikelihoods: lls, observations: 42)
        #expect(enough.chosen == 0.95)
        #expect(enough.reason == .selected)
    }

    @Test("choose：argmax 并列取最接近 0.97、再取较大者")
    func chooseBreaksTiesTowardReferenceThenLarger() {
        // 0.95 与 0.98 并列最大：0.98 离 0.97 近一格
        #expect(DiscountReselector.choose(grid: grid, logLikelihoods: [-90, -95, -100, -90], observations: 60).chosen == 0.98)
        // 0.96 与 0.98 并列、离 0.97 一样近：取较大的 0.98
        #expect(DiscountReselector.choose(grid: grid, logLikelihoods: [-100, -90, -100, -90], observations: 60).chosen == 0.98)
        // 0.95 与 0.97 并列：0.97 自己最近，不换
        let tiedWithReference = DiscountReselector.choose(grid: grid, logLikelihoods: [-90, -100, -90, -100], observations: 60)
        #expect(tiedWithReference.chosen == 0.97)
        #expect(tiedWithReference.reason == .notDecisive)
        // 输入顺序与结果无关：网格按升序给，判据是全序（ℓ 降序、离 0.97 的格数升序、δ 降序）
        #expect(DiscountReselector.choose(grid: grid, logLikelihoods: [-100, -90, -100, -90.0000001], observations: 60).chosen == 0.96)
    }

    // MARK: - 规格

    @Test("spec(levelDiscount:) 只改 level 块，trend / regression / indicator / fourier 不变；0.97 与原 spec(for:profile:) 相同")
    func specReplacesLevelBlockOnly() {
        let female = UserProfile(sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: 29)
        for person in [profile, female] {
            for key in FeatureKey.allCases {
                let original = FeatureModelSpecs.spec(for: key, profile: person)
                #expect(FeatureModelSpecs.spec(for: key, profile: person, levelDiscount: P.levelDiscount) == original, "\(key.rawValue)")
                let replaced = FeatureModelSpecs.spec(for: key, profile: person, levelDiscount: 0.95)
                #expect(replaced.blocks.count == original.blocks.count)
                #expect(replaced.varianceDiscount == original.varianceDiscount)
                #expect(replaced.robustDF == original.robustDF)
                #expect(replaced.residualClip == original.residualClip)
                for (new, old) in zip(replaced.blocks, original.blocks) {
                    if case .level = old {
                        #expect(new == .level(discount: 0.95), "\(key.rawValue)")
                    } else {
                        #expect(new == old, "\(key.rawValue)")
                    }
                }
            }
        }
    }

    // MARK: - 影子滤波器

    @Test("δ = 0.97 的影子与主滤波器逐位相同：状态、累计对数似然、贡献步数（含缺失行、R1 饮酒夜、感染簇、lnRMSSD 第 15 夜替换）")
    func referenceShadowMatchesMainFilter() throws {
        var rows = makeSyntheticRows(days: 80, seed: 11)
        rows = SyntheticRows.injectingDrinkingNight(rows, at: 30)
        rows = SyntheticRows.injectingIllnessNight(rows, at: 60)
        rows = SyntheticRows.injectingIllnessNight(rows, at: 61)
        rows = SyntheticRows.replacingWithMissing(rows, at: 40..<42)
        var snapshot = EngineSnapshot.initial(profile: profile, seed: seed, calibrationSimulations: simulations)
        // 测试里临时给每个重选键插一个 0.97 影子（按 δ 升序放在第 2 位）。
        for key in P.reselectedFeatureKeys {
            let main = try #require(snapshot.filters[key])
            var shadows = try #require(snapshot.discountSelection.shadows[key])
            #expect(shadows.map(\.levelDiscount) == [0.95, 0.96, 0.98])
            shadows.insert(ShadowFilter(levelDiscount: 0.97, state: main), at: 2)
            snapshot.discountSelection.shadows[key] = shadows
        }
        let result = advancing(snapshot, rows: rows, over: 0...79)
        let selection = result.snapshot.discountSelection
        #expect(selection.phase == .collecting)
        for key in P.reselectedFeatureKeys {
            let shadow = try #require(selection.shadows[key]?.first { $0.levelDiscount == 0.97 })
            #expect(shadow.state == result.snapshot.filters[key], "\(key.rawValue)")
            #expect(shadow.logLikelihood == selection.mainLogLikelihood[key], "\(key.rawValue)")
            #expect(shadow.contributingSteps == selection.mainContributingSteps[key], "\(key.rawValue)")
            // 夜间键缺了 2 行（lnRMSSD 另有前 14 夜协变量缺失与外源夜），其余天天有观测：贡献步数确实在数
            #expect(shadow.contributingSteps >= 55, "\(key.rawValue)")
        }
        // 另外三个影子的状态确实与主滤波器不同（δ 进了先验）。
        let other = try #require(selection.shadows[.respiratoryRate]?.first { $0.levelDiscount == 0.95 })
        #expect(other.state != result.snapshot.filters[.respiratoryRate])
    }

    @Test("趋势特征不建影子、δ 不变：初值与收集期都没有 sleepRHR / vo2Max / walkingSpeed 的影子，选定结果也不含它们")
    func trendFeaturesAreNotReselected() throws {
        let initial = EngineSnapshot.initial(profile: profile, seed: seed, calibrationSimulations: simulations).discountSelection
        #expect(initial.phase == .collecting)
        #expect(Set(initial.shadows.keys) == Set(P.reselectedFeatureKeys))
        #expect(Set(initial.mainLogLikelihood.keys) == Set(P.reselectedFeatureKeys))
        #expect(initial.chosen.isEmpty)
        for key in [FeatureKey.sleepRHR, .vo2Max, .walkingSpeed] {
            #expect(initial.shadows[key] == nil)
            #expect(initial.levelDiscount(for: key) == P.levelDiscount)
        }
        let result = replay(randomWalkRows(days: 90, seed: 3))
        let reselection = try #require(result.outputs[selectionDay].discountReselection)
        #expect(Set(reselection.choices.keys) == Set(P.reselectedFeatureKeys))
        for key in [FeatureKey.sleepRHR, .vo2Max, .walkingSpeed] {
            #expect(result.snapshot.discountSelection.chosen[key] == nil)
            #expect(FeatureModelSpecs.spec(for: key, profile: profile, levelDiscount: 0.95) == FeatureModelSpecs.spec(for: key, profile: profile))
        }
    }

    // MARK: - 选定

    @Test("只在选定日（首个打分日 + 84）带 discountReselection：之前收集、之后选定且影子丢弃；逐键给出网格、燃烧期后的 ℓ 与步数")
    func reselectionHappensOnceOnDay84() throws {
        let result = replay(randomWalkRows(days: 100, seed: 3))
        #expect(result.outputs.compactMap(\.discountReselection).map(\.dayIndex) == [selectionDay])
        #expect(result.outputs.filter { $0.discountReselection != nil }.map(\.dayIndex) == [selectionDay])
        let reselection = try #require(result.outputs[selectionDay].discountReselection)
        for key in P.reselectedFeatureKeys {
            let choice = try #require(reselection.choices[key])
            #expect(choice.grid == grid)
            #expect(choice.logLikelihoods.count == 4)
            let allFinite = choice.logLikelihoods.allSatisfy { $0.isFinite }
            #expect(allFinite)
            if key == .lnRMSSD {
                // 协变量要 14 个值才有（R-5-2），前 14 夜 `.none`、不贡献：燃烧期后的步数少于其余键、但够 42
                #expect(choice.observations >= P.reselectionMinimumSteps && choice.observations < 85 - P.reselectionBurnInSteps)
            } else {
                // 天天有观测：85 个贡献步 − 14 个燃烧期步
                #expect(choice.observations == 85 - P.reselectionBurnInSteps, "\(key.rawValue)")
            }
            #expect(result.snapshot.discountSelection.levelDiscount(for: key) == choice.chosen)
        }
        let selection = result.snapshot.discountSelection
        #expect(selection.phase == .selected)
        #expect(selection.selectedAtDay == selectionDay)
        #expect(selection.shadows.isEmpty)
        #expect(selection.mainLogLikelihood.isEmpty)
        #expect(selection.mainContributingSteps.isEmpty)
    }

    @Test("水平随机游走方差大的合成序列选 0.95：呼吸率与步数的 ℓ 随 δ 单调降，0.95 领先 0.97 远超 1 nat")
    func randomWalkLevelSelectsLowestDiscount() throws {
        let result = replay(randomWalkRows(days: 90, seed: 3))
        let reselection = try #require(result.outputs[selectionDay].discountReselection)
        for key in [FeatureKey.respiratoryRate, .steps] {
            let choice = try #require(reselection.choices[key])
            #expect(choice.chosen == 0.95, "\(key.rawValue)：\(choice.logLikelihoods)")
            #expect(choice.reason == .selected, "\(key.rawValue)")
            #expect(zip(choice.logLikelihoods, choice.logLikelihoods.dropFirst()).allSatisfy { $0 > $1 }, "\(key.rawValue)：\(choice.logLikelihoods)")
            #expect(choice.logLikelihoods[0] - choice.logLikelihoods[2] >= P.reselectionLogBayesFactorThreshold, "\(key.rawValue)")
        }
    }

    @Test("水平静止的合成序列（平静夹具）ℓ(0.98) > ℓ(0.95)，选定 ∈ {0.97, 0.98}")
    func stationaryLevelPrefersLargerDiscount() throws {
        let result = replay(makeSyntheticRows(days: 90, seed: 7))
        let reselection = try #require(result.outputs[selectionDay].discountReselection)
        for key in P.reselectedFeatureKeys {
            let choice = try #require(reselection.choices[key])
            #expect(choice.logLikelihoods[3] > choice.logLikelihoods[0], "\(key.rawValue)：\(choice.logLikelihoods)")
            #expect([0.97, 0.98].contains(choice.chosen), "\(key.rawValue)：\(choice.logLikelihoods)")
        }
    }

    @Test("核心性质：选定后各键的状态与「从第 0 天起就用选定 δ」全量跑逐位相同；次日起逐日输出也相同")
    func swappedStateEqualsFullRunWithChosenDiscount() throws {
        let rows = randomWalkRows(days: 110, seed: 3)
        let reselected = replay(rows)
        let reselection = try #require(reselected.outputs[selectionDay].discountReselection)
        let chosen = reselection.choices.mapValues(\.chosen)
        #expect(chosen.values.contains { $0 != P.levelDiscount })   // 至少一个键真的换了 δ，性质才有内容
        // 对照：初值快照直接处在「已选定」，δ 从第 0 天起就是选定值，没有影子、不再重选。
        var fixed = EngineSnapshot.initial(profile: profile, seed: seed, calibrationSimulations: simulations)
        fixed.discountSelection = DiscountSelectionState(
            phase: .selected, shadows: [:], mainLogLikelihood: [:], mainContributingSteps: [:], chosen: chosen, selectedAtDay: nil
        )
        let throughSelection = advancing(fixed, rows: rows, over: 0...selectionDay)
        let atSelection = replay(Array(rows[0...selectionDay])).snapshot
        #expect(atSelection.filters == throughSelection.snapshot.filters)
        let full = advancing(throughSelection.snapshot, rows: rows, over: (selectionDay + 1)...(rows.count - 1))
        #expect(reselected.snapshot.filters == full.snapshot.filters)
        for (offset, output) in full.outputs.enumerated() {
            let day = selectionDay + 1 + offset
            #expect(reselected.outputs[day].features == output.features, "第 \(day) 天")
        }
        // 其余状态本来就与 δ 无关：CUSUM、急性、SWC 与改标两边相同。
        #expect(reselected.snapshot.cusum == full.snapshot.cusum)
        #expect(reselected.snapshot.acute == full.snapshot.acute)
        #expect(reselected.snapshot.swc == full.snapshot.swc)
        #expect(reselected.snapshot.relabels == full.snapshot.relabels)
    }

    @Test("增量 = 全量：在选定日前后切开逐日 advance，快照与逐日输出与整段 replay 逐位相同")
    func incrementalEqualsFullAcrossSelectionDay() {
        let rows = randomWalkRows(days: 100, seed: 5)
        let full = replay(rows)
        for split in [1, 60, selectionDay - 1, selectionDay, selectionDay + 1, 95] {
            let partial = replay(Array(rows[0..<split]))
            let rest = advancing(partial.snapshot, rows: rows, over: split...(rows.count - 1))
            #expect(rest.snapshot == full.snapshot, "从第 \(split) 天续跑")
            #expect(partial.outputs + rest.outputs == full.outputs, "从第 \(split) 天续跑")
        }
    }

    @Test("冷启动重置（连续缺失 > 60 天）清空已选 δ 并重新收集：主滤波器回到 0.97，新的首个打分日 + 84 天再选一次")
    func coldStartResetClearsSelection() throws {
        // 0…99 有数据（第 84 天选定），100…161 缺失 62 天，第 162 天起恢复。
        let observed = randomWalkRows(days: 262, seed: 3)
        let rows = SyntheticRows.replacingWithMissing(observed, at: 100..<162)
        let result = replay(rows)
        let first = try #require(result.outputs[selectionDay].discountReselection)
        #expect(first.choices[.respiratoryRate]?.chosen == 0.95)
        // 门控键的连续缺失在第 162 天步前 = 62 > 60：当天第 0 步冷启动重置（降级只在 61 那天记，但重置每天都做）。
        let resetDay = 162
        let beforeReset = replay(Array(rows[0..<resetDay]))
        #expect(beforeReset.snapshot.discountSelection.phase == .collecting)   // 缺失期间每天重置，早已回到收集
        #expect(beforeReset.snapshot.discountSelection.chosen.isEmpty)
        #expect(beforeReset.snapshot.firstScoredDay == nil)
        // 回到 0.97：恢复后第一天呼吸率的一步等于按 0.97 规格手算的一步。
        var snapshot = beforeReset.snapshot
        var manual = try #require(snapshot.filters[.respiratoryRate])
        _ = EngineRunner.advance(&snapshot, rows: rows, at: resetDay)
        let expectedStep = FeatureFilter.step(
            &manual, key: .respiratoryRate, spec: FeatureModelSpecs.spec(for: .respiratoryRate, profile: profile),
            row: rows[resetDay], regressors: nil, cusumFrozen: false
        )
        #expect(expectedStep != nil)
        #expect(snapshot.filters[.respiratoryRate] == manual)
        // 新的首个打分日是 162：第 246 天再选一次，全程恰好两次。
        #expect(snapshot.firstScoredDay == resetDay)
        #expect(result.outputs.compactMap(\.discountReselection).map(\.dayIndex) == [selectionDay, resetDay + selectionDay])
        #expect(result.snapshot.discountSelection.phase == .selected)
        #expect(result.snapshot.discountSelection.selectedAtDay == resetDay + selectionDay)
    }

    @Test("硬件更换同时给影子置 14 天倒计时：收集期里更换，影子与主滤波器的倒计时一起走")
    func hardwareChangeCountsDownShadowsToo() throws {
        let rows = makeSyntheticRows(days: 50, seed: 7).editing(40) { $0.hardwareChanged = true }
        let result = replay(Array(rows[0...40]))
        for key in P.reselectedFeatureKeys {
            let expected = EngineParameters.hardwareChangeFeatureKeys.contains(key) ? EngineParameters.hardwareChangeDurationDays - 1 : 0
            #expect(result.snapshot.filters[key]?.hardwareChangeDaysRemaining == expected, "\(key.rawValue)")
            let shadows = try #require(result.snapshot.discountSelection.shadows[key])
            #expect(shadows.allSatisfy { $0.state.hardwareChangeDaysRemaining == expected }, "\(key.rawValue)")
        }
    }

    // MARK: - 编解码

    @Test("旧快照 JSON 没有 discountSelection 可解码为初值；新快照往返相等；旧输出 JSON 没有 discountReselection 解出 nil，选定日的输出往返相等")
    func decodesLegacyJSON() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let result = replay(randomWalkRows(days: 90, seed: 3))
        let collecting = replay(Array(randomWalkRows(days: 90, seed: 3)[0..<50])).snapshot
        for snapshot in [collecting, result.snapshot] {
            let data = try encoder.encode(snapshot)
            #expect(try JSONDecoder().decode(EngineSnapshot.self, from: data) == snapshot)
            var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
            #expect(object["discountSelection"] != nil)
            object.removeValue(forKey: "discountSelection")
            let legacy = try JSONDecoder().decode(EngineSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
            #expect(legacy.discountSelection == DiscountSelectionState.initial(filters: legacy.filters))
            #expect(legacy.filters == snapshot.filters)
        }
        // 输出：非选定日不写这个键（与 2.5.0 的 JSON 同形）；选定日往返相等。
        let ordinary = try encoder.encode(result.outputs[selectionDay - 1])
        let ordinaryObject = try #require(try JSONSerialization.jsonObject(with: ordinary) as? [String: Any])
        #expect(ordinaryObject["discountReselection"] == nil)
        #expect(try JSONDecoder().decode(DailyEngineOutput.self, from: ordinary).discountReselection == nil)
        let selected = result.outputs[selectionDay]
        #expect(selected.discountReselection != nil)
        #expect(try JSONDecoder().decode(DailyEngineOutput.self, from: encoder.encode(selected)) == selected)
    }
}
