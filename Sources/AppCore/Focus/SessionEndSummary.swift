import FocusSession
import Foundation
import VitalsCore

/// 会话结束的弹层内容（规格 10.5「结束时的一句话」与「自评」）：结束句（一次性出现，不留在画面上）与是否请求一到五自评。纯值。
public struct SessionEndSummary: Sendable, Equatable, Identifiable {
    public let sessionID: UUID
    /// `FocusCostCalculator.sentence`（按组合根给的语言渲染）: how long the session was; empty for one of under a minute.
    public let sentence: String
    /// 自评开着（设置）且这场还没评过。
    public let asksForRating: Bool

    public var id: UUID { sessionID }

    public init(sessionID: UUID, sentence: String, asksForRating: Bool) {
        self.sessionID = sessionID
        self.sentence = sentence
        self.asksForRating = asksForRating
    }

    /// 本人在 app 里点结束之后。结束句按 `language`（阶段 5 copy-en）。
    public static func make(
        state: FocusSessionState, cost: FocusCost, selfRatingEnabled: Bool, language: CopyLanguage
    ) -> SessionEndSummary {
        SessionEndSummary(
            sessionID: state.id,
            sentence: FocusCostCalculator.sentence(session: state, cost: cost, language: language),
            asksForRating: selfRatingEnabled && state.selfRating == nil
        )
    }

    /// 打开 app 时补弹：会话在别处结束（组件按钮、快捷指令、兜底、运动自动收尾）、成本已算出、还没自评、自评开着、
    /// 结束在收尾保留期内（规格 10.5「收尾状态保留 15 分钟」，与 Live Activity 同一个窗）、本人没有关掉过这一场的弹层
    ///（`dismissed`：`RatingPromptMemory` 跨重启的记忆）。其余 nil。
    public static func pending(
        state: FocusSessionState?, at date: Date, selfRatingEnabled: Bool, dismissed: Set<UUID> = [], language: CopyLanguage
    ) -> SessionEndSummary? {
        guard selfRatingEnabled, let state, let end = state.end, let cost = state.cost, state.selfRating == nil,
              !dismissed.contains(state.id) else { return nil }
        let elapsed = date.timeIntervalSince(end)
        guard elapsed >= 0, elapsed < FocusConstants.endStateRetention else { return nil }
        return make(state: state, cost: cost, selfRatingEnabled: selfRatingEnabled, language: language)
    }
}
