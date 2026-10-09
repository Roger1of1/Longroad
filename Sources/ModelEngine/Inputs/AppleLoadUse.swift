import Foundation

/// 车道 I T33b（裁定 R-P7-I24，预注册见车道 I 计划 T33「T33b 执行口径」）：只戴 Apple Watch 时白天负荷（`AppleDailyRecord.daytimeLoad`，
/// 手表来源的活动能量）怎么用。只对 `nightSource == .appleWatch` 的档案有意义，WHOOP 档案不看它。
public enum AppleLoadUse: String, Sendable, Hashable, Codable, CaseIterable {
    /// L∅：不用（负荷只落库）。ModelEngine 2.18.0 及以前的 Apple 档案。
    case off
    /// L0：`FeatureRowBuilder` 把负荷填进 `aw-` 行的 strain 槽（TRAINING 标签、动作 D 的 P90 拿到它）；回归块仍是 T33a 的两列。
    case strainSlot
    /// L1：L0 + 回归块三列 [z(负荷_{t−1}), z(TST_t), bedtimeShift_t]；负荷列的 60 日窗没建立的夜取 0、该列 β 不折扣（`CovariateBuilder`）。
    case regressionColumn

    /// 负荷进不进行的 strain 槽。
    public var feedsStrainSlot: Bool { self != .off }

    /// Apple 档案的回归块有没有负荷列。
    public var addsRegressionColumn: Bool { self == .regressionColumn }
}
