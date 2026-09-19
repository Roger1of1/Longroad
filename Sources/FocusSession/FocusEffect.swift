import Foundation

/// `FocusSessionMachine.reduce` 产出的副作用描述：全是值，由 Task 12 的 `FocusSessionService` 执行。
public enum FocusEffect: Sendable, Equatable, Codable, Hashable {
    /// 按走动段起点预约「起身走走」本地通知（时间敏感级别；≤ `notificationCap` 条）。
    case scheduleWalkNotifications(at: [Date])
    /// 取消本会话尚未发出的走动通知。
    case cancelWalkNotifications
    /// 请求或更新 Live Activity 内容（无活动则 start，有则 update；收尾内容带 `isEnded`）。
    case presentLiveActivity(LiveActivityContent)
    /// 收尾状态保留到 `after`（结束 + 15 min）后撤下 Live Activity。
    case dismissLiveActivity(after: Date)
    /// 会话已结束：拉 `[start, until)` 的心率桶算 `FocusCostCalculator.cost`，再回喂 `FocusEvent.costComputed`
    ///（拉取失败也要回喂——用空桶得到覆盖 0 的成本，Live Activity 才能收尾）。
    case computeCost(until: Date)
    /// 落一条事件（kind `focusSession` / `selfRating`，计划「事件种类新增」）。
    case recordEvent(FocusLogEntry)
    /// reload 组件。
    case reloadWidget(FocusReloadReason)
}
