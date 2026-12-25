import FocusSession
import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import WidgetCore

/// The Home Screen widget's timeline with its words (25 December 2026, D-UI-25; `SceneWidgetTimeline.withWords`): which line stands in
/// each entry, what a touch does there, and the entries that exist only because the words change.
@Suite("The Home Screen widget's timeline with its words")
struct WidgetLineTests {

    private static let calendar = Fixture.calendar
    private static let now = Fixture.at(hour: 10.1)

    /// A day of high energy until 14:40, then low until 17:10, then medium: an old man who slept less, on an uphill road.
    private static func snapshot(
        posture: Posture = .walking, advice: DayAdvice? = .walk(minutes: 25), ageSetAt: Date? = nil, age: FigureAgeLevel? = .old,
        cause: FigureAgeCause? = .sleepLength
    ) -> SceneSnapshot {
        let base = SceneParameters(
            slopeTier: .care, position: 0.4, projectedPosition: 0.8, weather: .clear, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.care, posture: posture, keyframePhase: 0, sketch: [], figureOpacity: 1,
            subtitle: advice == nil ? "" : "Walk 25 min today", ageLine: "Body age −3 yrs", sceneVersion: SceneEngine.version, figureAge: age,
            figureAgeCause: cause, advice: advice
        )
        return SceneSnapshot(
            base: base, generatedAt: Fixture.at(hour: 10),
            weatherTimeline: [
                WeatherTransition(at: Fixture.at(hour: 14 + 40.0 / 60), weather: .rain),
                WeatherTransition(at: Fixture.at(hour: 17 + 10.0 / 60), weather: .cloudy),
            ],
            postureTimeline: [], eveningEntryAt: Fixture.at(hour: 20), ageLineUntil: nil, eveningSubtitle: "In bed by 10:45 PM",
            eveningAdvice: .bedtime(minuteOfDay: 22 * 60 + 45), figureAgeSetAt: ageSetAt
        )
    }

    private static func timeline(
        _ snapshot: SceneSnapshot = snapshot(), focus: SceneWidgetFocus? = nil, tap: WidgetTap? = nil, size: String = "small",
        now: Date = now, language: CopyLanguage = .en
    ) -> SceneWidgetTimeline {
        SceneWidgetPlanner
            .timeline(snapshot: snapshot, focus: focus, ageLineFlagUntil: nil, now: now, calendar: calendar)
            .withWords(tap: tap, size: size, calendar: calendar, language: language)
    }

    private static func line(_ timeline: SceneWidgetTimeline, at date: Date) -> WidgetLine? {
        timeline.entries.last { $0.date <= date }?.line
    }

    private static func tapped(at date: Date = now, count: Int = 1, size: String = "small", taught: Int = 1) -> WidgetTap {
        WidgetTap(day: "2026-03-01", size: size, count: count, at: date, taught: taught)
    }

    // MARK: - At rest

    @Test("The line changes where the energy does, and says when it ends")
    func throughTheDay() {
        let timeline = Self.timeline()
        #expect(Self.line(timeline, at: Self.now)?.text == "High energy: walk 25 min")
        #expect(Self.line(timeline, at: Fixture.at(hour: 14.7))?.text == "Low energy until 5:15 PM")
        #expect(Self.line(timeline, at: Fixture.at(hour: 17.2))?.text == "Medium energy: walk 25 min")
        #expect(Self.line(timeline, at: Fixture.at(hour: 20))?.text == "Medium energy today", "from eight the advice is a bedtime")
        // No entry is there for the words: the sky's two, the evening's light with 20:00 in it, and the end of the day.
        let planned = SceneWidgetPlanner.timeline(
            snapshot: Self.snapshot(), focus: nil, ageLineFlagUntil: nil, now: Self.now, calendar: Self.calendar
        )
        #expect(timeline.entries.map(\.date) == planned.entries.map(\.date))
        #expect(timeline.policy == planned.policy)
    }

    @Test("A placeholder keeps its own words: no line, nothing to touch")
    func placeholders() {
        let timeline = Self.timeline()
        #expect(timeline.entries.last?.placeholder == .stale && timeline.entries.last?.line == nil)
        let locked = SceneWidgetTimeline.locked(at: Self.now).withWords(tap: Self.tapped(), size: "small", calendar: Self.calendar, language: .en)
        #expect(locked == SceneWidgetTimeline.locked(at: Self.now))
        // A session before the first settlement: a picture without a reading, which says so and has nothing to add.
        let session = SceneWidgetPlanner
            .sessionWithoutSceneTimeline(focus: SceneWidgetFocus(kind: .reading, start: Self.now), now: Self.now)
            .withWords(tap: nil, size: "small", calendar: Self.calendar, language: .en)
        #expect(session.entries.first?.line == WidgetLine(text: "Dashed road: no reading"))
    }

    @Test("The hint stands under the day's line until three touches were answered, never under his reason or an answer")
    func theHint() {
        #expect(Self.line(Self.timeline(), at: Self.now)?.showsHint == true)
        #expect(Self.line(Self.timeline(tap: Self.tapped(at: Fixture.at(hour: 9), taught: 2)), at: Self.now)?.showsHint == true)
        #expect(Self.line(Self.timeline(tap: Self.tapped(at: Fixture.at(hour: 9), taught: 3)), at: Self.now)?.showsHint == false)
        #expect(Self.line(Self.timeline(tap: Self.tapped()), at: Self.now)?.showsHint == false, "an answer")
        let morning = Self.timeline(Self.snapshot(ageSetAt: Fixture.at(hour: 7)))
        #expect(Self.line(morning, at: Self.now)?.showsHint == false, "his reason")
        #expect(Self.line(morning, at: Fixture.at(hour: 11))?.showsHint == true)
    }

    // MARK: - A touch

    @Test("Untouched, a touch on him turns the line into why he looks so")
    func theFirstTouch() {
        let line = Self.line(Self.timeline(), at: Self.now)
        #expect(line?.touch == WidgetLine.Touch(answer: "Slept less, so old today", turn: 1))
        #expect(line?.answering == nil)
        #expect(Self.line(Self.timeline(language: .zhHans), at: Self.now)?.touch?.answer == "昨晚睡得少，今天显老")
    }

    /// The touch, the timeline WidgetKit asks for after it, and the same line on both: what the control drew with the touch is what the
    /// new timeline says.
    @Test("After a touch: the answer for ten seconds with nothing to touch, then the line at rest, whose touch gives the next answer")
    func afterATouch() throws {
        let answers = ["Slept less, so old today", "Uphill: low recovery", "Clear sky: high energy"]
        let parts: [WidgetFacts.Part] = [.person, .recovery, .energy]
        var tap: WidgetTap?
        var now = Self.now
        for round in 0..<5 {
            let promised = try #require(Self.line(Self.timeline(tap: tap, now: now), at: now)?.touch, "touch \(round)")
            #expect(promised == WidgetLine.Touch(answer: answers[round % 3], turn: round + 1))
            tap = WidgetTap.touched(tap, turn: promised.turn, size: "small", at: now, calendar: Self.calendar) ?? tap
            let asked: Date = now.addingTimeInterval(0.4)
            let timeline = Self.timeline(tap: tap, now: asked)
            let answer = try #require(timeline.entries.first)
            #expect(answer.date == asked)
            #expect(answer.line == WidgetLine(text: promised.answer, answering: parts[round % 3]), "touch \(round): no control, no hint")
            let back = timeline.entries[1]
            #expect(back.date == now.addingTimeInterval(10))
            #expect(back.parameters == answer.parameters, "the picture stays")
            #expect(back.line?.text == "High energy: walk 25 min" && back.line?.answering == nil)
            #expect(back.line?.touch == WidgetLine.Touch(answer: answers[(round + 1) % 3], turn: round + 2))
            now = now.addingTimeInterval(60)
        }
    }

    @Test("Thirty minutes after the last touch the control gives the first answer again: an entry of its own")
    func theRoundEnds() {
        let timeline = Self.timeline(tap: Self.tapped(count: 2), now: Self.now.addingTimeInterval(0.4))
        let later = Self.now.addingTimeInterval(1_800)
        #expect(timeline.entries.map(\.date).contains(later))
        #expect(Self.line(timeline, at: later.addingTimeInterval(-1))?.touch?.turn == 3)
        #expect(Self.line(timeline, at: later)?.touch == WidgetLine.Touch(answer: "Slept less, so old today", turn: 1))
        #expect(timeline.entries.map(\.date) == timeline.entries.map(\.date).sorted())
    }

    @Test("A touch belongs to its size: the other widget keeps its line and its entries")
    func theOtherSize() {
        let touched = Self.timeline(tap: Self.tapped(taught: 3), size: "medium")
        let untouched = Self.timeline(tap: WidgetTap(day: "", size: "", count: 0, at: .distantPast, taught: 3), size: "medium")
        #expect(touched == untouched)
        #expect(Self.line(touched, at: Self.now)?.touch?.turn == 1)
    }

    @Test("An old touch adds no entry, and the thirty minutes stop at the end of the day")
    func noEntryForNothing() {
        let hours = Self.timeline(tap: Self.tapped(at: Fixture.at(hour: 8)))
        #expect(hours.entries.map(\.date) == Self.timeline().entries.map(\.date))
        let late = Fixture.at(day: 1, hour: 3.8)
        let night = Self.timeline(tap: Self.tapped(at: late), now: late.addingTimeInterval(1))
        #expect(night.entries.map(\.date) == [
            late.addingTimeInterval(1), late.addingTimeInterval(10), Fixture.at(day: 1, hour: 4),
        ])
        #expect(night.entries.last?.placeholder == .stale)
    }

    // MARK: - The morning

    @Test("On a morning with a known reason the line is his reason until eleven, with an entry there, and the first touch gives the day's line")
    func theMorning() {
        let timeline = Self.timeline(Self.snapshot(ageSetAt: Fixture.at(hour: 7)))
        let eleven = Fixture.at(hour: 11)
        #expect(timeline.whyLeadsUntil == eleven)
        #expect(timeline.entries.map(\.date).contains(eleven))
        let morning = Self.line(timeline, at: Self.now)
        #expect(morning?.text == "Slept less, so old today")
        #expect(morning?.touch == WidgetLine.Touch(answer: "High energy: walk 25 min", turn: 1))
        let day = Self.line(timeline, at: eleven)
        #expect(day?.text == "High energy: walk 25 min" && day?.touch?.answer == "Slept less, so old today")
        // The answer of that first touch is the day's: the app opens on Home and not on a part.
        let answered = Self.timeline(Self.snapshot(ageSetAt: Fixture.at(hour: 7)), tap: Self.tapped(), now: Self.now.addingTimeInterval(1))
        #expect(answered.entries.first?.line == WidgetLine(text: "High energy: walk 25 min"))
    }

    @Test("No morning's line once its hours are over, without a known reason, or in a snapshot that does not know when the age was set")
    func noMorning() {
        let plain = Self.timeline().entries.map(\.date)
        for snapshot in [
            Self.snapshot(ageSetAt: Fixture.at(hour: 7), age: .middle, cause: .usual), Self.snapshot(ageSetAt: Fixture.at(hour: 7), cause: .usual),
            Self.snapshot(ageSetAt: nil),
        ] {
            let timeline = Self.timeline(snapshot)
            #expect(timeline.whyLeadsUntil == nil && timeline.entries.map(\.date) == plain)
            #expect(Self.line(timeline, at: Self.now)?.text == "High energy: walk 25 min")
        }
        let afternoon = Self.timeline(Self.snapshot(ageSetAt: Fixture.at(hour: 7)), now: Fixture.at(hour: 12))
        #expect(afternoon.whyLeadsUntil == nil)
        #expect(afternoon.entries.first?.line?.text == "High energy: walk 25 min")
    }

    // MARK: - The picture

    @Test("He walks by day unless something keeps him seated, and nothing marks where the day is heading")
    func thePicture() {
        for posture in [Posture.standing, .reading] {
            let timeline = Self.timeline(Self.snapshot(posture: posture))
            #expect(timeline.entries.first?.parameters.posture == .walking, "\(posture)")
            let low = timeline.entries.first { $0.date == Fixture.at(hour: 14 + 40.0 / 60) }
            #expect(low?.placeholder == nil && low?.parameters.weather == .rain)
            #expect(timeline.entries.dropLast().allSatisfy { $0.parameters.projectedPosition == nil && $0.parameters.position == 0.4 })
        }
        let focus = SceneWidgetFocus(kind: .reading, start: Fixture.at(hour: 10))
        let reading = Self.timeline(Self.snapshot(posture: .reading), focus: focus)
        #expect(reading.entries.first?.parameters.posture == .reading, "a focus session")
        #expect(reading.entries.first?.focusActive == true)
        let resting = Self.timeline(Self.snapshot(posture: .resting))
        #expect(resting.entries.first?.parameters.posture == .resting)
    }

    @Test("Two entries that became one picture are one entry")
    func oneEntryPerPicture() {
        // He stops for a while and walks on: the widget shows him walking all the time.
        let base = Self.snapshot(posture: .standing)
        let snapshot = SceneSnapshot(
            base: base.base, generatedAt: base.generatedAt, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
            eveningSubtitle: nil,
            basePostureTimeline: [
                PostureInterval(start: Fixture.at(hour: 10), end: Fixture.at(hour: 12), posture: .standing, positionDelta: 0),
                PostureInterval(start: Fixture.at(hour: 12), end: Fixture.at(hour: 13), posture: .reading, positionDelta: 0),
                PostureInterval(start: Fixture.at(hour: 13), end: Fixture.at(day: 1, hour: 4), posture: .standing, positionDelta: 0),
            ]
        )
        let planned = SceneWidgetPlanner.timeline(
            snapshot: snapshot, focus: nil, ageLineFlagUntil: nil, now: Self.now, calendar: Self.calendar
        )
        #expect(planned.entries.map(\.date).contains(Fixture.at(hour: 12)), "the painted widget shows him sit down")
        let timeline = planned.withWords(tap: nil, size: "small", calendar: Self.calendar, language: .en)
        #expect(!timeline.entries.map(\.date).contains(Fixture.at(hour: 12)))
        #expect(!timeline.entries.map(\.date).contains(Fixture.at(hour: 13)))
    }

    @Test("The copy a drawn widget anchors at a day's start keeps its line")
    func anchorsKeepTheLine() {
        let renewed = Self.timeline().renewedForDrawnFigure(now: Self.now)
        for entry in renewed.entries where entry.placeholder == nil {
            #expect(entry.line != nil, "\(entry.date)")
        }
    }
}
