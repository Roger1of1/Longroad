import Foundation
import SceneEngine
import SceneRendering
import VitalsCore

/// The Home Screen widget's timeline with him alive in it (26 December 2026, D-UI-31;
/// docs/plans/2026-12-26-picture-alone-and-living-widget.md, 4.3 and 4.4): every picture the app's snapshot gives (`SceneWidgetTimeline`)
/// with the minutes he plays while it stands (`DrawnFigureProgramme`), his answer to a touch among them.
///
/// **It never waits for the app.** It ends within `DrawnFigureTimeline.renewal`, asks for the next one then, and goes on by itself where the
/// system is late: its last minute can follow itself, and for a day on the light, the app's pictures and the hours of his day come on
/// time, each with a minute of its own that can follow itself (`DrawnFigureNews`): he sits before he sleeps, waits for a new day and is up in
/// the morning, whoever asks. An entry stands at every start of a UTC day after it (`DrawnFigureTimeline.anchorDates`).
///
/// **It goes on where the last one was.** The widget keeps what it gave the system (`DrawnFigureRecord`), so a timeline asked for in the middle of
/// a scene, or because a finger touched him, begins with the very minute that is on the screen.
///
/// Pure: the clock, the calendar, the table and the record come from outside.
public struct DrawnFigureLife: Sendable, Equatable {
    /// One entry: the picture round him, and what he does in it.
    public struct Entry: Sendable, Equatable {
        public let scene: SceneWidgetEntry
        public let minute: DrawnFigureMinute
        /// What a finger finds in the same moment: he looks at us (`DrawnFigureLooks`). nil: nothing but the strokes over him.
        public let looks: DrawnFigureLooks?
        /// He stands still in the picture due at this tenth of the minute, the one the entry after it goes on from: the first second of a
        /// timeline the widget has not drawn moving lately (`DrawnFigureTimeline.warmUp`). nil: he moves.
        public let holds: Int?

        public init(scene: SceneWidgetEntry, minute: DrawnFigureMinute, looks: DrawnFigureLooks? = nil, holds: Int? = nil) {
            self.scene = scene
            self.minute = minute
            self.looks = looks
            self.holds = holds
        }

        public var date: Date { scene.date }
    }

    /// What a tester has chosen in the Internal build's Settings; the default is his day as it is.
    public struct Choice: Sendable, Equatable {
        /// Always this age and what he does on the whole.
        public var mood: DrawnFigureMood?
        /// Only this scene, every few minutes.
        public var scene: String?
        public var hasScenes = true
        public var hasBlinks = true
        /// Out of which postures he looks at a finger in the same moment.
        public var looks: Looks = .all

        /// Everywhere; only where he keeps still, so that no timer counts in the state a touch brings; nowhere.
        public enum Looks: Sendable, Equatable { case all, still, none }

        public init(mood: DrawnFigureMood? = nil, scene: String? = nil, hasScenes: Bool = true, hasBlinks: Bool = true, looks: Looks = .all) {
            self.mood = mood
            self.scene = scene
            self.hasScenes = hasScenes
            self.hasBlinks = hasBlinks
            self.looks = looks
        }

        /// Out walking at every hour of the day and the night: the gallery's picture, and the Internal build's touch test, which has to do the same
        /// whenever a Mac films it.
        public static func walking(_ age: FigureAgeLevel) -> Choice { Choice(mood: DrawnFigureMood(age: age, posture: .walk)) }
    }

    /// How much a timeline holds at the most. (What one of its entries may hold: `DrawnFigureMinute.textsAtMost`, `isLight`.)
    struct Room: Sendable, Equatable {
        /// The texts of all its entries. The system keeps every one of them drawn, in one file, at 3 to 5 KB a text (`timeline-archives.txt` of the
        /// simulator check), and the widget's process has some 30 MB to make it in; how much a phone takes nobody says. A day out walking was
        /// 2,400 to 3,000 texts until 29 December 2026, when the widget stood still on Roger's phone, and the simulator, where he only waited for a
        /// day, had never been given more than 1,600; the widget that did move there, on 18 December, came to about 1,000. Where the day is more
        /// than this its last parts go, and the next timeline is asked for sooner.
        let texts: Int
        /// The parts of his day with their scenes.
        let parts: Int
        /// After them, for a system that is late: the changes of the day that come with a minute of their own.
        let later: Int

        static func of(_ weight: DrawnFigureWeight) -> Room {
            switch weight {
            case .whole: Room(texts: 1_200, parts: 6, later: 6)
            case .light: Room(texts: 600, parts: 3, later: 2)
            }
        }
    }

    /// The most parts in a timeline that a finger asked for, and the most changes after them: the phone has to draw it before anyone sees him answer.
    static let partsAtMostTouched = 4
    static let laterAtMostTouched = 4
    /// A timeline that is too much is made shorter, down to this, or the system would be asked for the next one all day long; and where that is not
    /// enough, down to a third of it with less of what follows.
    static let lastsAtLeast: TimeInterval = 900
    static let shortestLasts: TimeInterval = 300
    /// The most times that he goes to another posture by himself after the parts, which takes an entry more; and until how long after the next timeline
    /// is due, where there is room for it and where there is not. Later nobody is likely to be looking, and a way there is as heavy as any minute.
    static let waysAtMost = 1
    static let waysWithin: TimeInterval = 3_600
    static let shortestWaysWithin: TimeInterval = 300
    /// The most entries that move: all of these, and the starts of the UTC days, one before the last of them and two after it.
    public static let entriesAtMost: Int = {
        let room: Room = .of(.whole)
        return room.parts + room.later + waysAtMost + 1 + DrawnFigureTimeline.anchorDays
    }()
    /// A touch older than this (seconds) is not answered any more: he would wave at nobody.
    static let forgotten: TimeInterval = 30
    /// How long a widget that has just come, or come with a new build, is new (seconds): somebody is looking at it now, at whatever hour, so he
    /// is up and out walking (29 December 2026; Roger looked at the new Beta in the evening and saw nobody move).
    static let newFor: TimeInterval = 3_600

    public let entries: [Entry]
    /// When the widget asks for its next timeline.
    public let reload: Date
    /// Which touch in a row this timeline answers; nil: none.
    public let answers: Int?
    public let record: DrawnFigureRecord

    /// - `timeline`: the pictures, as this widget shows them (`SceneWidgetTimeline.alone`).
    /// - `age`: how old he looks in a picture; nil: the body Home draws without an age, the child. A picture that waits has none.
    /// - `record`: what the widget gave the system last, if it was this build.
    /// - `touch`: the last touch on the widget of this size.
    /// - `weight`: how much of his day the system is given at once; less than all of it where the last timeline was too much for the phone.
    /// - `since`: when the widget came to the Home Screen, or this build of it; nil: long ago.
    /// nil: he cannot be drawn at all.
    public init?(
        _ timeline: SceneWidgetTimeline, clips table: DrawnFigureClips, calendar: Calendar, language: CopyLanguage, now: Date, build: String,
        record: DrawnFigureRecord? = nil, touch: WidgetTouch? = nil, choice: Choice = Choice(), weight: DrawnFigureWeight = .whole,
        since: Date? = nil, age: (SceneWidgetEntry) -> FigureAgeLevel?
    ) {
        guard let first = timeline.entries.first else { return nil }
        let clips: DrawnFigureClips = table.playing(choice)
        // (What a tester has picked is played as heavy as it is.)
        let programme = DrawnFigureProgramme(
            clips: clips, calendar: calendar, spell: choice.scene == nil ? DrawnFigureProgramme.spell : Self.testersSpell,
            isLight: weight == .light && choice.scene == nil
        )
        let room: Room = .of(weight)
        let day = DrawnFigureDayClock(
            timeline: timeline, day: clips.day, calendar: calendar, newUntil: since?.addingTimeInterval(Self.newFor)
        )
        func picture(at date: Date) -> SceneWidgetEntry { timeline.picture(at: date) ?? first }
        /// While he waits for the day he stays who he was. With no picture at all (a new install, everything deleted) nothing is known of him,
        /// and where the trial has ended and nothing is bought nothing of the last day may show, his age neither (D-UI-34, 28 December 2026):
        /// there he is the one Home draws without an age, on its locked page too.
        func level(at date: Date) -> FigureAgeLevel {
            let shown: SceneWidgetEntry = picture(at: date)
            switch shown.placeholder {
            case nil:
                return age(shown) ?? .child
            case .noScene, .locked:
                return .child
            case .stale, .needsAppUpdate, .unavailable:
                let last: SceneWidgetEntry? = timeline.entries.last { $0.placeholder == nil && $0.date <= date }
                return last.map { age($0) ?? .child } ?? record?.age ?? .child
            }
        }
        func mood(at date: Date) -> DrawnFigureMood {
            choice.mood ?? DrawnFigureMood(
                picture(at: date), age: level(at: date), isEvening: day.isEvening(date), isAsleep: day.isAsleep(date), isNew: day.isNew(date),
                clips: clips
            )
        }

        let start: Int = DrawnFigureMinute.tenths(at: now)
        let end: Date = now.addingTimeInterval(DrawnFigureTimeline.renewal)
        let changes: [Date] = timeline.entries.map(\.date) + day.changes(from: now, until: end)
        var moments: [DrawnFigureProgramme.Moment] = [DrawnFigureProgramme.Moment(at: start, mood: mood(at: now))]
        for date in Set(changes).filter({ $0 > now && $0 < end }).sorted() {
            moments.append(DrawnFigureProgramme.Moment(at: DrawnFigureMinute.tenths(at: date), mood: mood(at: date)))
        }

        var shown: DrawnFigureProgramme.Part? = record.flatMap { $0.build == build ? $0.part(at: start, clips: clips) : nil }
        var answers: Int?
        var isTouched = false
        let isNew: Bool = touch.map { $0.at <= now && now < $0.at.addingTimeInterval(Self.forgotten) } ?? false
        if let touch, isNew, record?.answered != DrawnFigureMinute.tenths(at: touch.at), let here = moments.first?.mood {
            isTouched = true
            let before: DrawnFigureProgramme.Part? = shown
                ?? programme.course(from: start, until: start + 1, moments: moments, atMost: 1).parts.first
            let answer: DrawnFigureProgramme.Part? = before.flatMap { part in
                programme.answer(
                    row: clips.touch.answer(row: touch.row, earlier: touch.earlier), touched: DrawnFigureMinute.tenths(at: touch.at), now: start,
                    shown: part, mood: here
                )
            }
            if answer != nil { answers = touch.row }
            shown = answer ?? before
        }
        var course: DrawnFigureProgramme.Course = programme.course(
            from: start, until: DrawnFigureMinute.tenths(at: end), moments: moments, shown: shown,
            laid: record.flatMap { $0.build == build ? $0.ends : nil }, atMost: isTouched ? min(room.parts, Self.partsAtMostTouched) : room.parts
        )
        // A part begins a second before the moment it is for.
        let lead: Int = DrawnFigureProgramme.lead
        /// What there is to see from the tenth `at` on.
        func news(_ at: Int) -> DrawnFigureNews {
            let moment: Date = DrawnFigureMinute.date(tenths: at + lead)
            let light = SceneDaylight(at: moment, calendar: calendar)
            return DrawnFigureNews(at: at, mood: mood(at: moment), picture: picture(at: moment), light: light)
        }
        func reload(after course: DrawnFigureProgramme.Course) -> Date {
            DrawnFigureTimeline.reloadDate(
                timeline.policy, ends: DrawnFigureMinute.date(tenths: course.ends), placeholder: picture(at: now).placeholder != nil, now: now
            )
        }
        /// The parts of `course`, and after its last one his day for a system that is late: at most `later` news of it, and a way there until
        /// `within` seconds after the system is to come.
        func whole(_ course: DrawnFigureProgramme.Course, later atMost: Int, within: TimeInterval) -> [DrawnFigureProgramme.Part] {
            guard let last = course.parts.last else { return [] }
            let here: DrawnFigurePosture = last.minute.posture(at: DrawnFigureProgramme.turn)
            // (A course may end in the middle of a scene that comes once, while he sits by the road or strolls about: he still goes back when it is
            // over.)
            let back: [Int] = here == mood(at: DrawnFigureMinute.date(tenths: last.at + lead)).posture ? [] : [course.ends]
            let turns: [Int] = Self.turns(of: timeline, day: day, after: last.at, calendar: calendar)
            let new: [DrawnFigureNews] = DrawnFigureNews.kept(turns.map(news), after: news(last.at), atMost: atMost - back.count)
            let over: Date = DrawnFigureMinute.date(tenths: new.last?.at ?? last.at)
            let anchors: [Int] = DrawnFigureTimeline.anchorDates(after: last.date, last: over).map { DrawnFigureMinute.tenths(at: $0) }
            let later: [DrawnFigureProgramme.Moment] = Set(back + new.map(\.at) + anchors).sorted().map { at in
                DrawnFigureProgramme.Moment(at: at, mood: mood(at: DrawnFigureMinute.date(tenths: at + lead)))
            }
            let until: Int = DrawnFigureMinute.tenths(at: reload(after: course).addingTimeInterval(within))
            return course.parts + programme.goesOn(from: here, at: later, ways: Self.waysAtMost, until: until)
        }
        var parts: [DrawnFigureProgramme.Part] = []
        func isTooMuch() -> Bool { parts.reduce(0) { $0 + $1.minute.texts } > room.texts }
        /// As much of the course as there is room for, and no less than `lasts` seconds of it.
        func fill(later: Int, within: TimeInterval, lasts: TimeInterval) {
            let least: Int = DrawnFigureMinute.tenths(at: now.addingTimeInterval(lasts))
            parts = whole(course, later: later, within: within)
            while isTooMuch(), let shorter = course.shorter, shorter.ends >= least {
                course = shorter
                parts = whole(course, later: later, within: within)
            }
        }
        let later: Int = isTouched ? min(room.later, Self.laterAtMostTouched) : room.later
        fill(later: later, within: Self.waysWithin, lasts: isTouched ? 0 : Self.lastsAtLeast)
        if isTooMuch() { fill(later: min(later, Self.laterAtMostTouched), within: Self.shortestWaysWithin, lasts: isTouched ? 0 : Self.shortestLasts) }
        guard !parts.isEmpty else { return nil }

        /// The picture that stands in `part`, with him in the posture the minute has him in there.
        func entry(_ part: DrawnFigureProgramme.Part) -> Entry {
            let moment: Date = DrawnFigureMinute.date(tenths: part.at + lead)
            let posture: DrawnFigurePosture = part.minute.posture(at: part.at)
            let words: String = timeline.spoken(at: moment, calendar: calendar, language: language)
            return Entry(
                scene: picture(at: moment).with(posture: posture.onHome, at: part.date, spoken: words), minute: part.minute,
                looks: DrawnFigureLooks(part.minute, clips: clips)
            )
        }
        var entries: [Entry] = parts.map(entry)
        // Nothing of it moved lately (just installed, just added): the picture he goes on from stands for a second.
        if DrawnFigureTimeline.startsStill(last: record.map { ($0.build, $0.date) }, build: build, now: now), let first = entries.first {
            let moving: Date? = DrawnFigureTimeline.movingFrom(first: first.date, next: entries.dropFirst().first?.date, now: now)
            let from: Date = moving ?? entries.dropFirst().first?.date ?? now
            entries[0] = Entry(scene: first.scene, minute: first.minute, holds: DrawnFigureMinute.tenth(at: from))
            if let moving {
                let scene: SceneWidgetEntry = first.scene.with(posture: first.scene.parameters.posture, at: moving, spoken: first.scene.spoken)
                entries.insert(Entry(scene: scene, minute: first.minute, looks: first.looks), at: 1)
            }
        }
        self.entries = entries
        self.answers = answers
        self.reload = reload(after: course)
        self.record = DrawnFigureRecord(
            build: build, at: start, parts: parts, ends: course.ends, answered: touch.map { DrawnFigureMinute.tenths(at: $0.at) }
        )
    }

    /// The turns of the minute in the day after the tenth `last` at which something may be new: the app's pictures, the hours of his day, and the end
    /// of the dawn in the morning after those pictures. (A picture later than that is a trial that ends some day; by then he is asked for again.)
    private static func turns(of timeline: SceneWidgetTimeline, day: DrawnFigureDayClock, after last: Int, calendar: Calendar) -> [Int] {
        let from: Date = DrawnFigureMinute.date(tenths: last)
        let until: Date = from.addingTimeInterval(DrawnFigureTimeline.day)
        let pictures: [Date] = timeline.entries.map(\.date).filter { $0 < until }
        let lights: [Date] = SceneDaylight.moments(after: pictures.last ?? from, before: until, calendar: calendar)
        let dawn: Date? = lights.first { SceneDaylight(at: $0, calendar: calendar) == .day }
        let dates: [Date] = pictures + day.changes(from: from, until: until) + [dawn].compactMap { $0 }
        let turns: [Int] = dates.map { date in
            DrawnFigureProgramme.nextTurn(DrawnFigureMinute.tenths(at: date) - DrawnFigureProgramme.lead)
        }
        return Set(turns).filter { $0 > last }.sorted()
    }

    /// A tester's scene comes every three minutes.
    private static let testersSpell = 3 * DrawnFigureMinute.frames
}

// MARK: - What the day has him do

extension DrawnFigureMood {
    /// What he is like in `picture`. Not a gesture says anything the day does not: he runs in a workout, gets his breath back after it, sits by the
    /// road where the day has him rest (`PostureMapper`: after a workout, on a very low morning, before bed) and late in the evening, and is
    /// out walking at every other hour he is up. A posture he has no drawing of is the next one that is true.
    ///
    /// **Tired he walks too, and while he waits for the day** (29 December 2026; Roger, Beta 2905.2 on the phone: "完全就是静止不动的"): until then a
    /// tired day had him stand and a day without data had him sit, and what moved was his eyelids. That he is tired his yawns say, and the sits
    /// he takes. Home keeps `SceneParameters.walkingByDay(focusActive:)`, by which a tired body stays where it is. Where the trial has ended he
    /// does not walk on: he sits there and waits (D-UI-34).
    ///
    /// `isNew`: the widget has just come, and he is up and out walking whatever the hour, on a day for resting too (`DrawnFigureLife.newFor`).
    init(_ picture: SceneWidgetEntry, age: FigureAgeLevel, isEvening: Bool, isAsleep: Bool, isNew: Bool = false, clips: DrawnFigureClips) {
        func drawn(_ posture: DrawnFigurePosture, else other: DrawnFigurePosture) -> DrawnFigurePosture {
            clips.held(age, posture) == nil ? other : posture
        }
        let parameters: SceneParameters = picture.parameters
        let band: SpiritBand = parameters.figureEnergyBand
        let posture: DrawnFigurePosture
        if picture.focusActive {
            posture = Self.posture(parameters.posture)
        } else if isAsleep, !isNew {
            posture = .sleep
        } else if (isEvening && !isNew) || picture.placeholder == .locked {
            posture = .seat
        } else if picture.placeholder != nil {
            posture = .walk
        } else if parameters.recovering {
            posture = .knees
        } else {
            posture = isNew && parameters.posture == .resting ? .walk : Self.byDay(parameters.posture)
        }
        switch posture {
        case .sleep: self.init(age: age, posture: drawn(.sleep, else: .seat), isTired: false)
        case .knees: self.init(age: age, posture: drawn(.knees, else: .stand), isTired: false)
        case .run: self.init(age: age, posture: drawn(.run, else: .walk), isTired: false)
        case .walk, .stand, .seat, .faceWalk, .faceStand, .faceSeat:
            self.init(age: age, posture: posture, isTired: picture.placeholder == nil && band != .high && band != .steady)
        }
    }

    private static func posture(_ posture: Posture) -> DrawnFigurePosture {
        switch posture {
        case .walking: .walk
        case .running: .run
        case .standing: .stand
        case .reading, .resting: .seat
        }
    }

    /// Whoever stands or reads is out walking here.
    private static func byDay(_ posture: Posture) -> DrawnFigurePosture {
        switch posture {
        case .standing, .walking, .reading: .walk
        case .running: .run
        case .resting: .seat
        }
    }
}

extension DrawnFigurePosture {
    /// The posture of Home's picture that he is in: his shadow on the road is that one's.
    var onHome: Posture {
        switch self {
        case .walk, .faceWalk: .walking
        case .run: .running
        case .stand, .knees, .faceStand: .standing
        case .seat, .sleep, .faceSeat: .resting
        }
    }
}

/// When it is evening and when he sleeps, by the clock where the phone is.
struct DrawnFigureDayClock {
    let calendar: Calendar
    private let day: DrawnFigureDay
    private let bedtime: Date?
    private let settled: Date?
    private let newUntil: Date?

    init(timeline: SceneWidgetTimeline, day: DrawnFigureDay, calendar: Calendar, newUntil: Date? = nil) {
        self.calendar = calendar
        self.newUntil = newUntil
        self.day = day
        self.bedtime = timeline.bedtime
        self.settled = timeline.settledAt
    }

    /// Whether the widget has only just come (`DrawnFigureLife.newFor`).
    func isNew(_ date: Date) -> Bool { newUntil.map { date < $0 } ?? false }

    /// From an hour before the usual bedtime where the picture knows it, else from `evening` on, until it is morning.
    func isEvening(_ date: Date) -> Bool {
        let hour: Int = calendar.component(.hour, from: date)
        guard let bedtime else { return hour >= day.evening || hour < day.morning }
        return hour < day.morning || isSince(bedtime.addingTimeInterval(-Self.beforeBed), date)
    }

    /// From the usual bedtime where the picture knows it, else from `night`, until `morning`, or until the day's new picture is there, if that
    /// is earlier (from the hour on at which the old one ends).
    func isAsleep(_ date: Date) -> Bool {
        let hour: Int = calendar.component(.hour, from: date)
        if hour < day.morning, let settled, settled <= date, calendar.isDate(settled, inSameDayAs: date),
           calendar.component(.hour, from: settled) >= WidgetCoreConstants.horizonHour {
            return false
        }
        guard let bedtime else { return hour >= day.night || hour < day.morning }
        return isSince(bedtime, date)
    }

    /// Whether the last of the days' `moment`s has gone by at `date`, and he has not got up since.
    private func isSince(_ moment: Date, _ date: Date) -> Bool {
        let since: TimeInterval = date.timeIntervalSince(moment)
        let last: Date = date.addingTimeInterval((since / Self.day).rounded(.down) * Self.day - since)
        guard let morning = calendar.date(bySettingHour: day.morning, minute: 0, second: 0, of: date) else { return false }
        let woke: Date = calendar.component(.hour, from: date) < day.morning ? morning.addingTimeInterval(-Self.day) : morning
        return last > woke
    }

    private static let day: TimeInterval = 86_400
    /// How long before the usual bedtime he sits down.
    private static let beforeBed: TimeInterval = 3_600

    /// The moments between the two dates at which one of these may change.
    func changes(from start: Date, until end: Date) -> [Date] {
        var found: [Date] = [newUntil].compactMap { $0 }
        for moment in bedtime.map({ [$0.addingTimeInterval(-Self.beforeBed), $0] }) ?? [] {
            let days: Double = (start.timeIntervalSince(moment) / Self.day).rounded(.up)
            found.append(moment.addingTimeInterval(days * Self.day))
        }
        var midnight: Date = calendar.startOfDay(for: start)
        while midnight < end {
            for hour in [day.morning, day.evening, day.night] {
                if let date = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: midnight) { found.append(date) }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: midnight), next > midnight else { break }
            midnight = next
        }
        return found.filter { $0 > start && $0 < end }
    }
}

extension DrawnFigureClips {
    /// The table with what a tester has switched off left out.
    func playing(_ choice: DrawnFigureLife.Choice) -> DrawnFigureClips {
        guard choice != DrawnFigureLife.Choice() else { return self }
        var scenes: [DrawnFigureScene] = choice.hasScenes && (choice.mood == nil || choice.scene != nil) ? self.scenes : []
        if let name = choice.scene {
            scenes = scenes.filter { $0.name == name }.map { scene in
                DrawnFigureScene(name: scene.name, on: scene.on, ages: scene.ages, once: scene.once, steps: scene.steps)
            }
        }
        let looks: [DrawnFigurePosture: DrawnFigurePosture] = looks.filter { posture, _ in
            switch choice.looks {
            case .all: true
            case .still: clips.contains { $0.key.action == posture.action && $0.value.kind == .rest }
            case .none: false
            }
        }
        return DrawnFigureClips(
            pxPerUnit: pxPerUnit, scale: scale, trains: trains, twice: twice, holds: holds, clips: clips, scenes: scenes, answers: answers,
            rests: choice.hasBlinks ? rests : [:], looks: looks, day: day, touch: touch, leftOut: leftOut
        )
    }
}

// MARK: - A system that is late

/// What there is to see from the tenth `at` on, after the parts of a timeline that have scenes: what he does, the light, the picture round him.
/// The system may come for the next timeline hours after it was asked to, and until then the evening, the night and the morning are in the
/// one it has: those of them that are new to the eye, and no more than it can bear.
struct DrawnFigureNews: Sendable, Equatable {
    /// What is new, the least first: something of the picture, how light it is, whether it is painted as by day or as at night, he.
    enum Kind: Int, Sendable { case picture, light, night, himself }

    let at: Int
    let mood: DrawnFigureMood
    let picture: SceneWidgetEntry
    let light: SceneDaylight

    /// What is new beside `before`: he (or what he waits for, which VoiceOver says), the night, the light, or something of the picture; nil:
    /// nothing that is drawn or said.
    func kind(after before: DrawnFigureNews) -> Kind? {
        if mood.posture != before.mood.posture || mood.age != before.mood.age || picture.placeholder != before.picture.placeholder {
            return .himself
        }
        if light.paintsNight != before.light.paintsNight { return .night }
        if light != before.light { return .light }
        // What he does in the app's own picture is not what he does here.
        let other: SceneParameters = before.picture.parameters
        return picture.parameters.replacing(posture: other.posture) == other ? nil : .picture
    }

    /// Those of `news`, in their order, that are new beside the one before them, at most `atMost`. Where there are more the least goes first; of two
    /// alike the one that is missed for the shorter time, until the next one brings what it had.
    static func kept(_ news: [DrawnFigureNews], after first: DrawnFigureNews, atMost: Int) -> [DrawnFigureNews] {
        var kept: [DrawnFigureNews] = news
        /// By the moment of the one that follows: since when the ones left out before it are missed.
        var missed: [Int: Int] = [:]
        while true {
            var left: [DrawnFigureNews] = []
            var kinds: [Int] = []
            for one in kept {
                guard let kind = one.kind(after: left.last ?? first) else { continue }
                left.append(one)
                kinds.append(kind.rawValue)
            }
            kept = left
            guard kept.count > max(atMost, 0) else { return kept }
            var least: (index: Int, kind: Int, time: Int)?
            for (index, one) in kept.enumerated() {
                let since: Int = missed[one.at] ?? one.at
                let time: Int = index + 1 < kept.count ? kept[index + 1].at - since : .max
                if let found = least, (found.kind, found.time) <= (kinds[index], time) { continue }
                least = (index, kinds[index], time)
            }
            guard let least else { return kept }
            if least.index + 1 < kept.count {
                let gone: Int = kept[least.index].at
                missed[kept[least.index + 1].at] = missed[gone] ?? gone
            }
            kept.remove(at: least.index)
        }
    }
}

// MARK: - What the widget gave the system

/// The parts of his day a widget of one kind and size gave the system last, every entry of them, how far that timeline laid his day, and the
/// last touch he answered: kept in the App Group's Caches (`DrawnFigureRecords`, in the widget), so that the next timeline goes on from what is
/// on the screen, whenever the system comes for it. Nothing of the person's day but which clip plays when, the night's among them, and how
/// old he looks; Delete All Data removes it.
public struct DrawnFigureRecord: Codable, Sendable, Equatable {
    struct Shown: Codable, Sendable, Equatable {
        let at: Int
        let age: FigureAgeLevel
        let posture: DrawnFigurePosture
        let begins: Int
        let steps: [DrawnFigureStep]
    }

    /// The build whose table the clips are from.
    public let build: String
    /// When the timeline was made (tenths of a second since 1970).
    public let at: Int
    let shown: [Shown]
    /// Until when that timeline laid his day with its scenes (`DrawnFigureProgramme.Course.ends`); nil in a record from before 26 December 2026.
    let ends: Int?
    let answered: Int?

    init(build: String, at: Int, parts: [DrawnFigureProgramme.Part], ends: Int? = nil, answered: Int?) {
        self.build = build
        self.at = at
        self.ends = ends
        self.answered = answered
        self.shown = parts.map { part in
            Shown(
                at: part.at, age: part.minute.age, posture: part.minute.stretches.first?.posture ?? .stand, begins: part.minute.begins,
                steps: part.minute.steps(from: part.minute.begins, to: part.minute.begins + DrawnFigureMinute.frames)
            )
        }
    }

    public var date: Date { DrawnFigureMinute.date(tenths: at) }
    /// How old he looked last.
    var age: FigureAgeLevel? { shown.last?.age }

    /// The part on the screen at `now`; nil before the first one, or where the table cannot play it any more.
    func part(at now: Int, clips: DrawnFigureClips) -> DrawnFigureProgramme.Part? {
        guard let shown = shown.last(where: { $0.at <= now }) else { return nil }
        let minute = try? DrawnFigureMinute(clips: clips, age: shown.age, posture: shown.posture, begins: shown.begins, steps: shown.steps)
        return minute.map { DrawnFigureProgramme.Part(at: shown.at, minute: $0) }
    }
}
