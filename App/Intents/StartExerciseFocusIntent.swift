import AppIntents

/// 「开始运动专注」（规格 10.5 运动专注：只起计时，跑完由活动识别或 HealthKit 锻炼自动收尾，4 小时兜底）。
struct StartExerciseFocusIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start Exercise Focus"
    // The description is static App Intents metadata, so it follows the compile-time variant directly (`BuildVariant`): the public
    // build (no LONGROAD_WHOOP) names only the watch.
    #if LONGROAD_WHOOP
    static let description = IntentDescription("Start your workout on your watch or WHOOP as usual. The session wraps up on its own when you finish.")
    #else
    static let description = IntentDescription("Start your workout on your watch as usual. The session wraps up on its own when you finish.")
    #endif

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: try await FocusIntentHandler.start(.exercise)))
    }
}
