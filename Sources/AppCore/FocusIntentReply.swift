import FocusSession
import Foundation

/// 快捷指令开始 / 结束专注后给 Siri / 快捷指令的一句话（规格 10.5：结束时说一次成本句）。
public enum FocusIntentReply: Sendable, Equatable {
    case started(FocusKind)
    /// 已在专注中，不开第二场。
    case alreadyActive
    /// `sentence`：`FocusCostCalculator.sentence`，可能为空（运动会话、心率覆盖不足时只说坐了多久）。
    case ended(sentence: String)
    /// 没有进行中的会话。
    case noSession

    public var text: String {
        switch self {
        case .started(let kind): kind == .reading ? "开始读书专注" : "开始运动专注"
        case .alreadyActive: "已经在专注中"
        case .ended(let sentence): sentence.isEmpty ? "专注结束" : "专注结束。\(sentence)"
        case .noSession: "现在没有在专注"
        }
    }
}
