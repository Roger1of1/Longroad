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

    /// A day of high energy until 14:40, then low until 17:10, then medium: an old man who slept 5h 50m of his usual 7h 36m, on an uphill
    /// road, with Home's sentence about a walk until the evening clears it.
    private static func snapshot(
        posture: Posture = .walking, advice: DayAdvice? = .walk(minutes: 25), ageSetAt: Date? = nil, age: FigureAgeLevel? = .old,
        cause: FigureAgeCause? = .sleepLength, readout: DayReadout? = WidgetFactsTests.readout(steps: (5_800, 8_000))
    ) -> SceneSnapshot {
        let base = SceneParameters(
            slopeTier: .care, position: 0.4, projectedPosition: 0.8, weather: .clear, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: posture, keyframePhase: 0, sketch: [], figureOpacity: 1,
            subtitle: advice == nil ? "" : "Take a 25-min walk", ageLine: "Body age −3 yrs", sceneVersion: SceneEngine.version, figureAge: age,
            figureAgeCause: cause, advice: advice, readout: readout
        )
        return SceneSnapshot(
            base: base, generatedAt: Fixture.at(hour: 10),
            weatherTimeline: [
                WeatherTransition(at: Fixture.at(hour: 14 + 40.0 / 60), weather: .rain),
                WeatherTransition(at: Fixture.at(hour: 17 + 10.0 / 60), weather: .cloudy),
            ],
            postureTimeline: [], eveningEntryAt: Fixture.at(hour: 20), ageLineUntil: nil, eveningSubtitle: "",
            eveningAdvice: nil, figureAgeSetAt: ageSetAt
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

    /// The dates of the timeline as planned, before any word: each is there for its picture.
    private static func planned(_ snapshot: SceneSnapshot = snapshot(), now: Date = now) -> [Date] {
        SceneWidgetPlanner
            .timeline(snapshot: snapshot, focus: nil, ageLineFlagUntil: nil, now: now, calendar: calendar).entries.map(\.date)
    }

    private static func line(_ timeline: SceneWidgetTimeline, at date: Date) -> WidgetLine? {
        timeline.entries.last { $0.date <= date }?.line
    }

    private static func tapped(at date: Date = now, size: String = "small", taught: Int = 1) -> WidgetTap {
        WidgetTap(size: size, at: date, taught: taught)
    }

    // MARK: - At rest

    @Test("Through the day the line is Home's sentence; once Home has none it says the energy, and how long it lasts")
    func throughTheDay() {
        let timeline = Self.timeline()
        for hour in [10.1, 14.7, 17.2, 19.9] {
            #expect(Self.line(timeline, at: Fixture.at(hour: hour))?.words == WidgetFacts.Words(line: "Take a 25-min walk"), "\(hour)")
        }
        #expect(Self.line(timeline, at: Fixture.at(hour: 20))?.words.line == "Medium energy today", "the walk's line goes at eight")
        // No entry is there for the words: the sky's two, the evening's light with 20:00 in it, and the end of the day.
        #expect(timeline.entries.map(\.date) == Self.planned())
        let silent = Self.timeline(Self.snapshot(advice: nil))
        #expect(Self.line(silent, at: Self.now)?.words.line == "High energy until 2:45 PM")
        #expect(Self.line(silent, at: Fixture.at(hour: 14.7))?.words.line == "Low energy until 5:15 PM")
        #expect(Self.line(silent, at: Fixture.at(hour: 17.2))?.words.line == "Medium energy today")
    }

    @Test("A placeholder keeps its own words: no line, nothing to touch")
    func placeholders() {
        let timeline = Self.timeline()
        #expect(timeline.entries.last?.placeholder == .stale && timeline.entries.last?.line == nil)
        let locked = SceneWidgetTimeline.locked(at: Self.now).withWords(tap: Self.tapped(), size: "small", calendar: Self.calendar, language: .en)
        #expect(locked == SceneWidgetTimeline.locked(at: Self.now))
        // A session before there is any picture: the sketch says the session (until later on 25 December 2026 "Waiting on sleep data", over
        // somebody who reads) and has nothing to add.
        let session = SceneWidgetPlanner
            .sessionWithoutSceneTimeline(focus: SceneWidgetFocus(kind: .reading, start: Self.now), now: Self.now)
            .withWords(tap: nil, size: "small", calendar: Self.calendar, language: .en)
        #expect(session.entries.first?.line == WidgetLine(words: WidgetFacts.Words(line: "Focusing")))
    }

    @Test("While a focus session runs the line follows it from stretch to stretch, in the morning too, and the day's line comes back after it")
    func aFocusSession() {
        let start = Fixture.at(hour: 10)
        let day = Self.snapshot(posture: .reading, ageSetAt: Fixture.at(hour: 7))
        let snapshot = SceneSnapshot(
            base: day.base, generatedAt: start, weatherTimeline: day.weatherTimeline, postureTimeline: Fixture.readingPostures(from: start),
            eveningEntryAt: day.eveningEntryAt, ageLineUntil: nil, eveningSubtitle: "", eveningAdvice: nil, figureAgeSetAt: day.figureAgeSetAt
        )
        let focus = SceneWidgetFocus(kind: .reading, start: start)
        let timeline = Self.timeline(snapshot, focus: focus)
        let said: [(minutes: Double, line: String)] = [
            (6, "Focus until 10:40 AM"), (39.9, "Focus until 10:40 AM"), (40, "Walk until 10:45 AM"), (45, "Focus until 11:25 AM"),
            (85, "Walk until 11:30 AM"), (180, "Take a 25-min walk"),
        ]
        for (minutes, line) in said {
            #expect(Self.line(timeline, at: Fixture.minutes(minutes, after: start))?.words == WidgetFacts.Words(line: line), "\(minutes)")
        }
        // The morning ends within a stretch: no line changes, so there is no entry.
        #expect(!timeline.entries.map(\.date).contains(Fixture.at(hour: 11)))
        let answer = WidgetFacts.Words(line: "Focus until 10:40 AM", energy: "High energy", recovery: "7-night recovery: low")
        #expect(Self.line(timeline, at: Self.now)?.answer == answer)
        let touched = Self.timeline(snapshot, focus: focus, tap: Self.tapped())
        #expect(touched.entries.first?.line == WidgetLine(words: answer), "and the app opens on its headline, the session")
        // The picture was made before the session: the words name it and no end, which no entry would take back.
        for (kind, line) in [(FocusKind.reading, "Focusing"), (.exercise, "Exercising")] {
            let early = Self.timeline(day, focus: SceneWidgetFocus(kind: kind, start: start))
            let during = early.entries.filter { $0.date < start.addingTimeInterval(kind.timeout) }
            #expect(!during.isEmpty && during.allSatisfy { $0.line?.words.line == line }, "\(line)")
            #expect(Self.line(early, at: start.addingTimeInterval(kind.timeout))?.words.line == "Take a 25-min walk")
        }
    }

    @Test("The hint stands under every line at rest, last night's too, until three touches were answered, and never under an answer")
    func theHint() {
        let morning = Self.snapshot(ageSetAt: Fixture.at(hour: 7))
        for snapshot in [Self.snapshot(), morning] {
            func shows(_ tap: WidgetTap?) -> Bool? { Self.line(Self.timeline(snapshot, tap: tap), at: Self.now)?.showsHint }
            #expect(shows(nil) == true)
            #expect(shows(Self.tapped(at: Fixture.at(hour: 9), taught: 2)) == true)
            #expect(shows(Self.tapped(at: Fixture.at(hour: 9), taught: 3)) == false)
            #expect(shows(Self.tapped()) == false, "an answer")
        }
    }

    // MARK: - A touch

    /// What the control draws with the touch itself is what the timeline WidgetKit asks for after it says.
    @Test("After a touch: the answer it promised for ten seconds with nothing to touch, then the line at rest again")
    func afterATouch() throws {
        let promised = try #require(Self.line(Self.timeline(), at: Self.now)?.answer)
        #expect(promised == WidgetFacts.Words(
            line: "5,800 steps a day, goal 8,000", energy: "High energy", recovery: "7-night recovery: low"
        ))
        let tap = try #require(WidgetTap.touched(nil, size: "small", at: Self.now))
        let asked: Date = Self.now.addingTimeInterval(0.4)
        let timeline = Self.timeline(tap: tap, now: asked)
        let answer = try #require(timeline.entries.first)
        #expect(answer.date == asked)
        #expect(answer.line == WidgetLine(words: promised), "no control, no hint; a walk is Home's own headline")
        let back = timeline.entries[1]
        #expect(back.date == Self.now.addingTimeInterval(10))
        #expect(back.parameters == answer.parameters, "the picture stays")
        #expect(back.line == WidgetLine(words: WidgetFacts.Words(line: "Take a 25-min walk"), answer: promised, showsHint: true))
        // That entry is the only one the touch adds.
        #expect(timeline.entries.map(\.date) == [asked, back.date] + Self.planned().dropFirst())
        #expect(Self.line(Self.timeline(language: .zhHans), at: Self.now)?.answer?.energy == "精力充足")
    }

    /// An outside review of 25 December 2026: the answer arrived as another element and was gone after ten seconds.
    @Test("VoiceOver reads the line and the whole answer at once, each word once, and while the answer stands its words")
    func whatIsSpoken() {
        #expect(Self.line(Self.timeline(), at: Self.now)?.spoken(.en)
            == "Take a 25-min walk. 5,800 steps a day, goal 8,000. High energy. 7-night recovery: low")
        let morning = Self.snapshot(ageSetAt: Fixture.at(hour: 7))
        #expect(Self.line(Self.timeline(morning), at: Self.now)?.spoken(.en)
            == "Slept 5h 50m, so you look old. Slept 5h 50m, usually 7h 36m. High energy. 7-night recovery: low")
        #expect(Self.line(Self.timeline(morning, language: .zhHans), at: Self.now)?.spoken(.zhHans)
            == "睡了 5 小时 50，显老。睡了 5 小时 50，平常 7 小时 36。精力充足。近 7 晚恢复：偏低")
        // A line that a touch leaves is not read twice.
        let late = Self.snapshot(ageSetAt: Fixture.at(hour: 7), cause: .lateBedtime)
        #expect(Self.line(Self.timeline(late), at: Self.now)?.spoken(.en)
            == "Late to bed, so you look old. High energy. 7-night recovery: low")
        let answered = Self.timeline(tap: Self.tapped(), now: Self.now.addingTimeInterval(1)).entries.first?.line
        #expect(answered?.spoken(.en) == "5,800 steps a day, goal 8,000. High energy. 7-night recovery: low")
        #expect(WidgetLine(words: WidgetFacts.Words(line: "Waiting on sleep data")).spoken(.en) == "Waiting on sleep data")
    }

    @Test("While the answer stands the app opens on what the line at rest was about")
    func whereTheAppOpens() {
        func about(_ snapshot: SceneSnapshot) -> WidgetFacts.Part? {
            Self.line(Self.timeline(snapshot, tap: Self.tapped(), now: Self.now.addingTimeInterval(1)), at: Self.now.addingTimeInterval(1))?.about
        }
        #expect(about(Self.snapshot(ageSetAt: Fixture.at(hour: 7))) == .person, "last night")
        #expect(about(Self.snapshot(advice: .easyDay)) == .recovery)
        #expect(about(Self.snapshot(advice: nil)) == .energy)
        #expect(about(Self.snapshot()) == nil, "a walk: Home's headline says it")
        #expect(Self.line(Self.timeline(Self.snapshot(ageSetAt: Fixture.at(hour: 7))), at: Self.now)?.about == nil, "nothing was asked yet")
    }

    @Test("A touch belongs to its size: the other widget keeps its line and its entries")
    func theOtherSize() {
        let touched = Self.timeline(tap: Self.tapped(taught: 3), size: "medium")
        let untouched = Self.timeline(tap: WidgetTap(size: "", at: .distantPast, taught: 3), size: "medium")
        #expect(touched == untouched)
        #expect(Self.line(touched, at: Self.now)?.answer != nil)
    }

    @Test("An old touch adds no entry, and one at the end of the day ends with it")
    func noEntryForNothing() {
        let hours = Self.timeline(tap: Self.tapped(at: Fixture.at(hour: 8)))
        #expect(hours.entries.map(\.date) == Self.timeline().entries.map(\.date))
        let late = Fixture.at(day: 1, hour: 4).addingTimeInterval(-6)
        let night = Self.timeline(tap: Self.tapped(at: late), now: late.addingTimeInterval(1))
        #expect(night.entries.map(\.date) == [late.addingTimeInterval(1), Fixture.at(day: 1, hour: 4)])
        #expect(night.entries.last?.placeholder == .stale)
    }

    // MARK: - The morning

    @Test("The line is last night until eleven, with an entry there, and then Home's sentence")
    func theMorning() {
        let timeline = Self.timeline(Self.snapshot(ageSetAt: Fixture.at(hour: 7)))
        let eleven = Fixture.at(hour: 11)
        #expect(timeline.morningEnds == eleven)
        #expect(timeline.entries.map(\.date) == (Self.planned() + [eleven]).sorted())
        let morning = Self.line(timeline, at: Self.now)
        #expect(morning?.words.line == "Slept 5h 50m, so you look old")
        #expect(morning?.answer?.line == "Slept 5h 50m, usually 7h 36m")
        let day = Self.line(timeline, at: eleven)
        #expect(day?.words.line == "Take a 25-min walk" && day?.answer?.line == "5,800 steps a day, goal 8,000")
        let answered = Self.timeline(Self.snapshot(ageSetAt: Fixture.at(hour: 7)), tap: Self.tapped(), now: Self.now.addingTimeInterval(1))
        #expect(answered.entries.first?.line == WidgetLine(
            words: WidgetFacts.Words(line: "Slept 5h 50m, usually 7h 36m", energy: "High energy", recovery: "7-night recovery: low"), about: .person
        ))
    }

    @Test("Eleven o'clock has no entry of its own where the line does not change at it, once it has passed, or in a snapshot without the age's time")
    func noEntryForTheMorning() {
        let plain = Self.planned()
        for snapshot in [
            Self.snapshot(ageSetAt: Fixture.at(hour: 7), cause: .unwell), Self.snapshot(ageSetAt: Fixture.at(hour: 7), age: .middle, cause: .travel),
            Self.snapshot(ageSetAt: nil),
        ] {
            let timeline = Self.timeline(snapshot)
            #expect(timeline.entries.map(\.date) == plain)
            #expect(Self.line(timeline, at: Self.now)?.words.line == "Take a 25-min walk")
        }
        let afternoon = Self.timeline(Self.snapshot(ageSetAt: Fixture.at(hour: 7)), now: Fixture.at(hour: 12))
        #expect(afternoon.morningEnds == nil)
        #expect(afternoon.entries.first?.line?.words.line == "Take a 25-min walk")
        // A day that began at two in the afternoon has its morning until four.
        let late = Self.timeline(Self.snapshot(ageSetAt: Fixture.at(hour: 14)), now: Fixture.at(hour: 14.5))
        #expect(late.morningEnds == Fixture.at(hour: 16))
        #expect(late.entries.first?.line?.words.line == "Slept 5h 50m, so you look old")
        #expect(Self.line(late, at: Fixture.at(hour: 16))?.words.line == "Take a 25-min walk")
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
