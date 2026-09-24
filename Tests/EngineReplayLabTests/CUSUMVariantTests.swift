import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

@Suite("CUSUMVariant：离线重算的规则")
struct CUSUMVariantTests {

    private typealias F = TraceFixtures

    // 递推本身（越阈、确认、清零、缺失、R0）用无门的 `ungated` 测：夹具的呼吸率、皮温 z 默认缺席，带门的 `current` 永远不红。

    @Test("现行变体带引擎的次要通道门（阈、窗取 EngineParameters.CUSUM），无门变体是 2.1.0 的规则")
    func currentCarriesProductionGate() {
        #expect(CUSUMVariant.current.secondaryGateZ == EngineParameters.CUSUM.secondaryGateZ)
        #expect(CUSUMVariant.ungated.secondaryGateZ == nil)
        #expect(CUSUMVariant.catalog.first == .current)
        let days = [F.day(0, residual: 2, threshold: 1), F.day(1, residual: 2, threshold: 1, skinTempZ: 2)]
        #expect(CUSUMVariant.current.redRows(in: days) == [1])
        let quiet = [F.day(0, residual: 2, threshold: 1), F.day(1, residual: 2, threshold: 1, skinTempZ: 1.9)]
        #expect(CUSUMVariant.current.redRows(in: quiet).isEmpty)
        #expect(CUSUMVariant.ungated.redRows(in: quiet) == [1])
    }

    /// k = 0.5，h = 1：残差 2 → S = 1.5（越阈）→ 次夜 S = 3（越阈，红）。
    @Test("两个连续越阈观测夜为红，红后清零")
    func twoConsecutiveOverThresholdNightsAreRed() {
        let days = [F.day(0, residual: 2, threshold: 1), F.day(1, residual: 2, threshold: 1), F.day(2, residual: 0.6, threshold: 1)]
        #expect(CUSUMVariant.ungated.redRows(in: days) == [1])
    }

    @Test("缺失夜打断连续；连续缺失 >14 夜清零统计量")
    func missingNightsBreakConfirmationAndReset() {
        var days = [F.day(0, residual: 2, threshold: 1), F.day(1, residual: nil, threshold: 1), F.day(2, residual: 2, threshold: 1)]
        #expect(CUSUMVariant.ungated.redRows(in: days).isEmpty)
        // 第 2 夜越阈（S = 3），随后 15 个缺失夜清零，第 18 夜 S = 0.1 不越阈。
        days = [F.day(0, residual: 3.5, threshold: 2.5)]
        days += (1...15).map { F.day($0, residual: nil, threshold: 2.5) }
        days.append(F.day(16, residual: 0.6, threshold: 2.5))
        days.append(F.day(17, residual: 0.6, threshold: 2.5))
        #expect(CUSUMVariant.ungated.redRows(in: days).isEmpty)
    }

    @Test("R0 夜阈值 ×1.5；「R0 夜不喂」让 R0 夜视同缺失")
    func contextNights() {
        let days = [
            F.day(0, residual: 2, threshold: 1),
            F.day(1, residual: 1.2, threshold: 1, hasContextLabel: true),   // S = 2.2 > 1.5：越阈 → 红
        ]
        #expect(CUSUMVariant.ungated.redRows(in: days) == [1])
        let excluding = CUSUMVariant(name: "R0 夜不喂", excludesContextNights: true)
        #expect(excluding.redRows(in: days).isEmpty)
    }

    @Test("h 倍数与三夜确认")
    func thresholdScaleAndConfirmation() {
        let days = (0..<3).map { F.day($0, residual: 2, threshold: 1) }  // S = 1.5, 3, 4.5
        #expect(CUSUMVariant.ungated.redRows(in: days) == [1])
        #expect(CUSUMVariant(name: "h×2", thresholdScale: 2).redRows(in: days) == [2])
        #expect(CUSUMVariant(name: "三夜", confirmationNights: 3).redRows(in: days) == [2])
    }

    @Test("步前清零（缺失重置或 R3）")
    func resetBeforeStep() {
        let days = [F.day(0, residual: 2, threshold: 1), F.day(1, residual: 2, threshold: 1, resetBeforeStep: true)]
        // 第 1 夜清零后 S = 1.5 仍越阈，但连续计数也清了 → 不红。
        #expect(CUSUMVariant.ungated.redRows(in: days).isEmpty)
    }

    @Test("次要通道门：门关时不报也不清零，门一开就报")
    func secondaryGate() {
        let gated = CUSUMVariant(name: "门", secondaryGateZ: 1.5)
        let closed = (0..<3).map { F.day($0, residual: 2, threshold: 1, respiratoryZ: 0.2, skinTempZ: 0.1) }
        #expect(gated.redRows(in: closed).isEmpty)
        #expect(CUSUMVariant.ungated.redRows(in: closed) == [1])
        // 第 3 夜皮温 z 1.6：门开，统计量一路累积到这里才报红。
        let opening = closed + [F.day(3, residual: 2, threshold: 1, skinTempZ: 1.6)]
        #expect(gated.redRows(in: opening) == [3])
        // 门回看 3 夜：第 0 夜的呼吸率证据在第 2 夜仍然有效。
        let early = [F.day(0, residual: 2, threshold: 1, respiratoryZ: 2)] + (1..<3).map { F.day($0, residual: 2, threshold: 1) }
        #expect(gated.redRows(in: early) == [1])
    }

    @Test("φ 取 0 的校准期间 h 不低于保底值")
    func fallbackThresholdAppliesOnlyWhilePhiIsZero() {
        let variant = CUSUMVariant(name: "保底", fallbackPhi: 0.35)
        let floor = variant.fallbackThreshold ?? 0
        #expect(floor > 4 && floor < 5)
        // h = 1 时残差 2 两夜即红；φ = 0 期间 h 抬到保底值，两夜不红。
        let zeroPhi = (0..<2).map { F.day($0, residual: 2, threshold: 1, activePhi: 0) }
        #expect(variant.redRows(in: zeroPhi).isEmpty)
        #expect(CUSUMVariant.ungated.redRows(in: zeroPhi) == [1])
        let estimated = (0..<2).map { F.day($0, residual: 2, threshold: 1, activePhi: 0.4) }
        #expect(variant.redRows(in: estimated) == [1])
    }

    @Test("未激活的日子不推进")
    func inactiveDaysAreSkipped() {
        let cold = ActiveLayers(acuteRules: true, acuteCUSUM: false, longTerm: false, behavior: false, swcBand: false)
        let days = [F.day(0, layers: cold, residual: 5, threshold: 1), F.day(1, residual: 0.6, threshold: 1)]
        #expect(CUSUMVariant.ungated.redRows(in: days).isEmpty)
    }
}
