import AppIntents

/// 「开始运动专注」（规格 10.5 运动专注：只起计时，跑完由活动识别或 HealthKit 锻炼自动收尾，4 小时兜底）。
struct StartExerciseFocusIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "开始运动专注"
    static let description = IntentDescription("在手表或 WHOOP 上照常开始运动；运动结束后自动收尾。")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: try await FocusIntentHandler.start(.exercise)))
    }
}
