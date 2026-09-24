import Foundation

/// 中心化回归的一列（阶段 4 计划 Task 9「模型」）。列的**先后**就是零方差 / 共线丢弃的确定性顺序：处理列紧跟截距，
/// 与协变量共线时丢的是协变量。
enum DesignColumn: Hashable, Sendable {
    /// 截距（从不丢弃）。
    case intercept
    /// 处理列 A − p（单元级：W_k − p_w 或 I_k − p_i；远端日级：当日各单元该列的均值）。
    case treatment(ExperimentFactor)
    /// (W − p_w)(I − p_i)：只在两个因子都随机时非 0。
    case interaction
    /// k = 0（此时走动列为 0，W 的系数只由 k ≥ 1 识别）。
    case isFirst
    /// 上一单元的处理列值（carryover，规格 9.2 A_{k−1}）。
    case carry(ExperimentFactor)
    /// ȳprev：前一个有结局的日的均值 − 当日之前全部结局的均值。
    case previousOutcome
    /// 坡度档编码 Go 0 … Recover 3（`ExperimentConstants.Analysis.tierCode`）。
    case tier
    /// 会话当地日是否休息日（替代规格的「星期几」）。
    case restDay
    /// 远端：当晨 d（缺失取 0）。
    case morningDeviation
    /// 调节变量本身（0 / 1），为精度入模。
    case moderator(AnalysisModerator)
    /// 处理列 × 调节变量。
    case treatmentByModerator(ExperimentFactor, AnalysisModerator)

    /// 列名（进 `OutcomeAnalysis.droppedColumns`）。
    var name: String {
        switch self {
        case .intercept: "intercept"
        case .treatment(let factor): factor.rawValue
        case .interaction: "interaction"
        case .isFirst: "isFirst"
        case .carry(.walkLength): "carryWalk"
        case .carry(.readingInterval): "carryInterval"
        case .previousOutcome: "previousOutcome"
        case .tier: "tier"
        case .restDay: "restDay"
        case .morningDeviation: "morningDeviation"
        case .moderator(let moderator): "moderator:" + moderator.rawValue
        case .treatmentByModerator(let factor, let moderator): factor.rawValue + "×" + moderator.rawValue
        }
    }
}
