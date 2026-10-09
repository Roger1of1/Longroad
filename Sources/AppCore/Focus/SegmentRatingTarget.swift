import FocusSession
import Foundation

/// 走动段的一键自评落到哪个读段（阶段 6 裁定 R-P6-11 的数据契约；阶段 7 Task 8 先实现通知入口要用的部分，阶段 6 Task 10 接上
/// app 内自评条与 Live Activity 的按钮）。
///
/// 读段序号与 `ExperimentUnit.readingIndex` 同源（0 起、只数读段）：段表读走交替、首尾相接，走动段 k 紧跟读段 k，起点 = 读段 k 的终点。
/// 读段号错一位会把自评写进错的实验单元、事后无法区分，所以三个入口都只经这里解析，解析不出就丢弃（不猜）：
/// - 通知：走动提醒的 id 是 `focus.walk.<会话 UUID>.<k>`（`NotificationPlan`），序号 k 即读段序号；只认 `NotificationPlan` 原样生成的 id
///  （往返相同：小写 UUID、前导零、正号、多余的段都不认）。五个动作的 id 是 `notification.walk.rate.<1…5>`。
/// - Live Activity：由（会话号、刚结束读段的终点）经 `readingIndex(in:readingEnd:)` 解析（不改 `LiveActivityContent`）。
/// - app 内自评条：走动段的起点经同一个 `readingIndex(in:readingEnd:)`（`FocusPanelState`）。
public enum SegmentRatingTarget {

    /// 读段终点与预排读段终点的容差（Live Activity 的 intent 参数经日期编码往返，可能差到亚秒）。
    // 裁定值，规格未给：最短的走动段 1 分钟（`Rhythm` 的下限；实验与表节奏最短 5 分钟），两个读段终点至少隔 2 分钟，±1 s 不会把终点
    // 对到别的读段上（阶段 6 计划 Task 10 的契约值）。
    public static let readingEndTolerance: TimeInterval = 1

    /// 读段终点对上 `plannedSegments` 里第 k 个读段的终点（±1 s）→ k；否则 nil（走动段中间、会话外、差 2 s 都是 nil）。
    public static func readingIndex(in state: FocusSessionState, readingEnd: Date) -> Int? {
        let readings = state.plannedSegments.filter { $0.kind == .reading }
        return readings.firstIndex { abs($0.end.timeIntervalSince(readingEnd)) <= readingEndTolerance }
    }

    /// 走动提醒的 id → （会话号, 读段序号）；不是走动提醒（急性、周报）或格式不是 `NotificationPlan` 原样生成的为 nil。
    public static func walkPrompt(notificationID: String) -> (sessionID: UUID, readingIndex: Int)? {
        let prefix = AppCoreConstants.Notification.walkIDPrefix
        guard notificationID.hasPrefix(prefix) else { return nil }
        let rest = notificationID.dropFirst(prefix.count)
        guard let dot = rest.lastIndex(of: "."),
              let sessionID = UUID(uuidString: String(rest[..<dot])),
              let index = Int(rest[rest.index(after: dot)...]), index >= 0,
              // 往返相同才认：`Int` 收 "+3"、"03"，`UUID` 收小写——都不是 `NotificationPlan` 生成的形状。
              NotificationPlan.id(sessionID: sessionID, index: index) == notificationID else { return nil }
        return (sessionID, index)
    }

    /// 自评动作的 id：`notification.walk.rate.<1…5>`。
    public static func actionID(for rating: SelfRating) -> String {
        AppCoreConstants.Notification.walkRateActionIDPrefix + String(rating.rawValue)
    }

    /// 动作 id → 自评；不是自评动作（「有用 / 无关」、点开通知本身）为 nil。只认 `actionID(for:)` 原样生成的形状。
    public static func rating(fromActionID actionID: String) -> SelfRating? {
        let prefix = AppCoreConstants.Notification.walkRateActionIDPrefix
        guard actionID.hasPrefix(prefix), let value = Int(actionID.dropFirst(prefix.count)),
              let rating = SelfRating(rawValue: value), Self.actionID(for: rating) == actionID else { return nil }
        return rating
    }
}
