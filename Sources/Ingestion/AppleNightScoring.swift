import Foundation
import VitalsCore

/// Apple 夜的打分态与校准夜（阶段 7 车道 I，裁定 R-P7-I15）：保留 WHOOP 的结算节奏（PENDING 等、14:00 截止出临时结算）与冷启动计数。
public enum AppleNightScoring {

    /// 每个来源起点（第一条 Apple 夜）与每次换表之后的前这么多个打分夜标为校准中（`userCalibrating`）：噪声 ×4、不进检测器。
    /// 裁定值：与回放实验室里 WHOOP 的校准夜同数（R-P7-I15）；T33 可按预注册改（校准清单第 80 条）。
    public static let calibratingNights = 4

    /// - 手表还没同步到起床之后（`isSyncedAfterWake == false`）→ `PENDING_SCORE`：结算等，14:00 截止出临时结算（同 WHOOP）。
    /// - 已同步、睡眠 RHR 有值 → `SCORED`。
    /// - 已同步、睡眠 RHR 没有（主睡眠区间心率桶不够）→ `UNSCORABLE`。
    /// 主睡眠 ≥ 3 小时由 `SleepSessionBuilder` 保证（不够的夜根本不是一夜）。
    public static func recoveryState(_ night: AppleNightRecord) -> ScoreState {
        guard night.isSyncedAfterWake else { return .pendingScore }
        return night.sleepRHR != nil ? .scored : .unscorable
    }

    /// 睡眠分期本身在同步完之后就算数（WHOOP 的 sleep 与 recovery 也各自打分）：已同步 → `SCORED`，否则 `PENDING_SCORE`。
    public static func sleepState(_ night: AppleNightRecord) -> ScoreState {
        night.isSyncedAfterWake ? .scored : .pendingScore
    }
}
