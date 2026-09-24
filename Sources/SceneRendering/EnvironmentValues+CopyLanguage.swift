import SwiftUI
import VitalsCore

extension EnvironmentValues {
    /// 文案语言（`CopyLanguageKey`）：`.environment(\.copyLanguage, …)` 在 app / widget 的根视图注入一次。
    public var copyLanguage: CopyLanguage {
        get { self[CopyLanguageKey.self] }
        set { self[CopyLanguageKey.self] = newValue }
    }
}
