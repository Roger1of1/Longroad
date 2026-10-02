import Foundation

/// 长期层 8 周累计变化 Δ̂ 的推断方法（阶段 7 Task 17，计划 T17「规则」与「执行口径」，裁定 R-P7-H9）。
///
/// - `dlmPosterior`（C0，现行）：趋势块斜率的 DLM 后验（`LongTermChangeTest.evaluate(state:spec:…)`）。
/// - `hacOLS`（C1）：56 天调整后序列（`AdjustedResidualSeries`）对日下标做 OLS，Newey–West（Bartlett，L = min(7, ⌊n/4⌋)，按日历间隔）
///   的斜率方差 × n/(n − 2)，自由度 n − 2（`HACSlope`）。
/// - `ar1GLS`（C2）：同一序列的 Prais–Winsten AR(1) GLS，φ̂ 取 OLS 残差日历相邻对的相关（不收缩），拟合一次（`AR1GLSSlope`）。
///
/// 三种方法之后的判定相同：Δ̂ = 56·b̂，区间不含 0 且 |Δ̂| 过幅度门（`LongTermChangeTest`）。
public enum LongTermInferenceMethod: String, Sendable, Hashable, Codable, CaseIterable {
    case dlmPosterior
    case hacOLS
    case ar1GLS
}

/// 长期层发现的种类（阶段 7 Task 17）：8 周累计变化（现行）或同比（近 56 天对去年同期，`YearOverYear`）。
public enum LongTermFindingKind: String, Sendable, Hashable, Codable {
    case eightWeek
    case yearOverYear
}

/// 长期层推断的设置：方法 × 同比开关。生产 = 现行（`dlmPosterior`、不做同比），与 2.16.0 逐位相同；别的值只给回放实验室的 AC 表与测试。
/// 同一条快照逐日推进时必须始终传同一份（增量 = 全量只在同一设置下成立；推断本身不进快照，换设置不留状态）。
public struct LongTermInferenceSettings: Sendable, Hashable, Comparable {
    public let method: LongTermInferenceMethod
    /// 满 52 周后每 4 周加一次同比（计划 T17「同比」）。执行口径：只在选中 C1 或 C2 之后另判（R-P7-H9）。
    public let yearOverYear: Bool

    public init(method: LongTermInferenceMethod, yearOverYear: Bool = false) {
        self.method = method
        self.yearOverYear = yearOverYear
    }

    /// 生产：现行 DLM 后验，不做同比。
    public static let production = LongTermInferenceSettings(method: .dlmPosterior)

    /// AC 表的三个候选（C0 现行、C1 HAC、C2 AR(1) GLS）；实验室里 C1、C2 连同比一起跑（同比的发现另数，不进 (i)–(iv)）。
    public static let candidates: [LongTermInferenceSettings] = [
        .production,
        LongTermInferenceSettings(method: .hacOLS, yearOverYear: true),
        LongTermInferenceSettings(method: .ar1GLS, yearOverYear: true),
    ]

    /// 表里的名字（C0 / C1 / C2）。
    public var label: String {
        switch method {
        case .dlmPosterior: "C0 现行（DLM 后验）"
        case .hacOLS: "C1 HAC OLS"
        case .ar1GLS: "C2 AR(1) GLS"
        }
    }

    /// 改动次序（平局取改动更少的，计划 T17 执行口径）：C0 < C1 < C2，同方法时不做同比在前。
    public static func < (lhs: LongTermInferenceSettings, rhs: LongTermInferenceSettings) -> Bool {
        let order = LongTermInferenceMethod.allCases
        let left = order.firstIndex(of: lhs.method) ?? 0
        let right = order.firstIndex(of: rhs.method) ?? 0
        if left != right { return left < right }
        return !lhs.yearOverYear && rhs.yearOverYear
    }
}
