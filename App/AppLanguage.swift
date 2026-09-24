import Foundation
import VitalsCore

/// app 进程的文案语言（阶段 5 copy-en，裁定 R-P5-A3）：进程里只在这里读一次 bundle 的首选本地化，之后作为参数一路传给
/// 服务与纯函数（场景快照、通知、会话句、方法页、快捷指令回话），SwiftUI 侧经 `EnvironmentValues.copyLanguage` 注入根视图。
///
/// `Bundle.main.preferredLocalizations` = 本 bundle 的本地化（en、zh-Hans，由 `Shared/Localizable.xcstrings` 等编出的 `.lproj`
/// 与 `CFBundleLocalizations` 声明）与用户语言偏好（含「设置 → DualVitals → 语言」）的交集；认不出按英文。换语言时系统会结束
/// app 进程，下次启动重新读。widget 扩展按同一规则读自己的 bundle（`WidgetLanguage`）。
enum AppLanguage {
    static let current: CopyLanguage = CopyLanguage.resolve(preferredLocalizations: Bundle.main.preferredLocalizations)
}
