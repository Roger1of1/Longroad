import FocusSession
import Foundation
import VitalsCore

/// 快捷指令开始 / 结束专注后给 Siri / 快捷指令的一句话（规格 10.5：结束时说一次成本句）。语言中立：`text(_:)` 按语言渲染
///（阶段 5 copy-en；语言由 app 在边界上决定）。
public enum FocusIntentReply: Sendable, Equatable {
    case started(FocusKind)
    /// 已在专注中，不开第二场。
    case alreadyActive
    /// 结束了：`cost` 渲染成本句（`FocusCostCalculator.sentence`，可能为空——运动会话、心率覆盖不足时只说坐了多久）。
    case ended(cost: FocusCost)
    /// 没有进行中的会话。
    case noSession

    public func text(_ language: CopyLanguage) -> String {
        switch self {
        case .started(let kind): (kind == .reading ? Self.startedReading : Self.startedExercise).text(language)
        case .alreadyActive: Self.alreadyActiveCopy.text(language)
        case .ended(let cost):
            Self.ended(sentence: FocusCostCalculator.sentence(cost, language: language), language: language)
        case .noSession: Self.noSessionCopy.text(language)
        }
    }

    /// 「专注结束」，有成本句时接在后面。
    static func ended(sentence: String, language: CopyLanguage) -> String {
        sentence.isEmpty ? endedCopy.text(language) : endedWithSentence.text(language, ["sentence": sentence])
    }

    static let startedReading = LocalizedCopy(en: "Reading focus started", zhHans: "开始读书专注")
    static let startedExercise = LocalizedCopy(en: "Exercise focus started", zhHans: "开始运动专注")
    static let alreadyActiveCopy = LocalizedCopy(en: "A focus session is already running", zhHans: "已经在专注中")
    static let endedCopy = LocalizedCopy(en: "Focus ended", zhHans: "专注结束")
    static let endedWithSentence = LocalizedCopy(en: "Focus ended. {sentence}", zhHans: "专注结束。{sentence}")
    static let noSessionCopy = LocalizedCopy(en: "No focus session is running", zhHans: "现在没有在专注")

    /// 全部（目录测试核对两种语言齐全、占位符配对、禁用词）。
    public static let catalog: [CopyEntry] = [
        CopyEntry("intentReply.startedReading", startedReading),
        CopyEntry("intentReply.startedExercise", startedExercise),
        CopyEntry("intentReply.alreadyActive", alreadyActiveCopy),
        CopyEntry("intentReply.ended", endedCopy),
        CopyEntry("intentReply.endedWithSentence", endedWithSentence),
        CopyEntry("intentReply.noSession", noSessionCopy),
    ]
}
