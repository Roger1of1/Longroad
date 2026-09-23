import AppIntents

/// 「开始读书专注」（规格 10.5）。`LiveActivityIntent`：从快捷指令、Siri、操作按钮在后台开会话时也能请求 Live Activity。
struct StartReadingFocusIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "开始读书专注"
    static let description = IntentDescription("坐着读，到点起身走几分钟，循环到你结束或满三小时。节奏按今晨的坡度。")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: try await FocusIntentHandler.start(.reading)))
    }
}
