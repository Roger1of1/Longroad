import Foundation
import VitalsCore

/// 由会话状态与时刻合成 Live Activity 内容（规则见 `LiveActivityContent`）。
public enum LiveActivityContentBuilder {

    /// `cost` 只在结束后有意义（结束句，按 `language` 渲染——内容由 app 进程合成、widget 进程只照着显示）；空句按 nil。
    /// `upcomingWeather` 原样携带。
    public static func content(
        for state: FocusSessionState, at now: Date, cost: FocusCost?, upcomingWeather: [UpcomingWeather], language: CopyLanguage
    ) -> LiveActivityContent {
        let sentence: String? = cost
            .map { FocusCostCalculator.sentence(session: state, cost: $0, language: language) }
            .flatMap { $0.isEmpty ? nil : $0 }
        switch FocusSessionMachine.phase(of: state, at: now) {
        case .reading(let segment, let index):
            return LiveActivityContent(
                current: segment, next: following(index, in: state), staleDate: segment.end,
                posture: FocusConstants.Posture.reading, isEnded: false, costSentence: sentence,
                awaitingRating: false, upcomingWeather: upcomingWeather
            )
        case .walking(let segment, let index):
            return LiveActivityContent(
                current: segment, next: following(index, in: state), staleDate: segment.end,
                posture: FocusConstants.Posture.walking, isEnded: false, costSentence: sentence,
                awaitingRating: false, upcomingWeather: upcomingWeather
            )
        case .exercising:
            let segment = state.plannedSegments.first
            return LiveActivityContent(
                current: segment, next: nil, staleDate: segment?.end,
                posture: FocusConstants.Posture.running, isEnded: false, costSentence: sentence,
                awaitingRating: false, upcomingWeather: upcomingWeather
            )
        case .ended:
            return LiveActivityContent(
                current: nil, next: nil, staleDate: nil,
                posture: FocusConstants.Posture.standing, isEnded: true, costSentence: sentence,
                awaitingRating: state.selfRating == nil, upcomingWeather: upcomingWeather
            )
        }
    }

    private static func following(_ index: Int, in state: FocusSessionState) -> Segment? {
        let next = index + 1
        return next < state.plannedSegments.count ? state.plannedSegments[next] : nil
    }
}
