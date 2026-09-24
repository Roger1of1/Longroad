import Foundation

/// GitHub 风格的 Markdown 表格。单元格里的 `|` 与换行会被转义 / 换成空格，免得一个原因文本把整张表撑坏。
struct MarkdownTable {
    let header: [String]
    private(set) var rows: [[String]] = []

    init(_ header: [String]) {
        self.header = header
    }

    /// 追加一行；少于表头的列补空，多出的列截掉。
    mutating func append(_ cells: [String]) {
        var normalized = Array(cells.prefix(header.count))
        while normalized.count < header.count { normalized.append("") }
        rows.append(normalized)
    }

    var isEmpty: Bool { rows.isEmpty }

    func render() -> String {
        var lines: [String] = []
        lines.append(line(header))
        lines.append("|" + header.map { _ in " --- |" }.joined())
        for row in rows {
            lines.append(line(row))
        }
        return lines.joined(separator: "\n")
    }

    private func line(_ cells: [String]) -> String {
        "| " + cells.map(Self.escape).joined(separator: " | ") + " |"
    }

    static func escape(_ cell: String) -> String {
        cell.replacingOccurrences(of: "|", with: "\\|")
            .replacingOccurrences(of: "\n", with: " ")
    }
}
