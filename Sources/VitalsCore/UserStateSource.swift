import Foundation

/// 用户状态标签从哪来（阶段 7 Task 15）：app 里一键标的，或导入的 journal 里「生病」答了是（`JournalQuestion.sick`）。
public enum UserStateSource: String, Sendable, Hashable, Codable, CaseIterable {
    case userTag
    case importedJournal
}
