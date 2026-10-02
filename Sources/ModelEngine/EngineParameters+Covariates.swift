import Foundation

/// 规格 5.3 协变量里规格**没给数值**的常量（R-1-2）。规格给了数值的（60 日窗、28 日窗）在 Task 1 的
/// `EngineParameters.Covariates` 本体里，β 先验在 `EngineParameters.FeatureModel`；这里只补门槛与单位换算。
/// 全部按周期下标计数，不按日历日。
extension EngineParameters.Covariates {
    /// z 化窗内最少有效值数。
    // 裁定值，规格未给：与规格 5.6「前 14 个 SCORED 夜只累积；第 15 夜起用前 14 夜经验均值替换先验均值」对齐，
    // 第 15 夜起回归项可用；R-5-2 采纳。（2026-09-17）
    public static let zScoreMinimumCount: Int = 14

    /// 28 日中位入睡时刻窗内最少有效入睡时刻数。
    // 裁定值，规格未给：与 `zScoreMinimumCount` 同门槛，让三个回归项在同一夜同时可用；R-5-2 采纳。（2026-09-17）
    public static let bedtimeMedianMinimumCount: Int = 14

    /// 生产里只戴 Apple Watch 时白天负荷的用法（车道 I T33b，裁定 R-P7-I24）：第 36 节 AJ2 表判定之前是 L∅（不用，与 2.18.0 相同）。
    /// `UserProfileBuilder` 给 Apple 档案填它，`FeatureRowBuilder` 按它决定填不填 strain 槽。
    public static let appleLoadProduction: AppleLoadUse = .off

    /// 一天的秒数。入睡时刻表示为「本地日内秒数」时的模。单位换算，非裁定。
    public static let secondsPerDay: TimeInterval = 86_400

    /// 半天的秒数。跨午夜差值折到 [−halfDaySeconds, +halfDaySeconds]。单位换算，非裁定。
    public static let halfDaySeconds: TimeInterval = 43_200

    /// bedtimeShift 的单位换算：秒 → 小时。规格 5.3「bedtimeShift 单位为小时」。单位换算，非裁定。
    public static let secondsPerHour: TimeInterval = 3_600
}
