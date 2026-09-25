import SwiftUI
import VitalsCore

/// 场景视图的文案语言（阶段 5 copy-en，裁定 R-P5-A3）：`SceneView` 的旁白按它读。app 与 widget 在根视图注入边界上决定的语言
///（`AppLanguage.current` / `WidgetLanguage.current`）；没注入时是英文（主语言）。
struct CopyLanguageKey: EnvironmentKey {
    static let defaultValue: CopyLanguage = .fallback
}
