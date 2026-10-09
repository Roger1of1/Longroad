import Foundation

/// 规格 5.3 的当日协变量，加上规格 5.1 行为特征用的工作日二值项与女性用户的月经周期相位。
/// 由 `CovariateBuilder.regressors(rows:at:profile:)` 产出，`FeatureFilter`（Task 6）消费。
/// 不是引擎状态，不需要 `Codable`。
///
/// 阶段 7 Task 14（裁定 R-P7-23，缺陷 9）：三列逐列给值与经验矩。统计量已建立时某一列当夜缺了（前一白天是占位行、当夜 TST 缺、
/// 当夜入睡时刻缺），`FeatureFilter` 对这一列做高斯边缘化——F 取该列的经验均值、观测方差加 Var(x_j)·(a_j² + R_jj)——
/// 观测照常入滤波，不再像 2.11.0 那样整条丢掉 HRV / 睡眠 RHR 的观测。统计量未建立（冷启动前约 14 夜）时与 2.11.0 相同：
/// 三个数组为空、有回归块的特征当夜不入滤波（规格 5.6「只累积」，R-6-1）。
public struct Regressors: Sendable, Equatable {
    /// 列：`[z(strain_{t−1}), z(TST_t), bedtimeShift_t]`（R-5-1）。统计量已建立时恒为三列，当夜缺的那一列为 nil；
    /// 未建立时为空（2.11.0 的「整体 nil」）。不用 0 填缺失项。
    public let values: [Double?]
    /// 每列的经验均值：z 化的两列为 0（历史窗按自己的均值与样本 SD 化过）；入睡偏移为近 28 夜入睡时刻相对当夜 28 日环形中位的
    /// 偏移（小时，折到 ±12）的均值——正是当夜 bedtimeShift 的那个参照分布。未建立时为空。
    public let columnMeans: [Double]
    /// 每列的经验方差：z 化的两列为 1；入睡偏移为同一批偏移的样本方差（小时²，分母 n − 1）。未建立时为空。
    public let columnVariances: [Double]
    /// 三列的历史统计量都已建立：strain 与 TST 的 60 日窗各 ≥ 14 个有效值且样本 SD > 0，28 日窗 ≥ 14 个入睡时刻（R-5-2）。
    public let isEstablished: Bool
    /// 工作日 1 / 非工作日 0，总能算出。周一至周五 = 1；这是回归的二值项，不是规格 5.2 的 WEEKEND 标签。
    public let indicator: Double
    /// 月经周期相位（弧度，[0, 2π)）。`profile.sex == .female` 时非 nil（R-5-3）：有 `MenstrualAnchor` 时来自锚点
    ///（锚点没覆盖到的夜为 nil），否则 `menstrualCycleLengthDays` 为有限正数时按 dayIndex 占位。
    public let phase: Double?
    /// 当夜回归 β **不折扣**的列（车道 I T33b，裁定 R-P7-I24）：Apple 档案 L1 的负荷列在它的 60 日窗没建立的夜取 0 且算已知（不边缘化），
    /// 该列 β 当夜不折扣——对观测没有贡献、方差不长，停在先验。其余情形（WHOOP、Apple 两列、负荷列已建立）恒为空。与回归块是否建立无关。
    public let frozenColumns: [Int]

    public init(
        values: [Double?], columnMeans: [Double], columnVariances: [Double], isEstablished: Bool,
        indicator: Double, phase: Double?, frozenColumns: [Int] = []
    ) {
        self.values = values
        self.columnMeans = columnMeans
        self.columnVariances = columnVariances
        self.isEstablished = isEstablished
        self.indicator = indicator
        self.phase = phase
        self.frozenColumns = frozenColumns
    }

    /// 2.11.0 以前的形状（`values: [Double]?`）：非 nil = 各列齐全、统计量已建立（没有缺列，经验矩用不上，取 z 化列的 0 / 1 占位）；
    /// nil = 未建立（有回归块的特征当夜不入滤波）。给直接构造协变量的测试与调用方用；`CovariateBuilder` 不走这里。
    public init(values: [Double]?, indicator: Double, phase: Double?) {
        if let values {
            self.init(
                values: values.map { Optional($0) }, columnMeans: Array(repeating: 0, count: values.count),
                columnVariances: Array(repeating: 1, count: values.count), isEstablished: true,
                indicator: indicator, phase: phase
            )
        } else {
            self.init(values: [], columnMeans: [], columnVariances: [], isEstablished: false, indicator: indicator, phase: phase)
        }
    }

    /// 三列齐全且已建立时的值；未建立或缺列为 nil——即 2.11.0 的 `values`（当夜有回归块的特征按全模型更新的条件）。
    public var completeValues: [Double]? {
        guard isEstablished else { return nil }
        let present = values.compactMap { $0 }
        return present.count == values.count ? present : nil
    }

    /// 已建立时当夜缺的列的下标（升序）；未建立为空（那时不是边缘化，而是整条不入滤波）。
    public var missingColumns: [Int] {
        guard isEstablished else { return [] }
        return values.indices.filter { values[$0] == nil }
    }

    /// 当夜要做边缘化：统计量已建立且至少缺一列。
    public var isMarginalized: Bool {
        !missingColumns.isEmpty
    }
}
