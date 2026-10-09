import Foundation

extension CopyLanguage {
    /// 语言的本地名（endonym）：设置 About 的 Language 一行显示当前语言（阶段 6 Task 7）。不随界面语言变——英文界面里也写「简体中文」，
    /// 中文界面里也写 English：认自己的语言靠它本来的写法。不走 String Catalog（不是要翻译的字），也不经 `Locale.localizedString`
    ///（各系统给的写法不一，如「中文（简体）」）。
    public var nativeName: String {
        switch self {
        case .en: "English"
        case .zhHans: "简体中文"
        }
    }
}
