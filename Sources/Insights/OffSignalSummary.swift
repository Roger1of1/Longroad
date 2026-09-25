import Foundation

/// 「有点不对劲」（B3；T21）。likely ⇔ 红事件期（与急性推送同一件事，不变式）。
public struct OffSignalSummary: Sendable, Equatable, Codable {
    public let grade: OffSignalGrade
    public let channelsOutOfRange: [OffSignalChannel]
    public let consecutiveNights: Int
    /// 只列测到或记下的。
    public let everydayReasons: [EverydayReason]
    /// 没有可指名者时给常见日常原因的通用句。
    public let showsGenericReasons: Bool
    public let userMarkedUnwell: Bool
    /// likely ⇔ 红事件期（不变式）。
    public let alignedWithAlert: Bool

    public init(
        grade: OffSignalGrade, channelsOutOfRange: [OffSignalChannel], consecutiveNights: Int, everydayReasons: [EverydayReason],
        showsGenericReasons: Bool, userMarkedUnwell: Bool, alignedWithAlert: Bool
    ) {
        self.grade = grade
        self.channelsOutOfRange = channelsOutOfRange
        self.consecutiveNights = consecutiveNights
        self.everydayReasons = everydayReasons
        self.showsGenericReasons = showsGenericReasons
        self.userMarkedUnwell = userMarkedUnwell
        self.alignedWithAlert = alignedWithAlert
    }

    /// 什么也没有的一天。
    public static let none = OffSignalSummary(
        grade: .none, channelsOutOfRange: [], consecutiveNights: 0, everydayReasons: [], showsGenericReasons: false,
        userMarkedUnwell: false, alignedWithAlert: true
    )
}
