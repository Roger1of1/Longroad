import Foundation

/// 导出的 CSV 文本（计划 Task 24「每日一行、每指标一列、缺失为空」）。纯函数、确定性：
///
/// - 表头 `date,<指标 rawValue>…`，列顺序 = `MetricID` 的声明顺序（只含这份导出的指标）；
/// - 日期写 `YYYY-MM-DD`；值按存储单位（HRV 为 ms、入睡为当地钟面分钟），四舍五入到 4 位小数、去掉末尾的 0（`ReportNumber`，与区域设置
///   无关；HRV 在序列里经 ln 往返，50 ms 会成 49.99999999999999，4 位足够任何指标的精度）；缺值写空格子，不填补；行尾 `\n`（RFC 4180 允许 LF）。
public enum ExportCSV {

    public static func text(rows: [ExportCSVRow], metrics: [MetricID]) -> String {
        let ordered = MetricID.allCases.filter(metrics.contains)
        var lines = [([InsightsConstants.Export.csvDateColumn] + ordered.map(\.rawValue)).joined(separator: ",")]
        for row in rows {
            let cells = ordered.map { metric -> String in
                guard let value = row.values[metric] ?? nil, value.isFinite else { return "" }
                return number(value)
            }
            lines.append(([date(row.day)] + cells).joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// 一个值：4 位小数、去掉末尾的 0 与小数点。
    public static func number(_ value: Double) -> String {
        var text = ReportNumber.text(value, fractionDigits: InsightsConstants.Export.csvFractionDigits)
        guard text.contains(".") else { return text }
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text == "-0" ? "0" : text
    }

    /// `YYYY-MM-DD`。
    public static func date(_ day: LocalDay) -> String {
        let month = day.month < 10 ? "0\(day.month)" : "\(day.month)"
        let dayOfMonth = day.day < 10 ? "0\(day.day)" : "\(day.day)"
        return "\(day.year)-\(month)-\(dayOfMonth)"
    }
}
