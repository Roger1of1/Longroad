import Foundation
import SceneEngine
import VitalsCore

/// 走动节奏表上「today」的那一档（设置 Scene & focus 一行的「Walk rhythm · today · 40 + 5 min」与走动节奏页上铅笔圈住的那一档；
/// 样稿 unlock-settings-methods 的 `p-set`、`p-rhy`）：今天画面的坡对应的状态档（规格 10.5 节奏表按今晨坡度分四格）。纯函数，只 import 纯包。
///
/// - 只认今天的、坡面不是虚线的画：虚线时（状态档缺失、临时结算、陈旧，规格 10.6 线稿态）坡画成 Steady 的平地只是占位，不是今天的档；
///   快照不是今天（当地日）生成的也不认。
/// - 锁定时没有「today」：锁定首页只画线稿，画上的坡不是今天的（R-P5-B6）。
/// - 坡与档一一对应（`SlopeTier(tier:)` 的反向：since 2 December 2026 (D-UI-24) downhill = Go, flat = Steady, uphill = Care, very steep
///   = Recover）。
public enum WalkRhythmToday {

    /// 今天的档；不认（没有快照、虚线、不是今天、锁定）为 nil。`slope` 与 `isDashed` 取快照的 `base.slopeTier`、`base.sketch` 是否含
    /// `dashedGround`，`generatedAt` 取快照的生成时刻。
    public static func tier(
        slope: SlopeTier?,
        isDashed: Bool,
        generatedAt: Date?,
        isLocked: Bool,
        now: Date,
        calendar: Calendar
    ) -> StatusTier? {
        guard !isLocked, !isDashed, let slope, let generatedAt else { return nil }
        guard calendar.isDate(generatedAt, inSameDayAs: now) else { return nil }
        return statusTier(for: slope)
    }

    /// 坡对应的状态档（`SlopeTier(tier:)` 的反向）。
    public static func statusTier(for slope: SlopeTier) -> StatusTier {
        switch slope {
        case .go: .go
        case .steady: .steady
        case .care: .care
        case .recover: .recover
        }
    }
}
