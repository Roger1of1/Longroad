import AppIntents

/// 「结束专注」（规格 10.5）：结束当前会话，说一次成本句。自评留给 Live Activity 的收尾状态与下次打开 app 的弹层（15 分钟保留期内）。
struct EndFocusIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "结束专注"
    static let description = IntentDescription("结束当前的读书或运动专注。")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: try await FocusIntentHandler.end()))
    }
}
