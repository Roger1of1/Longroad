import Foundation

/// 规格 5.7 WHOOP 硬件更换（阶段 4 Task 4，ModelEngine 2.5.0）：检测器回看窗的下界。
///
/// 设备之间的系统偏差是一个阶跃。滞后稳健基线（标准窗 t−21…t−7、黄体期分层窗 t−49…t−7、皮温 60 日趋势）与 SWC 带
///（28 行建立 / 重算窗、7 日均值、Kiviniemi 10 日窗）若把更换前后的夜混在一起，会把阶跃读成连续多夜的偏离——
/// R2 与 CUSUM 连报约 3 周、SWC 带「低于 / 高于」数周。所以这两处的合格夜一律只取最近一个更换行 c 及之后的夜：
/// 下标 < c 的夜对它们不可用。代价与冷启动同理：更换后约 17 夜（7 夜滞后 + 10 个合格夜）滞后基线不可用、急性层静默，
/// SWC 带要等 c 之后凑满 14 个合格夜才重新建立。
///
/// 下界纯由 `rows[0...t]` 算出、**不进快照**，「增量 = 全量」的构造性保证不变：从 t 往回找 `hardwareChanged` 的行，
/// 第一个找到的（最晚的）就是 c；只找到调用方会读到的最远下标为止——更早的更换不影响任何一个会被读到的夜。
///
/// Public since 8 November 2026 (engines review E10) so that Insights' bands (`BandCalculator`) use this rule instead of a copy.
public enum HardwareChangeFloor {

    /// `rows[max(0, t − lookback)...t]` 里最晚的 `hardwareChanged` 行的下标；没有、或 t 越界时 0（等于不设下界）。
    /// `lookback` 是调用方从 t 往回会读到的最远距离（`RobustBaseline.hardwareChangeLookbackDays`、
    /// `SWCBand.hardwareChangeLookbackDays`）。
    public static func index(rows: [FeatureRow], at t: Int, lookback: Int) -> Int {
        latest(rows: rows, at: t, lookback: lookback) ?? 0
    }

    /// 同上，没有时 nil。
    private static func latest(rows: [FeatureRow], at t: Int, lookback: Int) -> Int? {
        guard rows.indices.contains(t) else { return nil }
        let lowest = max(0, t - lookback)
        var s = t
        while s >= lowest {
            if rows[s].hardwareChanged {
                return s
            }
            s -= 1
        }
        return nil
    }
}
