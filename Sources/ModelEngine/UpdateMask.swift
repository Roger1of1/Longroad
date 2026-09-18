/// 一步更新允许改动的状态分量（规格 5.2 的标签 → 模型影响）。
public enum UpdateMask: Sendable, Equatable, Codable {
    /// 全部分量正常更新。
    case all
    /// TRAINING 与 CUSUM 冻结：水平固定在先验均值，只更新回归块 β（R-3-3：n、S 也不变）。
    case regressionOnly
    /// TRAVEL：跳过更新，后验 = 折扣后的先验（R-3-6：与缺失同形）。
    case none
}
