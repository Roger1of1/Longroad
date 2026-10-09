import FocusSession
import Foundation
import SceneEngine
import SceneRendering
import Testing
import VitalsCore
@testable import WidgetCore

/// Live Activity 此刻画什么：`isStale` 时自己换到下一段，不需要 app 醒来（规格 10.5）。
@Suite("Live Activity 的呈现")
struct FocusActivityPresentationTests {

    private static let start = Fixture.at(hour: 10)
    private static let reading = Segment(kind: .reading, start: start, end: Fixture.minutes(40, after: start))
    private static let walking = Segment(kind: .walking, start: Fixture.minutes(40, after: start), end: Fixture.minutes(45, after: start))
    private static let nextReading = Segment(kind: .reading, start: Fixture.minutes(45, after: start), end: Fixture.minutes(85, after: start))

    private static func content(
        current: Segment?, next: Segment?, posture: String = FocusConstants.Posture.reading,
        isEnded: Bool = false, sentence: String? = nil, awaitingRating: Bool = false, upcoming: [UpcomingWeather] = []
    ) -> LiveActivityContent {
        LiveActivityContent(
            current: current, next: next, staleDate: current?.end, posture: posture, isEnded: isEnded,
            costSentence: sentence, awaitingRating: awaitingRating, upcomingWeather: upcoming
        )
    }

    @Test("读段：坐着读书，整段倒计时")
    func readingCountsDown() throws {
        let presentation = FocusActivityPresentation(content: Self.content(current: Self.reading, next: Self.walking), isStale: false)
        #expect(presentation.posture == .reading)
        let timer = try #require(presentation.timer)
        #expect(timer.kind == .reading && timer.countsDown)
        #expect(timer.interval == Self.reading.start...Self.reading.end)
        #expect(presentation.ending == nil)
        #expect(presentation.caption(language: .zhHans) == "读书中")
        #expect(presentation.figureParameters.posture == .reading)
    }

    @Test("读段过期（isStale）：改画走动姿态与走动段正计时")
    func staleReadingShowsWalking() throws {
        let presentation = FocusActivityPresentation(content: Self.content(current: Self.reading, next: Self.walking), isStale: true)
        #expect(presentation.posture == .walking)
        let timer = try #require(presentation.timer)
        #expect(timer.kind == .walking && !timer.countsDown)
        #expect(timer.interval == Self.walking.start...Self.walking.end)
        #expect(presentation.caption(language: .zhHans) == "起身走走")
    }

    @Test("走动段过期：回到下一读段；最后一段过期（没有下一段）停在当前段")
    func staleWalkingAndLastSegment() {
        let backToReading = FocusActivityPresentation(
            content: Self.content(current: Self.walking, next: Self.nextReading, posture: FocusConstants.Posture.walking), isStale: true
        )
        #expect(backToReading.posture == .reading)
        #expect(backToReading.timer?.interval == Self.nextReading.start...Self.nextReading.end)

        let last = FocusActivityPresentation(content: Self.content(current: Self.reading, next: nil), isStale: true)
        #expect(last.posture == .reading)
        #expect(last.timer?.interval == Self.reading.start...Self.reading.end)
    }

    @Test("运动会话：戴头巾跑，不给进度（位置不连续动）")
    func exerciseHasNoProgress() {
        let segment = Segment(kind: .exercising, start: Self.start, end: Self.start.addingTimeInterval(FocusConstants.exerciseTimeout))
        let presentation = FocusActivityPresentation(
            content: Self.content(current: segment, next: nil, posture: FocusConstants.Posture.running), isStale: false
        )
        #expect(presentation.posture == .running)
        #expect(presentation.timer == nil)
        #expect(presentation.caption(language: .zhHans) == "运动中")
    }

    @Test("收尾：成本句到达后显示、等自评时放按钮；句子未到时「专注结束」")
    func ending() {
        let sentence = "坐了 95 分钟，心率略高，起身后落得快"
        let rated = FocusActivityPresentation(
            content: Self.content(current: nil, next: nil, posture: FocusConstants.Posture.standing, isEnded: true, sentence: sentence, awaitingRating: true),
            isStale: false
        )
        #expect(rated.ending == .init(sentence: sentence, awaitingRating: true))
        #expect(rated.caption(language: .zhHans) == sentence)
        #expect(rated.posture == .standing)
        #expect(rated.timer == nil)

        let pending = FocusActivityPresentation(
            content: Self.content(current: nil, next: nil, posture: FocusConstants.Posture.standing, isEnded: true, awaitingRating: true),
            isStale: false
        )
        #expect(pending.caption(language: .zhHans) == "专注结束")
        #expect(FocusActivityPresentation.ratingValues == [1, 2, 3, 4, 5])
    }

    @Test("未来天气：取最早一条可解的转换；「15:30 转雨」的词")
    func upcomingWeather() {
        let upcoming = [
            UpcomingWeather(at: Fixture.at(hour: 12), weather: "rain"),
            UpcomingWeather(at: Fixture.at(hour: 11), weather: "fog"),
            UpcomingWeather(at: Fixture.at(hour: 11.5), weather: "cloudy"),
        ]
        let presentation = FocusActivityPresentation(
            content: Self.content(current: Self.reading, next: Self.walking, upcoming: upcoming), isStale: false
        )
        #expect(presentation.upcomingWeather == FocusActivityWeather(at: Fixture.at(hour: 11.5), weather: .cloudy))
        #expect(Weather.allCases.map { FocusActivityWeather(at: Self.start, weather: $0).word(language: .zhHans) } == ["转晴", "转多云", "转雨"])
        #expect(Weather.allCases.map { FocusActivityWeather(at: Self.start, weather: $0).word(language: .en) } == ["Clearing at", "Clouds at", "Rain at"])
        #expect(FocusActivityWeather.timeLeads(language: .zhHans) && !FocusActivityWeather.timeLeads(language: .en))
        #expect(FocusActivityPresentation(content: Self.content(current: Self.reading, next: nil), isStale: false).upcomingWeather == nil)
    }

    @Test("进行中的说明与天气词都不含数字（成本句是规格 10.6 的例外）")
    func captionsHaveNoDigits() {
        let segments: [(Segment, String)] = [
            (Self.reading, FocusConstants.Posture.reading),
            (Self.walking, FocusConstants.Posture.walking),
            (Segment(kind: .exercising, start: Self.start, end: Fixture.minutes(60, after: Self.start)), FocusConstants.Posture.running),
        ]
        for (segment, posture) in segments {
            for stale in [false, true] {
                let presentation = FocusActivityPresentation(content: Self.content(current: segment, next: nil, posture: posture), isStale: stale)
                for language in CopyLanguage.allCases {
                    let caption = presentation.caption(language: language)
                    #expect(!containsDigit(caption), "\(caption)")
                }
            }
        }
        #expect(Weather.allCases.allSatisfy { weather in
            CopyLanguage.allCases.allSatisfy { !containsDigit(FocusActivityWeather(at: Self.start, weather: weather).word(language: $0)) }
        })
    }

    // MARK: - 走动段的分段自评（阶段 6 Task 10，裁定 R-P6-11）

    @Test("Live Activity 呈现：读段 → nil；走动段（isStale 改画走动，或内容本身是走动段）→ 刚结束读段的终点；走动段过期改画下一读段 → nil；收尾 → nil；运动会话 → nil")
    func segmentRatingTarget() {
        let exercising = Segment(kind: .exercising, start: Self.start, end: Self.start.addingTimeInterval(FocusConstants.exerciseTimeout))
        let table: [(label: String, content: LiveActivityContent, isStale: Bool, expected: Date?)] = [
            ("读段中", Self.content(current: Self.reading, next: Self.walking), false, nil),
            ("读段过期 → 画走动段", Self.content(current: Self.reading, next: Self.walking), true, Self.reading.end),
            ("内容是走动段", Self.content(current: Self.walking, next: Self.nextReading, posture: FocusConstants.Posture.walking), false, Self.reading.end),
            ("走动段过期 → 画下一读段", Self.content(current: Self.walking, next: Self.nextReading, posture: FocusConstants.Posture.walking), true, nil),
            ("末段读段过期、没有下一段", Self.content(current: Self.reading, next: nil), true, nil),
            ("末段走动段过期、没有下一段", Self.content(current: Self.walking, next: nil, posture: FocusConstants.Posture.walking), true, Self.reading.end),
            ("运动会话", Self.content(current: exercising, next: nil, posture: FocusConstants.Posture.running), false, nil),
            ("运动会话过期", Self.content(current: exercising, next: nil, posture: FocusConstants.Posture.running), true, nil),
            ("收尾等自评", Self.content(current: nil, next: nil, posture: FocusConstants.Posture.standing, isEnded: true, awaitingRating: true), false, nil),
            ("没有当前段", Self.content(current: nil, next: nil), false, nil),
        ]
        for row in table {
            let presentation = FocusActivityPresentation(content: row.content, isStale: row.isStale)
            #expect(presentation.segmentRatingTarget == row.expected, "\(row.label)")
            if row.expected != nil {
                #expect(presentation.posture == .walking && presentation.timer?.kind == .walking, "\(row.label)：画的就是走动段")
            }
        }
        #expect(Self.walking.start == Self.reading.end, "夹具：走动段紧跟读段，起点即读段终点")
    }

    @Test("自评在设置里关掉：走动段不给分段自评、收尾不放自评按钮；其余照常")
    func selfRatingDisabled() {
        let walking = FocusActivityPresentation(
            content: Self.content(current: Self.reading, next: Self.walking), isStale: true, selfRatingEnabled: false
        )
        #expect(walking.segmentRatingTarget == nil)
        #expect(walking.posture == .walking && walking.timer?.kind == .walking)

        let sentence = "Sat 95 min"
        let ended = FocusActivityPresentation(
            content: Self.content(current: nil, next: nil, posture: FocusConstants.Posture.standing, isEnded: true, sentence: sentence, awaitingRating: true),
            isStale: false, selfRatingEnabled: false
        )
        #expect(ended.ending == .init(sentence: sentence, awaitingRating: false))
        #expect(ended.caption(language: .en) == sentence)
    }
}

