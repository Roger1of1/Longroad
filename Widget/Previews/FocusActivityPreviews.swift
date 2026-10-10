#if DEBUG
import FocusSession
import Foundation
import SwiftUI
import WidgetKit

// Live Activity 与灵动岛的 #Preview（样稿 focus-and-feeling p9、p10）：读段（云在前头）、走动段（云在前头 + 五个分段自评小人）、
// 运动（雨在前头）、收尾等评分（两行成本句 + 五个评分小人）、收尾成本句未到（问一句）。浅色、深色在画布的外观切换里看；灵动岛永远是黑底。
// 走动段带天气、收尾两行成本句是最高的两种：锁屏与灵动岛展开态都由系统封顶 160 pt，在默认字号与 xLarge 下看小人行没被截掉。

private enum PreviewContents {
    static let now = Date()
    static let reading = Segment(kind: .reading, start: now.addingTimeInterval(-600), end: now.addingTimeInterval(1_800))
    static let walking = Segment(kind: .walking, start: now.addingTimeInterval(1_800), end: now.addingTimeInterval(2_100))
    static let clouds = [UpcomingWeather(at: now.addingTimeInterval(5_400), weather: "cloudy")]
    static let rain = [UpcomingWeather(at: now.addingTimeInterval(5_400), weather: "rain")]

    static let inReading = LiveActivityContent(
        current: reading, next: walking, staleDate: reading.end, posture: FocusConstants.Posture.reading,
        isEnded: false, costSentence: nil, awaitingRating: false, upcomingWeather: clouds
    )
    static let inWalk = LiveActivityContent(
        current: walking, next: nil, staleDate: walking.end, posture: FocusConstants.Posture.walking,
        isEnded: false, costSentence: nil, awaitingRating: false, upcomingWeather: clouds
    )
    static let exercising = LiveActivityContent(
        current: Segment(kind: .exercising, start: now.addingTimeInterval(-900), end: now.addingTimeInterval(13_500)), next: nil,
        staleDate: nil, posture: FocusConstants.Posture.running,
        isEnded: false, costSentence: nil, awaitingRating: false, upcomingWeather: rain
    )
    static let ended = LiveActivityContent(
        current: nil, next: nil, staleDate: nil, posture: FocusConstants.Posture.standing,
        isEnded: true, costSentence: "Sat 95 min, HR a bit high, fast drop after walks", awaitingRating: true, upcomingWeather: []
    )
    static let endedWithoutSentence = LiveActivityContent(
        current: nil, next: nil, staleDate: nil, posture: FocusConstants.Posture.standing,
        isEnded: true, costSentence: nil, awaitingRating: true, upcomingWeather: []
    )
}

#Preview("锁屏", as: .content, using: FocusActivityAttributes(sessionID: UUID())) {
    FocusLiveActivity()
} contentStates: {
    PreviewContents.inReading
    PreviewContents.inWalk
    PreviewContents.exercising
    PreviewContents.ended
    PreviewContents.endedWithoutSentence
}

#Preview("灵动岛展开", as: .dynamicIsland(.expanded), using: FocusActivityAttributes(sessionID: UUID())) {
    FocusLiveActivity()
} contentStates: {
    PreviewContents.inReading
    PreviewContents.inWalk
    PreviewContents.exercising
    PreviewContents.ended
    PreviewContents.endedWithoutSentence
}

#Preview("灵动岛紧凑", as: .dynamicIsland(.compact), using: FocusActivityAttributes(sessionID: UUID())) {
    FocusLiveActivity()
} contentStates: {
    PreviewContents.inReading
    PreviewContents.inWalk
    PreviewContents.exercising
    PreviewContents.ended
}

#Preview("灵动岛最小", as: .dynamicIsland(.minimal), using: FocusActivityAttributes(sessionID: UUID())) {
    FocusLiveActivity()
} contentStates: {
    PreviewContents.inReading
    PreviewContents.exercising
}
#endif
