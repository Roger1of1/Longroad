import AppIntents

/// 「开始运动专注」（规格 10.5 运动专注：只起计时，跑完由活动识别或 HealthKit 锻炼自动收尾，4 小时兜底）。
struct StartExerciseFocusIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start Exercise Focus"
    static let description = IntentDescription("Start your workout on your watch or WHOOP as usual. The session wraps up on its own when you finish.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: try await FocusIntentHandler.start(.exercise)))
    }
}
