import FocusSession
import Foundation

/// 走动段的一键自评落到哪个读段（阶段 6 裁定 R-P6-11 的数据契约；阶段 7 Task 8 先实现通知入口要用的部分，视图等 UI 阶段接）。
///
/// 读段序号与 `ExperimentUnit.readingIndex` 同源（0 起、只数读段）：段表读走交替，走动段 k 紧跟读段 k。
/// - 通知：走动提醒的 id 是 `focus.walk.<会话 UUID>.<k>`（`NotificationPlan`），序号 k 即读段序号；五个动作的 id 是
///   `notification.walk.rate.<1…5>`。
/// - Live Activity：由（会话号、刚结束读段的终点）经 `readingIndex(in:readingEnd:)` 解析（不改 `LiveActivityContent`）。
public enum SegmentRatingTarget {

    /// 读段终点与预排读段终点的容差（Live Activity 的 intent 参数经日期编码往返，可能差到亚秒）。
    // 裁定值，规格未给：最短的走动段 5 分钟，±1 s 不会把终点对到别的读段上（阶段 6 计划 Task 10 的契约值）。
    public static let readingEndTolerance: TimeInterval = 1

    /// 读段终点对上 `plannedSegments` 里第 k 个读段的终点（±1 s）→ k；否则 nil。
    public static func readingIndex(in state: FocusSessionState, readingEnd: Date) -> Int? {
        let readings = state.plannedSegments.filter { $0.kind == .reading }
        return readings.firstIndex { abs($0.end.timeIntervalSince(readingEnd)) <= readingEndTolerance }
    }

    /// 走动提醒的 id → （会话号, 读段序号）；不是走动提醒（急性、周报）或格式坏了为 nil。
    public static func walkPrompt(notificationID: String) -> (sessionID: UUID, readingIndex: Int)? {
        let prefix = AppCoreConstants.Notification.walkIDPrefix
        guard notificationID.hasPrefix(prefix) else { return nil }
        let rest = notificationID.dropFirst(prefix.count)
        guard let dot = rest.lastIndex(of: "."),
              let sessionID = UUID(uuidString: String(rest[..<dot])),
              let index = Int(rest[rest.index(after: dot)...]), index >= 0 else { return nil }
        return (sessionID, index)
    }

    /// 自评动作的 id：`notification.walk.rate.<1…5>`。
    public static func actionID(for rating: SelfRating) -> String {
        AppCoreConstants.Notification.walkRateActionIDPrefix + String(rating.rawValue)
    }

    /// 动作 id → 自评；不是自评动作（「有用 / 无关」、点开通知本身）为 nil。
    public static func rating(fromActionID actionID: String) -> SelfRating? {
        let prefix = AppCoreConstants.Notification.walkRateActionIDPrefix
        guard actionID.hasPrefix(prefix), let value = Int(actionID.dropFirst(prefix.count)) else { return nil }
        return SelfRating(rawValue: value)
    }
}
