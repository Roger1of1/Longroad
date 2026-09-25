import AppIntents

/// 三条 App Shortcut（规格 10.5「开始」表：快捷指令 / Siri / 操作按钮）。用户可在快捷指令里把它们与系统专注模式串成自动化。
///
/// 短语的源语言是英文（开发语言 en，阶段 5 copy-en），简体中文短语在 `App/AppShortcuts.xcstrings`（沿用阶段 3 的中文说法），
/// 短标题在 `Shared/Localizable.xcstrings`。
struct DualVitalsShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartReadingFocusIntent(),
            phrases: ["Start reading focus in \(.applicationName)", "Start reading with \(.applicationName)"],
            shortTitle: "Start Reading Focus",
            systemImageName: "book"
        )
        AppShortcut(
            intent: StartExerciseFocusIntent(),
            phrases: ["Start exercise focus in \(.applicationName)", "Start exercising with \(.applicationName)"],
            shortTitle: "Start Exercise Focus",
            systemImageName: "figure.run"
        )
        AppShortcut(
            intent: EndFocusIntent(),
            phrases: ["End focus in \(.applicationName)", "End \(.applicationName) focus"],
            shortTitle: "End Focus",
            systemImageName: "stop.circle"
        )
    }
}
