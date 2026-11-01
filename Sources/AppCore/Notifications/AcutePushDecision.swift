import Foundation

/// `AcutePushPolicy.decide` 的结果。
public enum AcutePushDecision: Sendable, Equatable {
    /// 不推；`reason` 是 `AcutePushPolicy.Reason` 里的一个，只进日志与测试。
    case none(reason: String)
    /// 推这一条（之后还要过 `AcuteNotificationGate` 的日上限）。
    case deliver(NotificationRecord)
    /// No push: a later red night of a cluster that already had its push, which updates that push's landing card (decision 12,
    /// F3). Not subject to the daily cap, since nothing is sent.
    case updateCard(NotificationUpdate)
}
