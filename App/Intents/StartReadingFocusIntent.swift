import AppIntents

/// 「开始读书专注」（规格 10.5）。`LiveActivityIntent`：从快捷指令、Siri、操作按钮在后台开会话时也能请求 Live Activity。
struct StartReadingFocusIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start Reading Focus"
    static let description = IntentDescription(
        "Read seated, then get up and walk for a few minutes when it's time. Repeats until you end it or three hours pass. The rhythm follows this morning's slope."
    )

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: try await FocusIntentHandler.start(.reading)))
    }
}
