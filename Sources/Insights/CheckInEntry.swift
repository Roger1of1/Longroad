import Foundation

/// 打卡从哪里来。
public enum CheckInEntry: String, Sendable, Codable, CaseIterable {
    case app
    case widget
    case notification
    case liveActivity
}
