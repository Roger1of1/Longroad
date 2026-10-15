import AppIntents

/// 三条 App Shortcut（规格 10.5「开始」表：快捷指令 / Siri / 操作按钮）。用户可在快捷指令里把它们与系统专注模式串成自动化。
///
/// 短语的源语言是英文（开发语言 en，阶段 5 copy-en），简体中文短语在 `App/AppShortcuts.xcstrings`（沿用阶段 3 的中文说法），
/// 短标题在 `Shared/Localizable.xcstrings`。
///
/// 锁定时（试用没开始、到期或撤销）两条「开始」由 `FocusIntentHandler.start` 抛 `FocusIntentError.locked`，Siri 说
/// 「打开 Longroad 解锁之后才能开始专注」，打开就是锁定叠层与付费墙（R-P5-B6、R-P6-9）；「结束」照常。不为锁定另加短语（阶段 6 Task 11）。
struct LongroadShortcuts: AppShortcutsProvider {
    /// 快捷指令 app 里本 app 瓷砖的颜色（阶段 6 Task 11）：系统只给一组固定色，取与 app 的墨与钢笔蓝（Field Notebook 的 `NotebookColor.ink`
    /// #262C38、`pen` #34498A，低饱和的深灰蓝；组件的墨线 `SceneTint` #3F4756 同一路）最接近的灰蓝。不用系统蓝（规格 10.8：色板外的颜色），
    /// 也不用珊瑚红（只在小人身上）。
    static var shortcutTileColor: ShortcutTileColor { .grayBlue }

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
