import AppIntents
import Foundation

/// 会话结束后的一次点击自评（规格 10.5「自评」）：Live Activity 收尾状态上的五个小人各带一个。
///
/// 与 `ToggleFocusIntent` 同一做法：`LiveActivityIntent` 在主 app 进程执行（自评要写事件与会话行），源文件编进两个 target，
/// 执行体只在 app target 编译（`LONGROAD_APP`）。**一次性控件**：ActivityKit `end` 之后内容不能再变（Task 12 裁定），
/// 点过之后按钮仍在，状态机以首击为准、之后的点击忽略（`FocusSessionMachine` 的 `.rate`）。
/// app 内的结束弹层不经这个 intent（`SceneScreenModel.rate` → `FocusPort.rateSession`, naming the sheet's session），两条路落到会话服务同一个 `rate`（首击为准）。
///
/// The button names its session, as `RateSegmentIntent` does: a finished card stays up for 15 minutes, and a session started and
/// ended in those minutes is the current one by the time the old card is tapped. The service writes the rating only to the named
/// session (`FocusIntentExecution.rate`).
struct RateFocusIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Rate Focus Session"
    static let description = IntentDescription("A one-time rating after a session, from dragging to full of energy.")
    static let isDiscoverable = false

    /// The session (`FocusActivityAttributes.sessionID`'s `uuidString`). Optional so that a button archived by a build without
    /// this parameter still decodes after an update; such a tap names no session and is dropped rather than written to whatever
    /// session is current (the app offers the rating again while the 15 minutes last, `SessionEndSummary.pending`).
    @Parameter(title: "Session")
    var sessionID: String?

    /// 1…5（`FocusConstants.ratingRange`）；范围外的值在执行时丢弃。
    @Parameter(title: "Rating")
    var rating: Int

    init() {}

    init(sessionID: UUID, rating: Int) {
        self.sessionID = sessionID.uuidString
        self.rating = rating
    }

    func perform() async throws -> some IntentResult {
        #if LONGROAD_APP
        await FocusIntentHandler.rate(rating, sessionID: sessionID)
        #endif
        return .result()
    }
}
