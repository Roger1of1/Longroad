import Foundation
import ModelEngine

/// 计划 Task 12 的预注册选择与采纳判定（V 表，调参种子上选、留出种子上确认；裁定 R-P7-M8）。规则原文见计划 Task 12「预注册选择」与第 6.2 节；
/// 本类型是它的可执行形式，按未取整的点估计比（R-P7-C5 的口径）。
///
/// **选择**（只在 `MenstrualVariant.candidates` 四格里选）：目标 = 有记录女性的感染检出率最大；约束 =
/// (1) 全人群红色事件 ≤ max(3.00, 现行)（owner 的预算：基线本身超了就 ≤ 基线）；(2) 有记录女性的红色 ≤ 男性红色；(3) 无意义推送 ≤ 6.0；
/// (4) 全人群感染检出 ≥ 现行（点估计）；(5) 激素避孕组 LUTEAL 精确率 ≥ 0.9（没打任何 LUTEAL 时无定义，算过）。
/// 平局：与可行格最高的检出相差 < 0.5 个百分点为并列，依次取改动更少（`changeCount`，计划「平局取 stratifiedR0」）、全人群红色更低、网格序更小。
///
/// **采纳**（owner 给本任务的预算，两组种子各自对现行）：红色 ≤ max(3.00 / 3.15, 现行)；感染检出 ≥ 现行 − 1 个百分点；推送 ≤ 6.0；
/// 长期 ≤ 2；DLM 失效用户 0。调参种子上还要选择的全部约束成立（就是选中它的那些）。
public enum MenstrualVariantSelection {

    public enum Constraint: String, Sendable, CaseIterable {
        case populationRed
        case trackedRedNotAboveMale
        case pushes
        case populationDetection
        case hormonalLutealPrecision

        public var title: String {
            switch self {
            case .populationRed: "全人群红色 ≤ max(3.00, 现行)"
            case .trackedRedNotAboveMale: "有记录女性红色 ≤ 男性"
            case .pushes: "推送 ≤ 6.0"
            case .populationDetection: "全人群检出 ≥ 现行"
            case .hormonalLutealPrecision: "激素避孕组 LUTEAL 精确率 ≥ 0.9"
            }
        }
    }

    public static let redBudget = 3.0
    public static let holdoutRedBudget = 3.15
    public static let pushBudget = 6.0
    public static let longTermBudget = 2.0
    public static let hormonalPrecisionFloor = 0.9
    /// 并列的检出差（0.5 个百分点，计划第 6.2 节）。
    public static let tieDetection = 0.005
    /// owner 给本任务的检出容差：≥ 现行 − 1 个百分点（两组种子）。
    public static let detectionTolerance = 0.01

    /// 预注册约束逐条成不成立。
    public static func constraints(_ tally: MenstrualVariantTally, control: MenstrualVariantTally) -> [Constraint: Bool] {
        var result: [Constraint: Bool] = [:]
        let redLimit = max(redBudget, control.redEventRate ?? redBudget)
        result[.populationRed] = tally.redEventRate.map { $0 <= redLimit } ?? false
        if let tracked = tally.redEventRate(.femaleTracked), let male = tally.redEventRate(.male) {
            result[.trackedRedNotAboveMale] = tracked <= male
        } else {
            result[.trackedRedNotAboveMale] = false
        }
        result[.pushes] = tally.pushRate.map { $0 <= pushBudget } ?? false
        if let mine = tally.detection, let reference = control.detection {
            result[.populationDetection] = mine >= reference
        } else {
            result[.populationDetection] = false
        }
        result[.hormonalLutealPrecision] = tally.lutealLabels(.femaleHormonal).precision.map { $0 >= hormonalPrecisionFloor } ?? true
        return result
    }

    /// 有记录女性的感染检出率（目标）。
    public static func trackedDetection(_ tally: MenstrualVariantTally) -> Double? {
        let counts = tally.detection(.femaleTracked)
        return counts.total > 0 ? Double(counts.detected) / Double(counts.total) : nil
    }

    /// 预注册选出的格；没有可行格为 nil（不采纳）。`ignoring`：只给审查材料用——去掉某些约束之后会选谁（默认空 = 预注册原文）。
    public static func select(
        _ cells: [(variant: MenstrualVariant, tally: MenstrualVariantTally)], control: MenstrualVariantTally,
        ignoring: Set<Constraint> = []
    ) -> MenstrualVariant? {
        let feasible = cells.filter { cell in
            constraints(cell.tally, control: control).filter { !ignoring.contains($0.key) }.values.allSatisfy { $0 }
        }
        guard let best = feasible.compactMap({ trackedDetection($0.tally) }).max() else { return nil }
        let tied = feasible.filter { (trackedDetection($0.tally) ?? -1) > best - tieDetection }
        return tied.min { lhs, rhs in
            if lhs.variant.changeCount != rhs.variant.changeCount { return lhs.variant.changeCount < rhs.variant.changeCount }
            let lhsRed = lhs.tally.redEventRate ?? .infinity
            let rhsRed = rhs.tally.redEventRate ?? .infinity
            if lhsRed != rhsRed { return lhsRed < rhsRed }
            return lhs.variant < rhs.variant
        }?.variant
    }

    /// 采纳预算（一组种子）逐条成不成立：红色、检出、推送、长期、失效用户。
    public static func budgets(
        _ tally: MenstrualVariantTally, control: MenstrualVariantTally, isHoldout: Bool
    ) -> [(title: String, passed: Bool)] {
        let redLimit = max(isHoldout ? holdoutRedBudget : redBudget, control.redEventRate ?? redBudget)
        var result: [(String, Bool)] = []
        result.append(("红色 ≤ \(ReplayReport.fixed(redLimit))", tally.redEventRate.map { $0 <= redLimit } ?? false))
        if let mine = tally.detection, let reference = control.detection {
            result.append(("检出 ≥ 现行 − 1 个百分点", mine >= reference - detectionTolerance))
        } else {
            result.append(("检出 ≥ 现行 − 1 个百分点", false))
        }
        result.append(("推送 ≤ 6.0", tally.pushRate.map { $0 <= pushBudget } ?? false))
        result.append(("长期 ≤ 2", tally.longTermRate.map { $0 <= longTermBudget } ?? false))
        result.append(("DLM 失效用户 0", tally.numericallyBrokenUsers == 0))
        return result
    }
}
