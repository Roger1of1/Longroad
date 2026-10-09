import Foundation

/// 专注快捷指令失败时给 Siri / 快捷指令的一句话（`CustomLocalizedStringResourceConvertible`）。
enum FocusIntentError: Error, CustomLocalizedStringResourceConvertible {
    /// 组合根建不起来（App Group 缺失之类），或删除全部数据还没做完。
    case appUnavailable
    /// 权益锁定（试用没开始、到期或撤销，R-P5-B6）：开始类回话指向 app（打开就是锁定叠层与付费墙，R-P6-9）。阶段 6 收口跟进：
    /// 原先锁定也说「现在打不开」，对锁定的人是误导。
    case locked

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .appUnavailable: "Longroad can't open right now. Open the app once first."
        case .locked: "Open Longroad to unlock focus sessions."
        }
    }
}
