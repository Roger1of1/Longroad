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

    @Test("读段：坐在石头上读书，整段计时；标签「在读书」、那一句「读到这一页写满」、进度条读「Reading progress」")
    func readingSegment() throws {
        let presentation = FocusActivityPresentation(content: Self.content(current: Self.reading, next: Self.walking), isStale: false, now: Self.start)
        #expect(presentation.posture == .reading && presentation.pose == .reading)
        let timer = try #require(presentation.timer)
        #expect(timer.kind == .reading)
        #expect(timer.interval == Self.reading.start...Self.reading.end)
        #expect(presentation.ending == nil)
        #expect(presentation.label(language: .zhHans) == "在读书")
        #expect(presentation.label(language: .en) == "Reading")
        #expect(presentation.say(language: .en) == "Read till the page is full")
        #expect(presentation.progressLabel(language: .en) == "Reading progress")
    }

    @Test("读段过期（isStale）：改画走动姿态与走动段正计时")
    func staleReadingShowsWalking() throws {
        let presentation = FocusActivityPresentation(content: Self.content(current: Self.reading, next: Self.walking), isStale: true, now: Self.start)
        #expect(presentation.posture == .walking)
        let timer = try #require(presentation.timer)
        #expect(timer.kind == .walking && !timer.countsDown)
        #expect(timer.interval == Self.walking.start...Self.walking.end)
        #expect(presentation.pose == .walking)
        #expect(presentation.label(language: .zhHans) == "起身走走")
        #expect(presentation.say(language: .en) == "Stand up and walk")
        #expect(presentation.progressLabel(language: .en) == "Walk break progress")
    }

    @Test("走动段过期：回到下一读段；最后一段过期（没有下一段）在终点之前停在当前段")
    func staleWalkingAndLastSegment() {
        let backToReading = FocusActivityPresentation(
            content: Self.content(current: Self.walking, next: Self.nextReading, posture: FocusConstants.Posture.walking), isStale: true, now: Self.start
        )
        #expect(backToReading.posture == .reading)
        #expect(backToReading.timer?.interval == Self.nextReading.start...Self.nextReading.end)

        let last = FocusActivityPresentation(content: Self.content(current: Self.reading, next: nil), isStale: true, now: Self.start)
        #expect(last.posture == .reading)
        #expect(last.timer?.interval == Self.reading.start...Self.reading.end)
    }

    @Test("Decision 14: the last segment stale at its end (the session's timeout) draws the end state with no rating figures; an exercise stale at a weather change keeps running")
    func lastSegmentStaleAtTimeoutDrawsTheEnd() {
        let ended = FocusActivityPresentation(
            content: Self.content(current: Self.reading, next: nil), isStale: true, now: Self.reading.end
        )
        #expect(ended.ending == FocusActivityPresentation.Ending(sentence: nil, awaitingRating: false))
        #expect(ended.posture == .standing && ended.pose == .standing && ended.timer == nil && ended.segmentRatingTarget == nil)
        #expect(ended.label(language: .en) == FocusActivityPresentation(
            content: Self.content(current: nil, next: nil, isEnded: true), isStale: false, now: Self.start
        ).label(language: .en), "the same label as an ended session")
        #expect(ended.say(language: .en) == nil, "no rating to ask for, no cost sentence")

        let walkingLast = FocusActivityPresentation(
            content: Self.content(current: Self.walking, next: nil, posture: FocusConstants.Posture.walking), isStale: true,
            now: Self.walking.end.addingTimeInterval(3_600)
        )
        #expect(walkingLast.ending != nil && walkingLast.segmentRatingTarget == nil, "no segment rating on the end state either")

        let notStale = FocusActivityPresentation(content: Self.content(current: Self.reading, next: nil), isStale: false, now: Self.reading.end)
        #expect(notStale.ending == nil && notStale.posture == .reading, "only a stale content draws the end on its own")
        let withNext = FocusActivityPresentation(content: Self.content(current: Self.reading, next: Self.walking), isStale: true, now: Self.reading.end)
        #expect(withNext.ending == nil && withNext.posture == .walking, "not the last segment: the next one")

        let exercise = Segment(kind: .exercising, start: Self.start, end: Self.start.addingTimeInterval(FocusConstants.exerciseTimeout))
        let atWeatherChange = FocusActivityPresentation(
            content: Self.content(current: exercise, next: nil, posture: FocusConstants.Posture.running), isStale: true,
            now: Fixture.minutes(40, after: Self.start)
        )
        #expect(atWeatherChange.ending == nil && atWeatherChange.posture == .running, "stale before its end: still running")
    }

    @Test("运动会话：戴头巾跑，不给进度（位置不连续动）")
    func exerciseHasNoProgress() {
        let segment = Segment(kind: .exercising, start: Self.start, end: Self.start.addingTimeInterval(FocusConstants.exerciseTimeout))
        let presentation = FocusActivityPresentation(
            content: Self.content(current: segment, next: nil, posture: FocusConstants.Posture.running), isStale: false, now: Self.start
        )
        #expect(presentation.posture == .running && presentation.pose == .running)
        #expect(presentation.timer == nil)
        #expect(presentation.progressLabel(language: .en) == nil)
        #expect(presentation.label(language: .zhHans) == "在运动")
        #expect(presentation.say(language: .en) == "Ends on its own when you stop")
    }

    @Test("收尾：站着等评分；标签「专注结束」，那一句是成本句；句子未到时等自评就问一句，不等就没有这一句")
    func ending() {
        let sentence = "坐了 95 分钟，心率略高，起身后落得快"
        let rated = FocusActivityPresentation(
            content: Self.content(current: nil, next: nil, posture: FocusConstants.Posture.standing, isEnded: true, sentence: sentence, awaitingRating: true),
            isStale: false, now: Self.start
        )
        #expect(rated.ending == .init(sentence: sentence, awaitingRating: true))
        #expect(rated.label(language: .zhHans) == "专注结束")
        #expect(rated.say(language: .zhHans) == sentence)
        #expect(rated.posture == .standing && rated.pose == .standing)
        #expect(rated.timer == nil && rated.progressLabel(language: .en) == nil)

        let pending = FocusActivityPresentation(
            content: Self.content(current: nil, next: nil, posture: FocusConstants.Posture.standing, isEnded: true, awaitingRating: true),
            isStale: false, now: Self.start
        )
        #expect(pending.label(language: .en) == "Focus ended")
        #expect(pending.say(language: .en) == "How did this session feel?")
        #expect(pending.say(language: .zhHans) == WidgetCopy.rateSession.text(.zhHans))

        let quiet = FocusActivityPresentation(
            content: Self.content(current: nil, next: nil, posture: FocusConstants.Posture.standing, isEnded: true, awaitingRating: false),
            isStale: false, now: Self.start
        )
        #expect(quiet.label(language: .en) == "Focus ended")
        #expect(quiet.say(language: .en) == nil, "不等自评、成本句也没到：只有标签")
    }

    @Test("那一句与评分小人：句子未到、等自评时那一句就是评分组的组名（读屏只读组名一次）；放不放评分小人按收尾等自评或走动段的分段自评")
    func sayAndRatingFigures() {
        let ended = { (sentence: String?, awaiting: Bool) in
            FocusActivityPresentation(
                content: Self.content(
                    current: nil, next: nil, posture: FocusConstants.Posture.standing, isEnded: true, sentence: sentence, awaitingRating: awaiting
                ),
                isStale: false, now: Self.start
            )
        }
        let pending = ended(nil, true)
        #expect(pending.sayRepeatsRatingQuestion && pending.showsRatingFigures)
        #expect(pending.say(language: .en) == WidgetCopy.rateSession.text(.en))
        let rated = ended("Sat 95 min", true)
        #expect(!rated.sayRepeatsRatingQuestion && rated.showsRatingFigures)
        let quiet = ended(nil, false)
        #expect(!quiet.sayRepeatsRatingQuestion && !quiet.showsRatingFigures)
        let sentenceOnly = ended("Sat 95 min", false)
        #expect(!sentenceOnly.sayRepeatsRatingQuestion && !sentenceOnly.showsRatingFigures)
        // Only the cost sentence (heart-rate data) is privacy-sensitive; the rating question and the session's lines are not.
        #expect(rated.sayIsHealthData && sentenceOnly.sayIsHealthData)
        #expect(!pending.sayIsHealthData && !quiet.sayIsHealthData)

        let reading = FocusActivityPresentation(content: Self.content(current: Self.reading, next: Self.walking), isStale: false, now: Self.start)
        #expect(!reading.sayRepeatsRatingQuestion && !reading.showsRatingFigures)
        #expect(!reading.sayIsHealthData)
        let walking = FocusActivityPresentation(content: Self.content(current: Self.reading, next: Self.walking), isStale: true, now: Self.start)
        #expect(!walking.sayRepeatsRatingQuestion && walking.showsRatingFigures)
        let walkingQuiet = FocusActivityPresentation(
            content: Self.content(current: Self.reading, next: Self.walking), isStale: true, now: Self.start, selfRatingEnabled: false
        )
        #expect(!walkingQuiet.showsRatingFigures)
        let endedQuiet = FocusActivityPresentation(
            content: Self.content(current: nil, next: nil, posture: FocusConstants.Posture.standing, isEnded: true, awaitingRating: true),
            isStale: false, now: Self.start, selfRatingEnabled: false
        )
        #expect(!endedQuiet.sayRepeatsRatingQuestion && !endedQuiet.showsRatingFigures && endedQuiet.say(language: .en) == nil)
    }

    @Test("姿势小人：读段、走动段、运动按段；没有当前段时按内容里的姿态，站着与歇着都画站着")
    func poses() {
        let noSegment: [(String, FocusActivityPose)] = [
            (FocusConstants.Posture.standing, .standing),
            (Posture.resting.rawValue, .standing),
            (FocusConstants.Posture.reading, .reading),
            ("unknown", .standing),
        ]
        for (posture, pose) in noSegment {
            let presentation = FocusActivityPresentation(content: Self.content(current: nil, next: nil, posture: posture), isStale: false, now: Self.start)
            #expect(presentation.pose == pose, "\(posture)")
            #expect(presentation.ending == nil && presentation.timer == nil)
        }
        let idle = FocusActivityPresentation(
            content: Self.content(current: nil, next: nil, posture: FocusConstants.Posture.standing), isStale: false, now: Self.start
        )
        #expect(idle.label(language: .en) == "Focusing")
        #expect(idle.say(language: .en) == nil)
        #expect(Set(FocusActivityPose.allCases.map(\.rawValue)) == ["reading", "walking", "running", "standing"])
    }

    @Test("未来天气：取最早一条可解的转换；「15:30 转雨」的词")
    func upcomingWeather() {
        let upcoming = [
            UpcomingWeather(at: Fixture.at(hour: 12), weather: "rain"),
            UpcomingWeather(at: Fixture.at(hour: 11), weather: "fog"),
            UpcomingWeather(at: Fixture.at(hour: 11.5), weather: "cloudy"),
        ]
        let presentation = FocusActivityPresentation(
            content: Self.content(current: Self.reading, next: Self.walking, upcoming: upcoming), isStale: false, now: Self.start
        )
        #expect(presentation.upcomingWeather == FocusActivityWeather(at: Fixture.at(hour: 11.5), weather: .cloudy))
        #expect(Weather.allCases.map { FocusActivityWeather(at: Self.start, weather: $0).word(language: .zhHans) } == ["转晴", "转多云", "转雨"])
        #expect(Weather.allCases.map { FocusActivityWeather(at: Self.start, weather: $0).word(language: .en) } == ["Clearing at", "Clouds at", "Rain at"])
        #expect(FocusActivityWeather.timeLeads(language: .zhHans) && !FocusActivityWeather.timeLeads(language: .en))
        #expect(FocusActivityPresentation(content: Self.content(current: Self.reading, next: nil), isStale: false, now: Self.start).upcomingWeather == nil)
    }

    @Test("Upcoming weather: a change at or before the moment drawn for has passed and is not shown; a stale content names none")
    func passedWeatherChangesDropOff() {
        let rain = UpcomingWeather(at: Fixture.minutes(20, after: Self.start), weather: "rain")
        let clouds = UpcomingWeather(at: Fixture.minutes(60, after: Self.start), weather: "cloudy")
        let content = Self.content(current: Self.reading, next: Self.walking, upcoming: [clouds, rain])
        func shown(_ content: LiveActivityContent, isStale: Bool = false, minutes: Double) -> FocusActivityWeather? {
            FocusActivityPresentation(content: content, isStale: isStale, now: Fixture.minutes(minutes, after: Self.start)).upcomingWeather
        }
        let rainSoon = FocusActivityWeather(at: rain.at, weather: .rain)
        let cloudsLater = FocusActivityWeather(at: clouds.at, weather: .cloudy)
        // A reading started at 10:00 with "Rain at 10:20" in its content, drawn later without a new content.
        #expect(shown(content, minutes: 0) == rainSoon)
        #expect(shown(content, minutes: 19) == rainSoon)
        #expect(shown(content, minutes: 20) == cloudsLater, "a change at the moment drawn for has happened")
        #expect(shown(content, minutes: 25) == cloudsLater)
        #expect(shown(content, minutes: 60) == nil)
        #expect(shown(content, minutes: 90) == nil)
        // Stale (the reading ended at 10:40, the walk is drawn): the content's last drawing names no change, whatever the clock.
        #expect(shown(content, isStale: true, minutes: 10) == nil)
        #expect(shown(content, isStale: true, minutes: 40) == nil)
        #expect(shown(content, isStale: true, minutes: 70) == nil)

        // Exercise: the service moves staleDate to the first change, so the stale redraw drops it.
        let exercising = Segment(kind: .exercising, start: Self.start, end: Self.start.addingTimeInterval(FocusConstants.exerciseTimeout))
        let exercise = LiveActivityContent(
            current: exercising, next: nil, staleDate: rain.at, posture: FocusConstants.Posture.running, isEnded: false,
            costSentence: nil, awaitingRating: false, upcomingWeather: [rain, clouds]
        )
        #expect(shown(exercise, minutes: 5) == rainSoon)
        #expect(shown(exercise, isStale: true, minutes: 20) == nil)
        let stale = FocusActivityPresentation(content: exercise, isStale: true, now: rain.at)
        #expect(stale.posture == .running && stale.timer == nil, "going stale early changes nothing else for an exercise session")
    }

    @Test("Exercise: going stale at the first change is the card's last drawing, so it names no later change (rain at 16:00 is not still coming at 17:30); a content sent by the app's clock check names it again until it passes")
    func staleExerciseNamesNoLaterChange() {
        let begin = Fixture.at(hour: 14)
        let clouds = UpcomingWeather(at: Fixture.minutes(40, after: begin), weather: "cloudy")
        let rain = UpcomingWeather(at: Fixture.minutes(120, after: begin), weather: "rain")
        let exercising = Segment(kind: .exercising, start: begin, end: begin.addingTimeInterval(FocusConstants.exerciseTimeout))
        func exercise(upcoming: [UpcomingWeather], staleDate: Date) -> LiveActivityContent {
            LiveActivityContent(
                current: exercising, next: nil, staleDate: staleDate, posture: FocusConstants.Posture.running, isEnded: false,
                costSentence: nil, awaitingRating: false, upcomingWeather: upcoming
            )
        }
        func shown(_ content: LiveActivityContent, isStale: Bool, minutes: Double) -> FocusActivityWeather? {
            FocusActivityPresentation(content: content, isStale: isStale, now: Fixture.minutes(minutes, after: begin)).upcomingWeather
        }

        // Started at 14:00, stale at the first change (`FocusSessionService.redrawingAtWeatherChange`).
        let started = exercise(upcoming: [clouds, rain], staleDate: clouds.at)
        #expect(shown(started, isStale: false, minutes: 0) == FocusActivityWeather(at: clouds.at, weather: .cloudy))
        #expect(shown(started, isStale: false, minutes: 39) == FocusActivityWeather(at: clouds.at, weather: .cloudy))
        // Stale at 14:40 and never drawn again: no change, neither then nor at 17:30.
        #expect(shown(started, isStale: true, minutes: 40) == nil)
        #expect(shown(started, isStale: true, minutes: 210) == nil)

        // The app's clock check at 15:00 sends the change still ahead, stale at it.
        let checked = exercise(upcoming: [rain], staleDate: rain.at)
        #expect(shown(checked, isStale: false, minutes: 60) == FocusActivityWeather(at: rain.at, weather: .rain))
        #expect(shown(checked, isStale: true, minutes: 120) == nil)
        #expect(shown(checked, isStale: true, minutes: 210) == nil)
    }

    @Test("进行中的标签、那一句、进度条旁白与天气词都不含数字（成本句是规格 10.6 的例外）")
    func captionsHaveNoDigits() {
        let segments: [(Segment, String)] = [
            (Self.reading, FocusConstants.Posture.reading),
            (Self.walking, FocusConstants.Posture.walking),
            (Segment(kind: .exercising, start: Self.start, end: Fixture.minutes(60, after: Self.start)), FocusConstants.Posture.running),
        ]
        for (segment, posture) in segments {
            for stale in [false, true] {
                let presentation = FocusActivityPresentation(content: Self.content(current: segment, next: nil, posture: posture), isStale: stale, now: Self.start)
                for language in CopyLanguage.allCases {
                    let texts = [presentation.label(language: language), presentation.say(language: language),
                                 presentation.progressLabel(language: language)].compactMap { $0 }
                    for text in texts {
                        #expect(!containsDigit(text), "\(text)")
                    }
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
            let presentation = FocusActivityPresentation(content: row.content, isStale: row.isStale, now: Self.start)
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
            content: Self.content(current: Self.reading, next: Self.walking), isStale: true, now: Self.start, selfRatingEnabled: false
        )
        #expect(walking.segmentRatingTarget == nil)
        #expect(walking.posture == .walking && walking.timer?.kind == .walking)

        let sentence = "Sat 95 min"
        let ended = FocusActivityPresentation(
            content: Self.content(current: nil, next: nil, posture: FocusConstants.Posture.standing, isEnded: true, sentence: sentence, awaitingRating: true),
            isStale: false, now: Self.start, selfRatingEnabled: false
        )
        #expect(ended.ending == .init(sentence: sentence, awaitingRating: false))
        #expect(ended.say(language: .en) == sentence)
    }
}

