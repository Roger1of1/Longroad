import AppIntents

/// 三条 App Shortcut（规格 10.5「开始」表：快捷指令 / Siri / 操作按钮）。用户可在快捷指令里把它们与系统专注模式串成自动化。
struct DualVitalsShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartReadingFocusIntent(),
            phrases: ["用\(.applicationName)开始读书专注", "\(.applicationName)开始读书"],
            shortTitle: "开始读书专注",
            systemImageName: "book"
        )
        AppShortcut(
            intent: StartExerciseFocusIntent(),
            phrases: ["用\(.applicationName)开始运动专注", "\(.applicationName)开始运动"],
            shortTitle: "开始运动专注",
            systemImageName: "figure.run"
        )
        AppShortcut(
            intent: EndFocusIntent(),
            phrases: ["用\(.applicationName)结束专注", "\(.applicationName)结束专注"],
            shortTitle: "结束专注",
            systemImageName: "stop.circle"
        )
    }
}
