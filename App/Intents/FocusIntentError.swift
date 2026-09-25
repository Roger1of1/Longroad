import Foundation

/// 专注快捷指令失败时给 Siri / 快捷指令的一句话（`CustomLocalizedStringResourceConvertible`）。
enum FocusIntentError: Error, CustomLocalizedStringResourceConvertible {
    /// 组合根建不起来（App Group 缺失之类）。
    case appUnavailable

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .appUnavailable: "DualVitals can't open right now. Open the app once first."
        }
    }
}
