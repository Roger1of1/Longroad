import Foundation

/// 打卡时段（R-P7-40）：早（< 12:00）、午、晚；同时段后写覆盖前写（事件全留）。
public enum CheckInSlot: String, Sendable, Codable, CaseIterable {
    case morning
    case afternoon
    case evening
}
