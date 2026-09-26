import Foundation
import ModelEngine

/// T11 第四轮（控制者 2026-09-25 裁定 R-P7-C12；预注册原文与落地口径见回放第 20.3 节，先于本轮任何回放提交）。
///
/// - 选择（只看调参种子）：18 格（`AcuteVariant.round4()`）里可行 ⇔ 红色事件 ≤ 3.0、无意义推送（本格空跑）≤ 6、长期层 ≤ 2、数值失效用户 = 0；
///   取感染检出个数最多者，平局取红色事件更低者，再平局取编号更小者。
/// - 判定：(i) 赢家在留出种子**与**新种子上都满足「红色 ≤ 3.15、检出个数 ≥ 同组 V₀、推送 ≤ 6、长期 ≤ 2、数值失效 0」→ 采纳赢家；
///   (ii) 否则 4-01（= 3-03、m = 1）在新种子上满足同一组条件 → 采纳 4-01；(iii) 否则维持生产。只取第一个成立的，没有别的选择。
/// 全部按未取整的点估计（R-P7-C5）。
public enum AcuteRound4 {

    /// 调参种子上的可行判据。
    public static func isFeasible(_ tally: AcuteVariantTally) -> Bool {
        guard let red = tally.redEventRate, red <= AcuteVariantSelection.redBudget,
              let pushes = tally.pushRate, pushes <= AcuteVariantSelection.pushBudget,
              let longTerm = tally.longTermRate, longTerm <= longTermBudget,
              tally.numericallyBrokenUsers == 0,
              tally.infections.total > 0
        else { return false }
        return true
    }

    /// 长期层的预算（每激活人年）。
    public static let longTermBudget = 2.0
    /// 确认组上的红色预算（每激活人年）。
    public static let confirmationRedBudget = 3.15

    /// 第四轮的赢家；没有可行格为 nil。
    public static func winner(_ cells: [(variant: AcuteVariant, tally: AcuteVariantTally)]) -> AcuteVariant? {
        cells.filter { isFeasible($0.tally) }.min { lhs, rhs in
            (-lhs.tally.infections.detected, lhs.tally.redEventRate ?? .infinity, lhs.variant.index)
                < (-rhs.tally.infections.detected, rhs.tally.redEventRate ?? .infinity, rhs.variant.index)
        }?.variant
    }

    /// 一格在一组确认种子上是否过关（对照同组的 V₀：检出个数 ≥ V₀，同一批簇）。
    public static func passesConfirmation(_ tally: AcuteVariantTally, legacy: AcuteVariantTally) -> Bool {
        guard let red = tally.redEventRate, red <= confirmationRedBudget,
              let pushes = tally.pushRate, pushes <= AcuteVariantSelection.pushBudget,
              let longTerm = tally.longTermRate, longTerm <= longTermBudget,
              tally.numericallyBrokenUsers == 0,
              tally.infections.total == legacy.infections.total,
              tally.infections.detected >= legacy.infections.detected
        else { return false }
        return true
    }

    /// 判定的结果。
    public enum Decision: Sendable, Equatable {
        /// (i)：采纳第四轮的赢家。
        case adoptWinner(AcuteVariant)
        /// (ii)：采纳 4-01（3-03、m = 1）。
        case adoptFallback(AcuteVariant)
        /// (iii)：维持生产。
        case keepProduction

        public var adopted: AcuteVariant? {
            switch self {
            case .adoptWinner(let variant), .adoptFallback(let variant): variant
            case .keepProduction: nil
            }
        }
    }

    /// 按 (i) → (ii) → (iii) 判。`holdout` / `fresh` 须含 V₀（`.legacy`）与相关格。
    public static func decide(
        winner: AcuteVariant?, holdout: [AcuteTuning: AcuteVariantTally], fresh: [AcuteTuning: AcuteVariantTally]
    ) -> Decision {
        let fallback = AcuteVariant.round4()[0]
        if let winner,
           let holdoutLegacy = holdout[.legacy], let freshLegacy = fresh[.legacy],
           let winnerHoldout = holdout[winner.tuning], let winnerFresh = fresh[winner.tuning],
           passesConfirmation(winnerHoldout, legacy: holdoutLegacy),
           passesConfirmation(winnerFresh, legacy: freshLegacy) {
            return .adoptWinner(winner)
        }
        if let freshLegacy = fresh[.legacy], let fallbackFresh = fresh[fallback.tuning],
           passesConfirmation(fallbackFresh, legacy: freshLegacy) {
            return .adoptFallback(fallback)
        }
        return .keepProduction
    }

    /// 一次第四轮的全部结果。
    public struct Result: Sendable, Equatable {
        public let tuningConfiguration: ReplayConfiguration
        public let holdoutConfiguration: ReplayConfiguration
        public let freshConfiguration: ReplayConfiguration
        /// V₀ 与 18 格。
        public let variants: [AcuteVariant]
        public let tuning: [AcuteTuning: AcuteVariantTally]
        public let holdout: [AcuteTuning: AcuteVariantTally]
        public let fresh: [AcuteTuning: AcuteVariantTally]
        public let winner: AcuteVariant?
        public let decision: Decision
    }

    /// 跑第四轮：三组种子各跑 V₀ 与 18 格（空跑 + 急性注入），调参种子上选，留出与新种子上判。
    public static func run(
        tuning: ReplayConfiguration, holdout: ReplayConfiguration, fresh: ReplayConfiguration,
        progress: (@Sendable (String, Int, Int) -> Void)? = nil
    ) async -> Result {
        let variants = [AcuteVariant.legacy] + AcuteVariant.round4()
        let tunings = variants.map(\.tuning)
        let tuningResults = await AcuteVariantGrid.evaluate(tuning, tunings: tunings) { progress?("调参", $0, $1) }
        let cells = AcuteVariant.round4().compactMap { variant in tuningResults[variant.tuning].map { (variant: variant, tally: $0) } }
        let winner = winner(cells)
        let holdoutResults = await AcuteVariantGrid.evaluate(holdout, tunings: tunings) { progress?("留出", $0, $1) }
        let freshResults = await AcuteVariantGrid.evaluate(fresh, tunings: tunings) { progress?("新种子", $0, $1) }
        return Result(
            tuningConfiguration: tuning, holdoutConfiguration: holdout, freshConfiguration: fresh, variants: variants,
            tuning: tuningResults, holdout: holdoutResults, fresh: freshResults, winner: winner,
            decision: decide(winner: winner, holdout: holdoutResults, fresh: freshResults)
        )
    }
}
