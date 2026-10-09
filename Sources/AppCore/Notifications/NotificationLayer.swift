import Foundation

/// 通知来自哪一层检测器（规格 7.1–7.4）：急性确认层推送；长期层与行为层只进周报。PPV 收紧与 readiness 都按层。
public enum NotificationLayer: String, Sendable, Codable, CaseIterable {
    case acute
    case longTerm
    case behavior
}
