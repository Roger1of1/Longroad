import Foundation
import VitalsCore

/// widget 进程的文案语言（阶段 5 copy-en，裁定 R-P5-A3）：与 app 同一规则（`AppLanguage`），读扩展自己的 bundle。
/// 快照里的字（字幕、年龄行）由 app 按 app 的语言渲染；这里只管 widget 自己出的字（占位句、坡度词、按钮、旁白、Live Activity 说明）。
/// 两个 bundle 声明同一组本地化（`CFBundleLocalizations`），「按 app 设语言」对 app 与它的扩展是同一个选择。
enum WidgetLanguage {
    static let current: CopyLanguage = CopyLanguage.resolve(preferredLocalizations: Bundle.main.preferredLocalizations)
}
