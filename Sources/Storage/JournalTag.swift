import Foundation
import SwiftData

/// WHOOP 数据导出里的 journal 条目。可选、事后导入。
///
/// WHOOP API v2 没有 journal 端点，但 app 内的 Data Export 里有
/// `journal_entries.csv`。这是唯一能把"酒精夜"与"疾病夜"真正分开的数据。
@Model
public final class JournalTag {
    public var cycleStart: Date = Date(timeIntervalSince1970: 0)
    public var cycleEnd: Date = Date(timeIntervalSince1970: 0)
    /// 问题原文，如 "Have any alcoholic drinks?"
    public var question: String = ""
    public var answeredYes: Bool = false
    public var notes: String = ""

    public init(
        cycleStart: Date = Date(timeIntervalSince1970: 0),
        cycleEnd: Date = Date(timeIntervalSince1970: 0),
        question: String = "", answeredYes: Bool = false, notes: String = ""
    ) {
        self.cycleStart = cycleStart
        self.cycleEnd = cycleEnd
        self.question = question
        self.answeredYes = answeredYes
        self.notes = notes
    }
}
