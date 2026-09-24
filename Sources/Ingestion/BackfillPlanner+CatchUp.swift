import Foundation

extension BackfillPlanner {

    // MARK: - 解锁补齐（阶段 5 B 线，裁定 R-P5-B7）

    /// 补齐窗口在库里最新周期开始之前多拉的一段：锁定开始时那个进行中周期（库里停在 `end == nil`）要拉到它闭合后的版本，
    /// 它的主睡眠与白天的小睡也要在窗口里。48 h 与编排器的日常回看（`SettlementCoordinator.lookbackWindow`）同一个量。
    public static let catchUpLookback: TimeInterval = 48 * 3_600
    /// 补齐窗口最长多少天：90 天回填深度 + 3 天（锁定整 90 天时锁定开始那个周期与它之前 48 小时的睡眠）。页数上限不变：周期、recovery
    /// 各 4 页（100 条）盖得住 93 天；睡眠 8 页（200 条）在每天一觉加三天一次小睡时约 124 条。
    public static let catchUpMaxDays = windowDays + 3

    /// 解锁补齐的窗口起点：`min(now − 90 d, floor)`，但不早于 `now − 93 d`。`floor` = 库里最新周期开始 − 48 h（`catchUpFloor`）；
    /// nil 时就是近 90 天。锁定超过 90 天时起点是 now − 93 d，更早的缺口交给引擎的缺口与占位行。
    public static func catchUpWindowStart(floor: Date?, now: Date) -> Date {
        let standard = window(endingAt: now).lowerBound
        let earliest = now.addingTimeInterval(-Double(catchUpMaxDays) * 86_400)
        guard let floor else { return standard }
        return max(earliest, min(standard, floor))
    }
}
