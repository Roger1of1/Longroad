import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// δ_level 重选的影子滤波器没有周回退（阶段 4 收口遗留项；控制者裁定 R4-C-6）：坏掉的影子既赢不了、也污染不了重选。
///
/// 影子一步的采纳规则与主滤波器相同（R-2-2 的有限性 + 规格 12 的协方差正定），被拒的一步不写回、不计入 ℓ 与贡献步数
///（`EngineRunner.stepShadows`）。于是坏掉的影子（NaN、协方差不定——此后每一步都被拒）贡献步数停在坏的那天，选定日它所在的键
/// 各滤波器步数不一致、按 `.insufficient` 保持 0.97（`DiscountReselector.reselect`），状态不会被换入；主滤波器与别的键逐位不受影响
///（影子不回写主滤波器）。坏了的效果只是「这个键这次不重选」——等于没有重选时的默认值。
@Suite("影子滤波器损坏：赢不了、也污染不了重选（R4-C-6）")
struct ShadowCorruptionTests {

    private typealias P = EngineParameters.FeatureModel

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_925
    private let simulations = 500
    /// 夹具第 0 行就打分，选定日 = 0 + 12 × 7。
    private let selectionDay = 84
    /// 在收集期中段（燃烧期之后）把影子弄坏。
    private let corruptionDay = 40

    /// 呼吸率的真实水平从第 30 天起走随机游走（每天 SD 0.3 rpm）：干净的跑法里 δ = 0.95 的影子以远超 1 nat 的优势当选
    ///（与 `DiscountReselectionTests.randomWalkLevelSelectsLowestDiscount` 同一构造）。坏掉的正是这个本该赢的影子。
    private func rows() -> [FeatureRow] {
        var generator = SeededGenerator(seed: 3)
        var respiratory = 0.0
        var rows = makeSyntheticRows(days: 100, seed: 7)
        for index in rows.indices {
            let step = generator.nextGaussian()
            if index >= 30 { respiratory += 0.3 * step }
            let offset = respiratory
            rows = rows.editing(index) { row in
                row.respiratoryRate = row.respiratoryRate.map { $0 + offset }
            }
        }
        return rows
    }

    /// 第 `corruptionDay` 天之前正常跑，然后用 `corrupt` 改呼吸率 δ = 0.95 的影子，再逐日推进到末尾。
    private func run(
        _ rows: [FeatureRow], corrupt: (inout ShadowFilter) -> Void
    ) throws -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        let head = EngineRunner.replay(
            rows: Array(rows[0..<corruptionDay]), profile: profile, seed: seed, calibrationSimulations: simulations
        )
        var snapshot = head.snapshot
        let index = try #require(snapshot.discountSelection.shadows[.respiratoryRate]?.firstIndex { $0.levelDiscount == 0.95 })
        try #require(snapshot.discountSelection.shadows[.respiratoryRate]?[index].contributingSteps ?? 0 > P.reselectionBurnInSteps)
        if var shadow = snapshot.discountSelection.shadows[.respiratoryRate]?[index] {
            corrupt(&shadow)
            snapshot.discountSelection.shadows[.respiratoryRate]?[index] = shadow
        }
        var outputs = head.outputs
        for t in corruptionDay..<rows.count {
            outputs.append(EngineRunner.advance(&snapshot, rows: rows, at: t))
        }
        return (snapshot, outputs)
    }

    /// 协方差不再正定：一维（呼吸率只有水平块）时水平方差取负；多维时水平与第二个分量的相关改成 3（|ρ| > 1，对角仍全正）。
    private static func makingIndefinite(_ dlm: DLMState) -> DLMState {
        var broken = dlm
        let dimension = dlm.mean.count
        guard dimension > 1 else {
            broken.covariance[0] = -abs(dlm.covariance[0])
            return broken
        }
        let cross = 3 * (dlm.covariance[0] * dlm.covariance[dimension + 1]).squareRoot()
        broken.covariance[1] = cross
        broken.covariance[dimension] = cross
        return broken
    }

    @Test(
        "本该当选的影子（呼吸率 δ = 0.95）坏了——均值 NaN 或协方差不定：此后每步被拒、贡献步数停住；选定日呼吸率按 insufficient 保持 0.97、状态不换入；主滤波器逐日输出与别的键的选定逐位不变",
        arguments: ["NaN 均值", "协方差不定"]
    )
    func corruptedShadowNeitherWinsNorPoisons(kind: String) throws {
        let rows = rows()
        let clean = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations)
        let cleanChoice = try #require(clean.outputs[selectionDay].discountReselection?.choices[.respiratoryRate])
        #expect(cleanChoice.chosen == 0.95 && cleanChoice.reason == .selected, "前提：干净的跑法里这个影子当选")

        let broken = try run(rows) { shadow in
            if kind == "NaN 均值" {
                shadow.state.dlm.mean[0] = .nan
            } else {
                shadow.state.dlm = Self.makingIndefinite(shadow.state.dlm)
                #expect(!EngineRunner.isPositiveDefinite(shadow.state.dlm.covariance, dimension: shadow.state.dlm.mean.count))
            }
        }

        // 影子不回写主滤波器：选定日之前每一天的输出逐位相同。
        #expect(Array(broken.outputs[0..<selectionDay]) == Array(clean.outputs[0..<selectionDay]))

        let reselection = try #require(broken.outputs[selectionDay].discountReselection)
        let brokenChoice = try #require(reselection.choices[.respiratoryRate])
        #expect(brokenChoice.chosen == P.levelDiscount)
        #expect(brokenChoice.reason == .insufficient)
        #expect(brokenChoice.observations == 0, "各滤波器步数不一致：不可比")
        // 坏影子的 ℓ 停在坏的那天之前（全部有限），没有一个非有限的数进判定。
        #expect(brokenChoice.logLikelihoods.allSatisfy { $0.isFinite })
        #expect(broken.snapshot.discountSelection.levelDiscount(for: .respiratoryRate) == P.levelDiscount)
        let mainState = try #require(broken.snapshot.filters[.respiratoryRate])
        #expect(mainState.dlm.mean.allSatisfy { $0.isFinite })
        #expect(EngineRunner.isPositiveDefinite(mainState.dlm.covariance, dimension: mainState.dlm.mean.count))

        // 别的键：选定结果与换入后的状态逐位相同。
        let cleanReselection = try #require(clean.outputs[selectionDay].discountReselection)
        for key in P.reselectedFeatureKeys where key != .respiratoryRate {
            #expect(reselection.choices[key] == cleanReselection.choices[key], "\(key.rawValue)")
            #expect(broken.snapshot.filters[key] == clean.snapshot.filters[key], "\(key.rawValue)")
        }
        // 选定之后呼吸率照常有输出（按 0.97 继续）。
        for t in (selectionDay + 1)..<rows.count {
            #expect(broken.outputs[t].features[.respiratoryRate]?.level.isFinite == true, "第 \(t) 天")
        }
    }

    @Test("非有限的 ℓ 进不了落盘的快照：EngineService 用默认的 JSONEncoder（非有限数抛错），所以库里读回的影子只可能是引擎自己逐步采纳出来的有限值")
    func nonFiniteShadowCannotBePersisted() throws {
        var snapshot = EngineRunner.replay(
            rows: Array(rows()[0..<corruptionDay]), profile: profile, seed: seed, calibrationSimulations: simulations
        ).snapshot
        #expect(throws: (any Error).self) {
            var poisoned = snapshot
            poisoned.discountSelection.shadows[.respiratoryRate]?[0].logLikelihood = .infinity
            _ = try JSONEncoder().encode(poisoned)
        }
        snapshot.discountSelection.shadows[.respiratoryRate]?[0].state.dlm.mean[0] = .nan
        #expect(throws: (any Error).self) {
            _ = try JSONEncoder().encode(snapshot)
        }
    }
}
