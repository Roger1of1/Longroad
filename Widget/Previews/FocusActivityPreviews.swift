#if DEBUG
import FocusSession
import Foundation
import SwiftUI
import WidgetKit

// Live Activity 与灵动岛的 #Preview：读段、走动段（五个分段自评按钮）、运动、收尾等自评。

private enum PreviewContents {
    static let now = Date()
    static let reading = Segment(kind: .reading, start: now.addingTimeInterval(-600), end: now.addingTimeInterval(1_800))
    static let walking = Segment(kind: .walking, start: now.addingTimeInterval(1_800), end: now.addingTimeInterval(2_100))
    static let upcoming = [UpcomingWeather(at: now.addingTimeInterval(5_400), weather: "rain")]

    static let inReading = LiveActivityContent(
        current: reading, next: walking, staleDate: reading.end, posture: FocusConstants.Posture.reading,
        isEnded: false, costSentence: nil, awaitingRating: false, upcomingWeather: upcoming
    )
    static let inWalk = LiveActivityContent(
        current: walking, next: nil, staleDate: walking.end, posture: FocusConstants.Posture.walking,
        isEnded: false, costSentence: nil, awaitingRating: false, upcomingWeather: upcoming
    )
    static let exercising = LiveActivityContent(
        current: Segment(kind: .exercising, start: now.addingTimeInterval(-900), end: now.addingTimeInterval(13_500)), next: nil,
        staleDate: nil, posture: FocusConstants.Posture.running,
        isEnded: false, costSentence: nil, awaitingRating: false, upcomingWeather: []
    )
    static let ended = LiveActivityContent(
        current: nil, next: nil, staleDate: nil, posture: FocusConstants.Posture.standing,
        isEnded: true, costSentence: "Sat 95 min, HR a bit high, fast drop after walks", awaitingRating: true, upcomingWeather: []
    )
}

#Preview("锁屏", as: .content, using: FocusActivityAttributes(sessionID: UUID())) {
    FocusLiveActivity()
} contentStates: {
    PreviewContents.inReading
    PreviewContents.inWalk
    PreviewContents.exercising
    PreviewContents.ended
}

#Preview("灵动岛展开", as: .dynamicIsland(.expanded), using: FocusActivityAttributes(sessionID: UUID())) {
    FocusLiveActivity()
} contentStates: {
    PreviewContents.inReading
    PreviewContents.inWalk
    PreviewContents.ended
}

#Preview("灵动岛紧凑", as: .dynamicIsland(.compact), using: FocusActivityAttributes(sessionID: UUID())) {
    FocusLiveActivity()
} contentStates: {
    PreviewContents.inReading
    PreviewContents.exercising
    PreviewContents.ended
}

#Preview("灵动岛最小", as: .dynamicIsland(.minimal), using: FocusActivityAttributes(sessionID: UUID())) {
    FocusLiveActivity()
} contentStates: {
    PreviewContents.inReading
}
#endif
