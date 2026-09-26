import Foundation
import ModelEngine

/// AE 表每阶段的预注册选择（阶段 7 Task 10；计划 Task 10「目标、约束、平局」与第 6.2 节，未改动）。纯函数。
///
/// - 约束：红色事件 ≤ 3.00 / 激活人年；无意义推送 ≤ 6.0 / 人年。阶段 1、2 的推送按计划用近似「本格红色事件 + **现行**周报误报」
///   （`pushRate(for:stage:legacyFindingWeekRate:)`），阶段 3 用本格自己的空跑（红色事件 + 本格的误报周报）。两者都按原始值比，不先取整
///  （裁定 R-P7-C5：硬预算按未取整的点估计判，表里显示两位小数）。
/// - 目标：感染检出（急性注入、确认层红色、窗 = 簇首夜至簇末 + 2 夜）最大。
/// - 平局：与满足约束的最高检出相差 < 0.5 个百分点视为并列（第 6.2 节），取改动更少的（`AcuteTuning.changesFromLegacy`）；
///   仍并列时依次取：下限离现行更近（RHR、RR 下限在候选表里的位次之和更小）、检出更高、红色事件更低、网格序号更小（裁定 R-P7-C4：
///   计划只写了「取改动更少的 / 离生产值更近的网格点」，这几条把它补成全序，免得靠字典顺序决定）。
/// - 某阶段没有一格满足约束 → 没有赢家，网格到此为止、不往下一阶段带（裁定 R-P7-C4；不许换网格重跑到过为止，第 6.2 节第 1 条）。
public enum AcuteVariantSelection {

    /// 红色事件的预算（每激活人年）。
    public static let redBudget = 3.0
    /// 无意义推送的预算（每人年）。
    public static let pushBudget = 6.0
    /// 检出的并列容差（比例）：0.5 个百分点。
    public static let detectionTieTolerance = 0.005

    /// 选择用的推送：阶段 1、2 = 本格红色事件 + 现行的误报周报；阶段 3（与现行行）= 本格自己的。
    public static func pushRate(for tally: AcuteVariantTally, stage: Int, legacyFindingWeekRate: Double?) -> Double? {
        if stage == 1 || stage == 2 {
            guard let red = tally.redEventRate, let weeks = legacyFindingWeekRate else { return nil }
            return red + weeks
        }
        return tally.pushRate
    }

    /// 是否满足本阶段的约束。
    public static func isFeasible(_ tally: AcuteVariantTally, stage: Int, legacyFindingWeekRate: Double?) -> Bool {
        guard let red = tally.redEventRate, red <= redBudget,
              let pushes = pushRate(for: tally, stage: stage, legacyFindingWeekRate: legacyFindingWeekRate), pushes <= pushBudget,
              tally.infections.rate != nil
        else { return false }
        return true
    }

    /// 本阶段的赢家；没有满足约束的格为 nil。`cells` 须是同一阶段的格。
    public static func winner(
        _ cells: [(variant: AcuteVariant, tally: AcuteVariantTally)], legacyFindingWeekRate: Double?
    ) -> AcuteVariant? {
        let feasible = cells.filter { isFeasible($0.tally, stage: $0.variant.stage, legacyFindingWeekRate: legacyFindingWeekRate) }
        guard let best = feasible.compactMap({ $0.tally.infections.rate }).max() else { return nil }
        let tied = feasible.filter { ($0.tally.infections.rate ?? 0) > best - detectionTieTolerance }
        return tied.min { lhs, rhs in
            orderKey(lhs) < orderKey(rhs)
        }?.variant
    }

    /// 平局的全序键（小者优先）。
    private static func orderKey(_ cell: (variant: AcuteVariant, tally: AcuteVariantTally)) -> OrderKey {
        OrderKey(
            changes: cell.variant.tuning.changesFromLegacy,
            floorRank: floorRank(cell.variant.tuning.floors),
            negativeDetection: -(cell.tally.infections.rate ?? 0),
            red: cell.tally.redEventRate ?? .infinity,
            stage: cell.variant.stage,
            index: cell.variant.index
        )
    }

    private struct OrderKey: Comparable {
        let changes: Int
        let floorRank: Int
        let negativeDetection: Double
        let red: Double
        let stage: Int
        let index: Int

        static func < (lhs: OrderKey, rhs: OrderKey) -> Bool {
            (lhs.changes, lhs.floorRank, lhs.negativeDetection, lhs.red, lhs.stage, lhs.index)
                < (rhs.changes, rhs.floorRank, rhs.negativeDetection, rhs.red, rhs.stage, rhs.index)
        }
    }

    /// RHR、RR 下限在候选表里的位次之和（无 = 0）。
    static func floorRank(_ floors: AcuteTuning.Floors) -> Int {
        let rhr = EngineParameters.AcuteScale.sleepRHRFloorCandidates.firstIndex(of: floors.sleepRHR) ?? 0
        let rr = EngineParameters.AcuteScale.respiratoryRateFloorCandidates.firstIndex(of: floors.respiratoryRate) ?? 0
        return rhr + rr
    }
}
