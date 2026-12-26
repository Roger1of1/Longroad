import Foundation
import SceneEngine
import VitalsCore

/// The Home Screen widget's timeline with him alive in it (26 December 2026, D-UI-31;
/// docs/plans/2026-12-26-picture-alone-and-living-widget.md, 4.3 and 4.4): every picture the app's snapshot gives (`SceneWidgetTimeline`)
/// with the minutes he plays while it stands (`DrawnFigureProgramme`), his answer to a touch among them.
///
/// **It never waits for the app.** It ends within `DrawnFigureTimeline.renewal`, asks for the next one then, and goes on by itself where the
/// system is late: its last minute can follow itself, the picture that waits for a new day comes on time, and an entry stands at
/// every start of a UTC day after it (`DrawnFigureTimeline.anchorDates`).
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
        /// He stands still in the picture due at this tenth of the minute, the one the entry after it goes on from: the first second of a
        /// timeline the widget has not drawn moving lately (`DrawnFigureTimeline.warmUp`). nil: he moves.
        public let holds: Int?

        public init(scene: SceneWidgetEntry, minute: DrawnFigureMinute, holds: Int? = nil) {
            self.scene = scene
            self.minute = minute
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

        public init(mood: DrawnFigureMood? = nil, scene: String? = nil, hasScenes: Bool = true, hasBlinks: Bool = true) {
            self.mood = mood
            self.scene = scene
            self.hasScenes = hasScenes
            self.hasBlinks = hasBlinks
        }
    }

    /// The most entries that move: his parts of the day, one picture that waits for the next, and the starts of the UTC days, one before that
    /// picture and two after it.
    public static let entriesAtMost = 12
    static let partsAtMost: Int = entriesAtMost - 1 - 1 - DrawnFigureTimeline.anchorDays
    /// A touch older than this (seconds) is not answered any more: he would wave at nobody.
    static let forgotten: TimeInterval = 30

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
    /// nil: he cannot be drawn at all.
    public init?(
        _ timeline: SceneWidgetTimeline, clips table: DrawnFigureClips, calendar: Calendar, language: CopyLanguage, now: Date, build: String,
        record: DrawnFigureRecord? = nil, touch: WidgetTouch? = nil, choice: Choice = Choice(),
        age: (SceneWidgetEntry) -> FigureAgeLevel?
    ) {
        guard let first = timeline.entries.first else { return nil }
        let clips: DrawnFigureClips = table.playing(choice)
        let programme = DrawnFigureProgramme(
            clips: clips, calendar: calendar, quarter: choice.scene == nil ? DrawnFigureProgramme.quarter : Self.testersQuarter
        )
        let day = DrawnFigureDayClock(timeline: timeline, day: clips.day, calendar: calendar)
        func picture(at date: Date) -> SceneWidgetEntry { timeline.picture(at: date) ?? first }
        /// While he waits for the day he stays who he was; with no picture at all (a new install, everything deleted) nothing is known of him.
        func level(at date: Date) -> FigureAgeLevel {
            let shown: SceneWidgetEntry = picture(at: date)
            guard shown.placeholder != nil else { return age(shown) ?? .child }
            guard shown.placeholder != .noScene else { return .child }
            let last: SceneWidgetEntry? = timeline.entries.last { $0.placeholder == nil && $0.date <= date }
            return last.map { age($0) ?? .child } ?? record?.age ?? .child
        }
        func mood(at date: Date) -> DrawnFigureMood {
            choice.mood ?? DrawnFigureMood(
                picture(at: date), age: level(at: date), isEvening: day.isEvening(date), isAsleep: day.isAsleep(date), clips: clips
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
        let isNew: Bool = touch.map { $0.at <= now && now < $0.at.addingTimeInterval(Self.forgotten) } ?? false
        if let touch, isNew, record?.answered != DrawnFigureMinute.tenths(at: touch.at), let here = moments.first?.mood {
            let before: DrawnFigureProgramme.Part? = shown
                ?? programme.course(from: start, until: start + 1, moments: moments, atMost: 1).parts.first
            let answer: DrawnFigureProgramme.Part? = before.flatMap { part in
                programme.answer(row: touch.row, touched: DrawnFigureMinute.tenths(at: touch.at), now: start, shown: part, mood: here)
            }
            if answer != nil { answers = touch.row }
            shown = answer ?? before
        }
        let course: DrawnFigureProgramme.Course = programme.course(
            from: start, until: DrawnFigureMinute.tenths(at: end), moments: moments, shown: shown, atMost: Self.partsAtMost
        )
        guard !course.parts.isEmpty else { return nil }

        /// The picture that stands at `moment` from `date` on, with him in the posture the minute has him in there.
        func entry(_ minute: DrawnFigureMinute, at date: Date, for moment: Date) -> Entry {
            let posture: DrawnFigurePosture = minute.posture(at: DrawnFigureMinute.tenths(at: date))
            let words: String = timeline.spoken(at: moment, calendar: calendar, language: language)
            return Entry(scene: picture(at: moment).with(posture: posture.onHome, at: date, spoken: words), minute: minute)
        }
        // A part begins a second before the moment it is for.
        let lead: TimeInterval = Double(DrawnFigureProgramme.lead) / 10
        var entries: [Entry] = course.parts.map { entry($0.minute, at: $0.date, for: $0.date.addingTimeInterval(lead)) }
        let part: Date = entries.last?.date ?? now
        // The app's picture ends some day: he then waits for the new one, whether the system has asked again or not.
        if let waiting = timeline.entries.first(where: { $0.placeholder != nil && $0.date > part }) {
            let at: Int = DrawnFigureMinute.tenths(at: waiting.date)
            let moment = DrawnFigureProgramme.Moment(at: at, mood: mood(at: waiting.date))
            if let part = programme.course(from: at, until: at + 1, moments: [moment], atMost: 1).parts.first, part.minute.isRound {
                entries.append(entry(part.minute, at: waiting.date, for: waiting.date))
            }
        }
        for anchor in DrawnFigureTimeline.anchorDates(after: part, last: entries.last?.date ?? part) {
            guard let index = entries.lastIndex(where: { $0.date < anchor }), !entries.contains(where: { $0.date == anchor }) else { continue }
            entries.insert(entry(entries[index].minute, at: anchor, for: anchor), at: index + 1)
        }
        // Nothing of it moved lately (just installed, just added): the picture he goes on from stands for a second.
        if DrawnFigureTimeline.startsStill(last: record.map { ($0.build, $0.date) }, build: build, now: now), let first = entries.first {
            let moving: Date? = DrawnFigureTimeline.movingFrom(first: first.date, next: entries.dropFirst().first?.date, now: now)
            let from: Date = moving ?? entries.dropFirst().first?.date ?? now
            entries[0] = Entry(scene: first.scene, minute: first.minute, holds: DrawnFigureMinute.tenth(at: from))
            if let moving {
                let scene: SceneWidgetEntry = first.scene.with(posture: first.scene.parameters.posture, at: moving, spoken: first.scene.spoken)
                entries.insert(Entry(scene: scene, minute: first.minute), at: 1)
            }
        }
        self.entries = entries
        self.answers = answers
        self.reload = DrawnFigureTimeline.reloadDate(
            timeline.policy, ends: DrawnFigureMinute.date(tenths: course.ends), placeholder: picture(at: now).placeholder != nil, now: now
        )
        self.record = DrawnFigureRecord(
            build: build, at: start, parts: course.parts, answered: touch.map { DrawnFigureMinute.tenths(at: $0.at) }
        )
    }

    /// A tester's scene comes every three minutes.
    private static let testersQuarter = 3 * DrawnFigureMinute.frames
}

// MARK: - What the day has him do

extension DrawnFigureMood {
    /// What he is like in `picture`. Not a gesture says anything the day does not: he runs in a workout, gets his breath back after it, is out
    /// walking by day unless he is tired (`SceneParameters.walkingByDay(focusActive:)`), and sits by the road in the evening and while he
    /// waits for the day. A posture he has no drawing of is the next one that is true.
    init(_ picture: SceneWidgetEntry, age: FigureAgeLevel, isEvening: Bool, isAsleep: Bool, clips: DrawnFigureClips) {
        func drawn(_ posture: DrawnFigurePosture, else other: DrawnFigurePosture) -> DrawnFigurePosture {
            clips.held(age, posture) == nil ? other : posture
        }
        let parameters: SceneParameters = picture.parameters
        let band: SpiritBand = parameters.figureEnergyBand
        let posture: DrawnFigurePosture
        if picture.focusActive {
            posture = Self.posture(parameters.posture)
        } else if isAsleep {
            posture = .sleep
        } else if isEvening || picture.placeholder != nil {
            posture = .seat
        } else if parameters.recovering {
            posture = .knees
        } else {
            posture = Self.posture(parameters.walkingByDay(focusActive: false).posture)
        }
        switch posture {
        case .sleep: self.init(age: age, posture: drawn(.sleep, else: .seat), isTired: false)
        case .knees: self.init(age: age, posture: drawn(.knees, else: .stand), isTired: false)
        case .run: self.init(age: age, posture: drawn(.run, else: .walk), isTired: false)
        case .walk, .stand, .seat:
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
}

extension DrawnFigurePosture {
    /// The posture of Home's picture that he is in: his shadow on the road is that one's.
    var onHome: Posture {
        switch self {
        case .walk: .walking
        case .run: .running
        case .stand, .knees: .standing
        case .seat, .sleep: .resting
        }
    }
}

/// When it is evening and when he sleeps, by the clock where the phone is.
struct DrawnFigureDayClock {
    let calendar: Calendar
    private let day: DrawnFigureDay
    private let bedtime: Date?
    private let settled: Date?

    init(timeline: SceneWidgetTimeline, day: DrawnFigureDay, calendar: Calendar) {
        self.calendar = calendar
        self.day = day
        self.bedtime = timeline.bedtime
        self.settled = timeline.settledAt
    }

    /// From `evening` on, until it is morning.
    func isEvening(_ date: Date) -> Bool {
        let hour: Int = calendar.component(.hour, from: date)
        return hour >= day.evening || hour < day.morning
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
        // The last of the evenings' bedtimes, and he has not got up since.
        let since: TimeInterval = date.timeIntervalSince(bedtime)
        let last: Date = date.addingTimeInterval((since / Self.day).rounded(.down) * Self.day - since)
        guard let morning = calendar.date(bySettingHour: day.morning, minute: 0, second: 0, of: date) else { return false }
        let woke: Date = hour < day.morning ? morning.addingTimeInterval(-Self.day) : morning
        return last > woke
    }

    private static let day: TimeInterval = 86_400

    /// The moments between the two dates at which one of these may change.
    func changes(from start: Date, until end: Date) -> [Date] {
        var found: [Date] = []
        if let bedtime {
            let days: Double = (start.timeIntervalSince(bedtime) / Self.day).rounded(.up)
            found = [bedtime.addingTimeInterval(days * Self.day)]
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
        return DrawnFigureClips(
            pxPerUnit: pxPerUnit, scale: scale, trains: trains, twice: twice, holds: holds, clips: clips, scenes: scenes, answers: answers,
            rests: choice.hasBlinks ? rests : [:], day: day, touch: touch, leftOut: leftOut
        )
    }
}

// MARK: - What the widget gave the system

/// The parts of his day a widget of one kind and size gave the system last, and the last touch he answered: kept in the App Group's Caches
/// (`DrawnFigureRecords`, in the widget), so that the next timeline goes on from what is on the screen. Nothing of the person's day but which
/// clip plays when and how old he looks; Delete All Data removes it.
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
    let answered: Int?

    init(build: String, at: Int, parts: [DrawnFigureProgramme.Part], answered: Int?) {
        self.build = build
        self.at = at
        self.answered = answered
        self.shown = parts.map { part in
            Shown(
                at: part.at, age: part.minute.age, posture: part.minute.stretches.first?.posture ?? .stand, begins: part.minute.begins,
                steps: part.minute.stretches.map { stretch in stretch.act.map { .act($0) } ?? .stay(stretch.frames...stretch.frames) }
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
