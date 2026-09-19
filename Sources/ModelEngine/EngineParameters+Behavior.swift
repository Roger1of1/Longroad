import Foundation

/// 规格 7.3 行为层里规格**没给数值**的常量（R-1-2）。规格给了数值的在 Task 1 的 `EngineParameters.Behavior` 本体里
/// （`minimumWeeks`、`probabilityThreshold`、`stepsPracticalThreshold`、`sleepMidpointSDPracticalThreshold`、
/// `suppressionAfterRedDays`）。本文件的五个值全部由 R-13-1 / R-13-2（计划「起草期裁定」）采纳，不是本任务临时决定。
extension EngineParameters.Behavior {
    /// 斜率检验最多用最近几周；更早的周丢弃。
    // R-13-1 采纳：规格 7.3 只给「≥4 周」下限。8 周与长期层累计窗（`LongTerm.cumulativeWindowDays` = 56 天）等长，
    // 且 8 周最多跨 3 个月，月份哑变量不会吃光残差自由度。（2026-09-18）
    public static let windowWeeks: Int = 8

    /// 一周至少几个有效天才算一个周统计量，不足的周丢弃。
    // R-13-2 追认：与规格 7.2 长期层「周有效样本 ≥4」同一门槛，直接引用 `LongTerm.minimumWeeklySamples`，
    // 不抄第二份常量。（2026-09-18）
    public static let minimumDaysPerWeek: Int = EngineParameters.LongTerm.minimumWeeklySamples

    /// 加月份哑变量后残差自由度 n − p 的下限；达不到则不加月份项。
    // R-13-1 采纳「残差自由度 ≥ 2」：df = 1 时 t₁ 要 t > 6.31 才到 0.95，4 周跨月的窗口永远不响；
    // df = 0 是精确插值。（2026-09-18）
    public static let minimumResidualDegreesOfFreedom: Int = 2

    /// 睡眠中点折返的锚点：当地 03:00 的日内秒数。中点相对它折到 [−12h, +12h]，不连续点落在 15:00。
    // R-13-2 追认：典型睡眠中点 02:00–05:00；夜班用户（中点 ≈ 15:00）记入方法页，阶段 3 推迟项。（2026-09-18）
    public static let midpointAnchorSecondsOfDay: TimeInterval = 3 * 3_600

    /// 周归属用起床日（`sleepEnd`）做日历锚点的特征；其余特征用 `cycleStart − 12h` 的当地日
    /// （`FeatureRow.nightAnchorDate(calendar:)`，R-1-13）。
    // R-1-1 规则 4「白天特征（steps、standHours、walkingSpeed、vo2Max）用 sleepEnd 的当地日历日」。（2026-09-18）
    public static let daytimeFeatureKeys: Set<FeatureKey> = [.steps, .standHours, .walkingSpeed, .vo2Max]
}
