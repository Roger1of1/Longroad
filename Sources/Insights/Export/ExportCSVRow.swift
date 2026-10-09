import Foundation

/// 导出 CSV 的一行（存储单位；缺值为 nil）。
public struct ExportCSVRow: Sendable, Equatable, Codable {
    public let day: LocalDay
    public let values: [MetricID: Double?]

    public init(day: LocalDay, values: [MetricID: Double?]) {
        self.day = day
        self.values = values
    }
}
