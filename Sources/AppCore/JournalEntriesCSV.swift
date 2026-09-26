import Foundation
import Storage
import VitalsCore

/// WHOOP 数据导出里 `journal_entries.csv` 的解析（规格 11.7：设置页的可选入口，事后标签；阶段 3 只做入口 + 解析）。纯函数。
///
/// **列头未经实机核实**：用的是规格 11.7 记下的社区常见列头（Cycle start time / Cycle end time / Cycle timezone /
/// Question text / Answered yes / Notes），`docs/field-validation.md` 第 7 项核实后只改 `Column` 与时间格式。
///
/// - CSV 按 RFC 4180：双引号包裹的字段可含逗号、换行，`""` 是一个引号；表头按列名找位置，不假设列序，多出的列忽略。
/// - 时间：`yyyy-MM-dd HH:mm:ss`（可带 `T`、可带小数秒）为 `Cycle timezone` 那一列的当地时间，时区写作
///   `UTC±HH:MM` / `±HH:MM` / `UTC` / `Z`；时间本身带偏移（ISO 8601）时以它为准。解不开的行计入 `skippedMalformed`。
/// - `Cycle end time` 为空（进行中的周期）→ 结束时刻按开始时刻记：库里合并按 (cycleStart, question) 为键，结束时刻只是附带信息，
///   不为它编一个 24 小时。
/// - 是否作答：`true` / `yes` / `1` 为是，`false` / `no` / `0` 为否（不区分大小写），其它为坏行。
public enum JournalEntriesCSV {

    public enum Column {
        public static let cycleStart = "Cycle start time"
        public static let cycleEnd = "Cycle end time"
        public static let timezone = "Cycle timezone"
        public static let question = "Question text"
        public static let answeredYes = "Answered yes"
        public static let notes = "Notes"
        /// 必需列（Notes 可缺）。
        public static let required = [cycleStart, cycleEnd, timezone, question, answeredYes]
    }

    public static func parse(_ text: String) throws -> JournalImportParse {
        let rows = records(text).filter { !($0.count == 1 && $0[0].trimmingCharacters(in: .whitespaces).isEmpty) }
        guard let header = rows.first else { throw JournalCSVError.empty }
        let names = header.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\u{FEFF}", with: "") }
        var index: [String: Int] = [:]
        for (position, name) in names.enumerated() where index[name] == nil {
            index[name] = position
        }
        let missing = Column.required.filter { index[$0] == nil }
        guard missing.isEmpty else { throw JournalCSVError.missingColumns(missing) }

        var tags: [ExportEnvelope.JournalTag] = []
        var unmapped = 0
        var malformed = 0
        for row in rows.dropFirst() {
            func field(_ column: String) -> String {
                guard let position = index[column], position < row.count else { return "" }
                return row[position].trimmingCharacters(in: .whitespacesAndNewlines)
            }
            let question = field(Column.question)
            guard JournalQuestion.classify(question) != nil else {
                unmapped += 1
                continue
            }
            let offset = timezoneOffset(field(Column.timezone))
            guard let start = date(field(Column.cycleStart), offset: offset),
                  let answered = boolean(field(Column.answeredYes)) else {
                malformed += 1
                continue
            }
            let endText = field(Column.cycleEnd)
            let end: Date
            if endText.isEmpty {
                end = start
            } else if let parsed = date(endText, offset: offset) {
                end = parsed
            } else {
                malformed += 1
                continue
            }
            tags.append(ExportEnvelope.JournalTag(
                cycleStart: start, cycleEnd: end, question: question, answeredYes: answered, notes: field(Column.notes)
            ))
        }
        return JournalImportParse(tags: tags, skippedUnmapped: unmapped, skippedMalformed: malformed)
    }

    // MARK: - CSV

    /// RFC 4180 记录切分：引号内的逗号与换行属于字段；`\r\n` 与 `\n` 都算行尾。
    static func records(_ text: String) -> [[String]] {
        var records: [[String]] = []
        var record: [String] = []
        var field = ""
        var inQuotes = false
        var iterator = Array(text.unicodeScalars).makeIterator()
        var pending: Unicode.Scalar?
        func nextScalar() -> Unicode.Scalar? {
            if let scalar = pending {
                pending = nil
                return scalar
            }
            return iterator.next()
        }
        while let scalar = nextScalar() {
            if inQuotes {
                if scalar == "\"" {
                    if let following = nextScalar() {
                        if following == "\"" {
                            field.unicodeScalars.append("\"")
                        } else {
                            inQuotes = false
                            pending = following
                        }
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.unicodeScalars.append(scalar)
                }
                continue
            }
            switch scalar {
            case "\"":
                inQuotes = true
            case ",":
                record.append(field)
                field = ""
            case "\r":
                continue
            case "\n":
                record.append(field)
                records.append(record)
                record = []
                field = ""
            default:
                field.unicodeScalars.append(scalar)
            }
        }
        if !field.isEmpty || !record.isEmpty {
            record.append(field)
            records.append(record)
        }
        return records
    }

    // MARK: - 字段

    /// `UTC±HH:MM` / `±HH:MM` / `±HHMM` / `UTC` / `Z` → 秒；空或解不开 → nil（此时时间必须自带偏移）。
    static func timezoneOffset(_ text: String) -> TimeInterval? {
        var value = text.uppercased().replacingOccurrences(of: " ", with: "")
        if value.hasPrefix("UTC") { value.removeFirst(3) } else if value.hasPrefix("GMT") { value.removeFirst(3) }
        if value.isEmpty || value == "Z" { return text.isEmpty ? nil : 0 }
        guard let sign = value.first, sign == "+" || sign == "-" else { return nil }
        let digits = value.dropFirst().replacingOccurrences(of: ":", with: "")
        guard digits.allSatisfy(\.isNumber), digits.count == 2 || digits.count == 4,
              let hours = Int(digits.prefix(2)) else { return nil }
        let minutes = digits.count == 4 ? Int(digits.suffix(2)) ?? 0 : 0
        guard hours <= 14, minutes < 60 else { return nil }
        let seconds = TimeInterval(hours * 3_600 + minutes * 60)
        return sign == "-" ? -seconds : seconds
    }

    /// 当地时间 + 偏移 → 绝对时刻；时间自带偏移（`…Z`、`…+08:00`）时以它为准。
    static func date(_ text: String, offset: TimeInterval?) -> Date? {
        guard text.count >= 19 else { return nil }
        let normalized = text.replacingOccurrences(of: "T", with: " ")
        let head = normalized.prefix(19)
        let parts = head.split(whereSeparator: { $0 == "-" || $0 == " " || $0 == ":" })
        guard parts.count == 6 else { return nil }
        let numbers = parts.compactMap { Int($0) }
        guard numbers.count == 6 else { return nil }
        var tail = String(normalized.dropFirst(19))
        if tail.hasPrefix(".") {
            tail = String(tail.drop(while: { $0 == "." || $0.isNumber }))
        }
        let resolvedOffset: TimeInterval
        if tail.isEmpty {
            guard let offset else { return nil }
            resolvedOffset = offset
        } else if let embedded = timezoneOffset(tail) {
            resolvedOffset = embedded
        } else {
            return nil
        }
        guard let zone = TimeZone(secondsFromGMT: Int(resolvedOffset)) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let components = DateComponents(
            year: numbers[0], month: numbers[1], day: numbers[2], hour: numbers[3], minute: numbers[4], second: numbers[5]
        )
        guard components.isValidDate(in: calendar) else { return nil }
        return calendar.date(from: components)
    }

    static func boolean(_ text: String) -> Bool? {
        switch text.lowercased() {
        case "true", "yes", "1": true
        case "false", "no", "0": false
        default: nil
        }
    }
}
