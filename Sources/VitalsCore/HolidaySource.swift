import Foundation

/// 假日表一个区域一年的官方出处（阶段 4 Task 3：逐条抄录官方原文，不凭记忆）。
public struct HolidaySource: Sendable, Equatable, Codable {
    /// 出处标题，如「国务院办公厅关于 2026 年部分节假日安排的通知（国办发明电〔2025〕7号）」。
    public let title: String
    public let url: String
    /// 取得日期，`"yyyy-MM-dd"`。
    public let retrievedOn: String

    public init(title: String, url: String, retrievedOn: String) {
        self.title = title
        self.url = url
        self.retrievedOn = retrievedOn
    }
}
