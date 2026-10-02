import Foundation
import ModelEngine

/// T12 第二次预注册的选择与采纳判定（裁定 R-P7-M13，计划 Task 12「第二次预注册」）。规则原文见计划；本类型是它的可执行形式，
/// 按未取整的点估计比（R-P7-C5）。
///
/// **选择**（选择种子，只在 Q1–Q4 里选）：一个处理可行 ⇔ 两档记录比例（0.5 与 1.0）下各自对同一档的 V0 七条约束都成立；
/// 目标 = 记录比例 0.5 下有记录女性的感染检出最大；平局同 R-P7-M8（检出差 < 0.5 个百分点为并列，依次取改动更少、0.5 档全人群红色更低、网格序更小）。
///
/// **采纳**（确认种子，两档都要）：选中的处理红色 ≤ max(3.15, V0)、检出 ≥ V0 − 1 个百分点、推送 ≤ 6.0、长期 ≤ 2、DLM 失效 0
///（`MenstrualVariantSelection.budgets(isHoldout: true)`），且三条避孕约束成立。
public enum MenstrualRecordsSelection {

    public enum Constraint: String, Sendable, CaseIterable {
        case populationRed
        case trackedRedNotAboveMale
        case pushes
        case populationDetection
        case loggedHormonalLutealPrecision
        case unloggedHormonalLutealNotAboveControl
        case hormonalRedNotAboveMale

        public var title: String {
            switch self {
            case .populationRed: "全人群红色 ≤ max(3.00, V0)"
            case .trackedRedNotAboveMale: "有记录女性红色 ≤ 男性"
            case .pushes: "推送 ≤ 6.0"
            case .populationDetection: "全人群检出 ≥ V0"
            case .loggedHormonalLutealPrecision: "记了避孕方式的激素避孕者 LUTEAL 精确率 ≥ 0.9"
            case .unloggedHormonalLutealNotAboveControl: "没记避孕方式的激素避孕者 LUTEAL 夜 ≤ V0"
            case .hormonalRedNotAboveMale: "激素避孕者红色 ≤ 男性"
            }
        }

        /// 确认种子上也要成立的（采纳预算之外的避孕三条）。
        public var isContraception: Bool {
            switch self {
            case .loggedHormonalLutealPrecision, .unloggedHormonalLutealNotAboveControl, .hormonalRedNotAboveMale: true
            case .populationRed, .trackedRedNotAboveMale, .pushes, .populationDetection: false
            }
        }
    }

    /// 目标所在的记录比例（选择用）。
    public static let selectionShare = 0.5

    /// 一格对同一档 V0 的七条约束。前四条与第一次预注册同一口径（`MenstrualVariantSelection.constraints`）。
    public static func constraints(_ tally: MenstrualVariantTally, control: MenstrualVariantTally) -> [Constraint: Bool] {
        let base = MenstrualVariantSelection.constraints(tally, control: control)
        var result: [Constraint: Bool] = [:]
        result[.populationRed] = base[.populationRed] ?? false
        result[.trackedRedNotAboveMale] = base[.trackedRedNotAboveMale] ?? false
        result[.pushes] = base[.pushes] ?? false
        result[.populationDetection] = base[.populationDetection] ?? false
        result[.loggedHormonalLutealPrecision] = tally.hormonalLutealLabels(logged: true).precision
            .map { $0 >= MenstrualVariantSelection.hormonalPrecisionFloor } ?? true
        result[.unloggedHormonalLutealNotAboveControl] =
            tally.hormonalLutealLabels(logged: false).labeled <= control.hormonalLutealLabels(logged: false).labeled
        if let hormonal = tally.redEventRate(.femaleHormonal), let male = tally.redEventRate(.male) {
            result[.hormonalRedNotAboveMale] = hormonal <= male
        } else {
            result[.hormonalRedNotAboveMale] = false
        }
        return result
    }

    /// 某一档里这个处理的格与 V0。
    static func cell(
        _ handling: MenstrualHandling, share: Double, in grid: [Double: MenstrualRecordsGrid.Cells]
    ) -> (variant: MenstrualVariant, tally: MenstrualVariantTally, control: MenstrualVariantTally)? {
        guard let cells = grid[share], let control = cells[.control],
              let variant = MenstrualVariant.healthRecordCandidates(share: share).first(where: { $0.tuning.handling == handling }),
              let tally = cells[variant] else { return nil }
        return (variant, tally, control)
    }

    /// 这个处理在两档下七条约束都成立。缺哪一档都算不可行。
    public static func isFeasible(_ handling: MenstrualHandling, in grid: [Double: MenstrualRecordsGrid.Cells]) -> Bool {
        MenstrualVariant.healthRecordShares.allSatisfy { share in
            guard let cell = cell(handling, share: share, in: grid) else { return false }
            return constraints(cell.tally, control: cell.control).values.allSatisfy { $0 }
        }
    }

    /// 预注册选出的处理；没有可行格为 nil（不采纳）。
    public static func select(_ grid: [Double: MenstrualRecordsGrid.Cells]) -> MenstrualHandling? {
        let feasible = MenstrualHandling.allCases.compactMap { handling -> (variant: MenstrualVariant, tally: MenstrualVariantTally)? in
            guard isFeasible(handling, in: grid), let cell = cell(handling, share: selectionShare, in: grid) else { return nil }
            return (cell.variant, cell.tally)
        }
        guard let best = feasible.compactMap({ MenstrualVariantSelection.trackedDetection($0.tally) }).max() else { return nil }
        let tied = feasible.filter { (MenstrualVariantSelection.trackedDetection($0.tally) ?? -1) > best - MenstrualVariantSelection.tieDetection }
        return tied.min { lhs, rhs in
            if lhs.variant.changeCount != rhs.variant.changeCount { return lhs.variant.changeCount < rhs.variant.changeCount }
            let lhsRed = lhs.tally.redEventRate ?? .infinity
            let rhsRed = rhs.tally.redEventRate ?? .infinity
            if lhsRed != rhsRed { return lhsRed < rhsRed }
            return lhs.variant < rhs.variant
        }?.variant.tuning.handling
    }

    /// 确认种子上的采纳判定（两档各一组）：采纳预算（留出口径）+ 三条避孕约束。
    public static func confirmation(
        _ handling: MenstrualHandling, in grid: [Double: MenstrualRecordsGrid.Cells]
    ) -> [(share: Double, title: String, passed: Bool)] {
        var result: [(share: Double, title: String, passed: Bool)] = []
        for share in MenstrualVariant.healthRecordShares {
            guard let cell = cell(handling, share: share, in: grid) else {
                result.append((share, "这一档没有数", false))
                continue
            }
            for budget in MenstrualVariantSelection.budgets(cell.tally, control: cell.control, isHoldout: true) {
                result.append((share, budget.title, budget.passed))
            }
            let constraints = constraints(cell.tally, control: cell.control)
            for constraint in Constraint.allCases where constraint.isContraception {
                result.append((share, constraint.title, constraints[constraint] ?? false))
            }
        }
        return result
    }

    /// 采纳 ⇔ 选择种子上选中、确认种子上两档全过。
    public static func adopted(_ result: MenstrualRecordsGrid.Result) -> MenstrualHandling? {
        guard let handling = result.selected, !result.confirmation.isEmpty else { return nil }
        return confirmation(handling, in: result.confirmation).allSatisfy(\.passed) ? handling : nil
    }
}
