import Foundation
import VitalsCore

/// What he is like on the whole from a moment on: how old he looks, the posture he keeps (he walks, sits by the road, sleeps), and whether the
/// day is a tired one, on which alone a tired gesture is true.
public struct DrawnFigureMood: Sendable, Equatable, Hashable {
    public let age: FigureAgeLevel
    public let posture: DrawnFigurePosture
    public let isTired: Bool

    public init(age: FigureAgeLevel, posture: DrawnFigurePosture, isTired: Bool = false) {
        self.age = age
        self.posture = posture
        self.isTired = isTired
    }
}

/// His day on the Home Screen, minute after minute (26 December 2026, D-UI-31; docs/plans/2026-12-26-picture-alone-and-living-widget.md,
/// 4.3; docs/handoffs/living-widget.md, "The day").
///
/// **A part** of the day is a minute that repeats (`DrawnFigureMinute`) from a moment on: what he does on the whole and up to two short scenes,
/// half a minute apart. There is a new one every half hour, and wherever the picture round him changes.
///
/// **Where one part follows another nothing jumps.** The next part comes only while both show him doing the same thing in the same step, and
/// both go on so for `quiet` tenths, because the system may put an entry up late. In every minute the second before the whole one and ten
/// seconds after it are free of scenes (`turn`): there the parts of the day meet. A rest blinks at the same tenths in every minute, so
/// it blinks alike on both sides.
///
/// **From one posture to another he goes by himself:** he stops and sits down, gets up and sets off, his eyes fall shut. That is a part of
/// its own, on the screen for half a minute (`change`). Only where a movement is not drawn does the picture change between two entries.
///
/// **Where nobody asks for the next timeline in time** his day goes on without scenes (`goesOn`): a minute that repeats from each change on.
///
/// **He is never still** (29 December 2026; Roger, Beta 2905.2 on the phone: "完全就是静止不动的"). A blink cannot be seen on a Home Screen, so it does
/// not count: walking he moves by himself, and wherever he sits, stands or sleeps the table has scenes for every hour that need no rest between
/// them, two of them go into every minute, and the longest he keeps still is `DrawnFigureProgrammeTests.stillAtMost`.
///
/// **Always the same day:** which scenes come is drawn from the date's half hour, his age and his state, so every process and every
/// timeline finds the same ones. Pure arithmetic on the table of his life; every time is a number of tenths of a second since 1970.
///
/// **A light one** (`isLight`, 29 December 2026) has only minutes that ask little of the phone (`DrawnFigureMinute.isLight`), and no scene that
/// comes once in half an hour, which takes parts of its own. Out walking he turns his head to us once a minute and does not stop. How he goes from
/// one posture to another, and his answers, are the same. **The lightest** (`plain`, 30 December) is him walking and nothing else.
///
/// Where he keeps still and no two scenes are light enough together, the one comes in both halves of the minute, which takes few lanes more.
public struct DrawnFigureProgramme {
    /// From `at` on the widget plays `minute`.
    public struct Part: Sendable, Equatable {
        public let at: Int
        public let minute: DrawnFigureMinute

        public init(at: Int, minute: DrawnFigureMinute) {
            self.at = at
            self.minute = minute
        }

        public var date: Date { DrawnFigureMinute.date(tenths: at) }
    }

    /// Something of the picture is new from `at` on: his mood, the sky or the light.
    public struct Moment: Sendable, Equatable {
        public let at: Int
        public let mood: DrawnFigureMood

        public init(at: Int, mood: DrawnFigureMood) {
            self.at = at
            self.mood = mood
        }
    }

    /// A stretch of the day: its parts, and when the next one has to be asked for.
    public struct Course: Sendable, Equatable {
        public let parts: [Part]
        public let ends: Int

        /// Without its last part, and without those before it that may not stay on the screen; nil: there would be none left.
        var shorter: Course? {
            var left: [Part] = parts
            while let last = left.popLast() {
                if left.last?.minute.mayStay == true { return Course(parts: left, ends: last.at) }
            }
            return nil
        }
    }

    /// How long one choice of scenes lasts: half an hour (until 29 December 2026 half of that: `DrawnFigureLife.Room`).
    public static let spell = 18_000
    /// The tenth of every minute at which one part follows another: a second before the whole minute.
    static let turn = 590
    /// How long the picture on either side goes on alike after a change: an entry that comes eleven seconds late is not seen to be late.
    static let quiet = 110
    /// How long the phone may need until a new timeline is on the screen.
    static let drawn = 50
    /// Where the minute's first scene begins, and how long after it the second one does: half a minute, so that both can stop and set off on
    /// the same lanes.
    static let first = 100
    static let apart = 300
    /// The scenes are over by this tenth.
    static let last = 580
    /// The least he walks or rests between two scenes.
    static let between = 20
    /// The pauses in which he goes from one posture to another, after each clip.
    static let links: [(action: DrawnFigureAction, pause: Int)] = [
        (DrawnFigureAction(rawValue: "stop"), 6), (DrawnFigureAction(rawValue: "sit"), 20), (DrawnFigureAction(rawValue: "doze"), 0),
        (DrawnFigureAction(rawValue: "wake"), 15), (DrawnFigureAction(rawValue: "rise"), 6), (DrawnFigureAction(rawValue: "start"), 0),
    ]
    /// How long after he has come back to what he does on the whole the next part may follow.
    static let settled = 30
    /// The least he stays in it before the minute that brought him there is cut.
    static let stays: Int = settled + quiet + lead

    public let clips: DrawnFigureClips
    public let calendar: Calendar
    public let isLight: Bool
    private let spell: Int
    private let memory = Memory()

    /// `spell`: tenths of a second one choice of scenes lasts, a whole number of minutes that goes into the day (a tester's shorter one).
    public init(clips: DrawnFigureClips, calendar: Calendar, spell: Int = DrawnFigureProgramme.spell, isLight: Bool = false) {
        self.clips = clips
        self.calendar = calendar
        self.spell = spell
        self.isLight = isLight
    }

    /// What has been worked out already, for one programme's life.
    private final class Memory {
        struct Pair: Hashable {
            let mood: DrawnFigureMood
            let first: String
            let second: String
        }

        struct Day: Hashable {
            let first: Int
            let mood: DrawnFigureMood
        }

        struct Rest: Hashable {
            let age: FigureAgeLevel
            let posture: DrawnFigurePosture
        }

        var fits: [Pair: Bool] = [:]
        var choices: [Day: [Choice]] = [:]
        var used: [Day: [String: Int]] = [:]
        var blinks: [Rest: [Int]] = [:]
        var lightest: [DrawnFigureMood: Choice] = [:]
    }

    // MARK: - The day

    /// The parts from `now` until `end`, at most `atMost` of them, the first one at `now`.
    ///
    /// - `moments`: what is new when, in order; the first one holds from the beginning.
    /// - `shown`: what the widget shows at `now`. Where that is not what the day would show by itself (the app has written another state; he
    ///   has just answered a touch), it goes on until he comes to rest in it, and from there he goes on to what the day wants.
    /// - `laid`: until when the timeline before this one laid his day (`Course.ends`); nil: not known. A timeline often ends where a scene begins
    ///   that comes once, and the system asks for the next one a moment later: a scene of the running half hour that nobody has laid
    ///   comes then, as soon as he is at rest or at the turn of the minute after that, if it is over before the next change.
    public func course(
        from now: Int, until end: Int, moments: [Moment], shown: Part? = nil, laid: Int? = nil, atMost: Int
    ) -> Course {
        // What has gone by is the first moment's: it holds from the beginning.
        let moments: [Moment] = Array(moments.suffix(from: moments.lastIndex { $0.at <= now } ?? 0))
        guard let mood = Self.mood(at: now, in: moments) else { return Course(parts: [], ends: end) }
        let begins: Int = self.begins(spell: spell(at: now + Self.lead))
        // From the half hour's beginning, so more parts than are asked for.
        let day: Course = flow(from: begins, posture: mood.posture, until: end, moments: moments, atMost: atMost + 16)
        guard let current = day.parts.last(where: { $0.at <= now }) else { return Course(parts: [], ends: end) }
        /// The half hour `tenth` is in, if a scene that comes once belongs to it and nobody has laid it. (What the timeline before laid from
        /// now on nobody sees: this one takes its place.)
        func owed(at tenth: Int) -> Int? {
            let spell: Int = self.spell(at: tenth + Self.lead)
            guard let laid, min(laid, now) <= self.begins(spell: spell), let mood = Self.mood(at: tenth + Self.lead, in: moments)
            else { return nil }
            return choice(spell: spell, mood: mood).own == nil ? nil : spell
        }
        /// Whether the day's own part can take its place at once: the two are alike for as long as the phone may need to draw it, and a scene that
        /// comes once begins with it or is none of this half hour's. So it is where the system comes for the next timeline as the last one ends.
        /// (Not within a minute of a touch: he may still have to answer it.)
        func goesOver(from shown: Part) -> Bool {
            let begins: Bool = owed(at: now) != nil && current.at == self.begins(spell: spell(at: now + Self.lead))
            guard begins || choice(spell: spell(at: now + Self.lead), mood: mood).own == nil, now - shown.at >= DrawnFigureMinute.frames
            else { return false }
            return Self.isAlike(shown.minute, current.minute, from: now, to: now + Self.drawn)
        }
        if let shown, shown.minute.age == mood.age, shown.minute != current.minute || owed(at: now) != nil, !goesOver(from: shown) {
            // (He always comes to rest: `stays`. If he did not, he would be cut where the minute that brought him there ends.)
            let free: Int = calm(in: shown, after: now) ?? cut(of: shown.minute, after: now)
            let still: DrawnFigureMinute = seen(of: shown.minute, from: now - Self.lead, to: free + Self.quiet)
            let rest: Course = flow(
                from: free, posture: shown.minute.posture(at: free), until: end, moments: moments, unplayed: owed(at: free),
                atMost: free > now ? atMost - 1 : atMost
            )
            return Course(parts: (free > now ? [Part(at: now, minute: still)] : []) + rest.parts, ends: rest.ends)
        }
        let later: [Part] = day.parts.filter { $0.at > now }
        return Self.whole([Part(at: now, minute: current.minute)] + later, ends: day.ends, atMost: atMost)
    }

    /// The lightest course there is: from `now` on he does what the day has him do then, and nothing else; after `answer`, the part in which he
    /// answers a finger, where there is one.
    func plain(from now: Int, until end: Int, moments: [Moment], answer: Part? = nil) -> Course {
        guard let mood = Self.mood(at: now, in: moments) else { return Course(parts: [], ends: end) }
        guard let answer else {
            return Course(parts: goesOn(from: mood.posture, at: [Moment(at: now, mood: mood)], ways: 0), ends: end)
        }
        let said: Course = course(from: now, until: end, moments: moments, shown: answer, atMost: 1)
        let posture: DrawnFigurePosture = said.parts.last?.minute.posture(at: said.ends) ?? mood.posture
        return Course(parts: said.parts + goesOn(from: posture, at: [Moment(at: said.ends, mood: mood)], ways: 1), ends: end)
    }

    /// `minute` without what nobody sees of it: where he is in one posture at both ends of these tenths, he stays in it for all of the minute that
    /// is not between them.
    private func seen(of minute: DrawnFigureMinute, from: Int, to: Int) -> DrawnFigureMinute {
        guard let first = minute.stretch(at: from) else { return minute }
        // (An act that is under way there is played whole.)
        let begins: Int = first.act == nil ? from : from - DrawnFigureMinute.inMinute(from - first.begins)
        let posture: DrawnFigurePosture = minute.posture(at: begins)
        var steps: [DrawnFigureStep] = []
        var passed: Int = begins
        while passed <= to, let stretch = minute.stretch(at: passed) {
            let left: Int = stretch.frames - DrawnFigureMinute.inMinute(passed - stretch.begins)
            steps.append(stretch.act.map { .act($0) } ?? .stay(left...left))
            passed += left
        }
        let left: Int = begins + DrawnFigureMinute.frames - passed
        guard left > 0, minute.posture(at: passed) == posture else { return minute }
        steps.append(.stay(left...left))
        let seen = try? DrawnFigureMinute(clips: clips, age: minute.age, posture: posture, begins: begins, steps: steps)
        guard let seen, seen.texts < minute.texts, Self.isAlike(seen, minute, from: from, to: to) else { return minute }
        return seen
    }

    /// Whether nobody could tell the one from the other in these tenths.
    private static func isAlike(_ one: DrawnFigureMinute, _ other: DrawnFigureMinute, from: Int, to: Int) -> Bool {
        (from...to).allSatisfy { one.due(at: $0) == other.due(at: $0) }
    }

    /// A part begins so long before the minute it is for.
    static let lead = DrawnFigureMinute.frames - turn

    private func spell(at tenth: Int) -> Int { Int((Double(tenth) / Double(spell)).rounded(.down)) }

    /// The moment the parts of half an hour begin: a second before it.
    private func begins(spell index: Int) -> Int { index * spell - Self.lead }

    static func mood(at tenth: Int, in moments: [Moment]) -> DrawnFigureMood? {
        (moments.last { $0.at <= tenth } ?? moments.first)?.mood
    }

    /// The first turn of a minute at or after `tenth`.
    static func nextTurn(_ tenth: Int) -> Int {
        tenth + DrawnFigureMinute.inMinute(turn - tenth)
    }

    /// No more than `atMost` parts, the last one a minute that may stay on the screen.
    private static func whole(_ parts: [Part], ends: Int, atMost: Int) -> Course {
        var kept: [Part] = Array(parts.prefix(max(atMost, 1)))
        var end: Int = parts.count > kept.count ? parts[kept.count].at : ends
        while kept.count > 1, let last = kept.last, !last.minute.mayStay {
            end = last.at
            kept.removeLast()
        }
        return Course(parts: kept, ends: end)
    }

    /// The parts from `start`, a moment at which he is in `posture` and nothing else for a good while on either side. `unplayed`: a half
    /// hour that has begun without the scene that comes once in it; he plays it as soon as he does what the day has him do.
    private func flow(
        from start: Int, posture: DrawnFigurePosture, until end: Int, moments: [Moment], unplayed: Int? = nil, atMost: Int
    ) -> Course {
        var parts: [Part] = []
        var now: Int = start
        var posture: DrawnFigurePosture = posture
        var unplayed: Int? = unplayed
        while now < end, parts.count < atMost, let mood = Self.mood(at: now + Self.lead, in: moments) {
            if posture != mood.posture, let steps = way(from: posture, to: mood.posture, age: mood.age),
               let (minute, free) = change(at: now, from: posture, by: steps, age: mood.age) {
                parts.append(Part(at: now, minute: minute))
                now = free
                posture = mood.posture
                continue
            }
            posture = mood.posture
            let spell: Int = self.spell(at: now + Self.lead)
            let choice: Choice = self.choice(spell: spell, mood: mood)
            let next: Int = self.next(after: now, spell: spell, moments: moments)
            let isTime: Bool = now == begins(spell: spell) || spell == unplayed
            if isTime, let own = choice.own, let played = play(own, at: now, before: next, mood: mood) {
                unplayed = nil
                parts.append(contentsOf: played.parts)
                now = played.free
                // Out walking again he has done his share for this half hour: a glance at us a minute, one light part for the rest of it.
                if clips.held(mood.age, mood.posture)?.kind == .loop, let light = lightly(mood, from: now) {
                    parts.append(Part(at: now, minute: light))
                    now = next
                }
                continue
            }
            // (From the turn of a minute such a scene is never more than the phone draws; from another moment it is, where the blinks fall badly.
            // Then he waits for the turn.)
            let waits: Bool = spell == unplayed && now != Self.nextTurn(now)
            if !waits { unplayed = nil }
            let whole: DrawnFigureMinute? = minute(mood, choice)
            guard let calm = minute(mood, choice, quietAt: now) ?? minute(mood, Choice()) else { break }
            parts.append(Part(at: now, minute: calm))
            now = calm == whole && !waits ? next : min(Self.nextTurn(now + Self.quiet), next)
        }
        return Self.whole(parts, ends: now, atMost: atMost)
    }

    /// His day after a course's last part, for a system that does not come for the next one: from each of `turns` on what he does on the whole
    /// then, a minute that can follow itself, without a scene where he walks and with the lightest one where he keeps still. The first
    /// `ways` times that he comes to another posture, and before `until`, he goes there by himself, in a part of its own; after that, and where
    /// the way is not drawn, the picture changes.
    func goesOn(from posture: DrawnFigurePosture, at turns: [Moment], ways: Int, until: Int = .max) -> [Part] {
        guard var now = turns.first?.at else { return [] }
        var parts: [Part] = []
        var posture: DrawnFigurePosture = posture
        var ways: Int = ways
        while let mood = Self.mood(at: now, in: turns) {
            if ways > 0, now < until, posture != mood.posture, let steps = way(from: posture, to: mood.posture, age: mood.age),
               let (minute, free) = change(at: now, from: posture, by: steps, age: mood.age) {
                parts.append(Part(at: now, minute: minute))
                now = free
                ways -= 1
            }
            posture = mood.posture
            // (A turn that came while he was on his way is what he has come to, or the next one's.)
            let keepsStill: Bool = clips.held(mood.age, mood.posture)?.kind == .rest
            guard let round = (keepsStill ? lightly(mood, from: now) : nil) ?? self.minute(mood, Choice()) else { break }
            parts.append(Part(at: now, minute: round))
            guard let next = turns.first(where: { $0.at > now }) else { break }
            now = next.at
        }
        return parts
    }

    /// The next change after `now`: the next half hour, or the turn of the minute at which something of the picture is new (not the first
    /// of `moments`, which holds from the beginning).
    private func next(after now: Int, spell: Int, moments: [Moment]) -> Int {
        let turns: [Int] = moments.dropFirst().map { Self.nextTurn($0.at - Self.lead) }.filter { $0 > now }
        return min(begins(spell: spell + 1), turns.min() ?? .max)
    }

    // MARK: - A minute of it

    /// The scenes of half an hour: up to two in every minute, and one that comes once, at its beginning.
    struct Choice: Equatable {
        var first: Laid?
        var second: Laid?
        var own: Laid?
    }

    /// A scene with its lengths settled.
    struct Laid: Equatable {
        let name: String
        var steps: [DrawnFigureStep]
    }

    /// The minute of `mood` with the scenes of `choice`; without the ones that would play round the tenth `quietAt`, at which it begins.
    /// `turn`: the tenth at which it begins and is left again, where that is not the one of every minute. nil where it cannot be laid.
    private func minute(_ mood: DrawnFigureMood, _ choice: Choice, quietAt: Int? = nil, turn: Int = turn) -> DrawnFigureMinute? {
        let ends: Int = turn == Self.turn ? turn : open(from: turn - Self.lead, mood.age, mood.posture)
        let begins: Int = ends - DrawnFigureMinute.frames
        var steps: [DrawnFigureStep] = []
        var passed: Int = begins
        for (scene, place) in [(choice.first, Self.first), (choice.second, Self.first + Self.apart)] {
            guard let scene else { continue }
            let start: Int = onStep(place + turn - Self.turn, mood)
            let length: Int = frames(scene.steps, mood.age)
            // (The turn of every minute is quiet as it is.)
            if let quietAt, DrawnFigureMinute.inMinute(quietAt - turn) != 0 {
                let since: Int = DrawnFigureMinute.inMinute(start - quietAt)
                let until: Int = DrawnFigureMinute.inMinute(quietAt - start)
                if since < Self.quiet || until < length + Self.lead + blinking(mood) { continue }
            }
            steps.append(.stay(start - passed...start - passed))
            steps += scene.steps
            passed = start + length
        }
        let left: Int = begins + DrawnFigureMinute.frames - passed
        guard left > 0 else { return nil }
        steps.append(.stay(left...left))
        // (With all its blinks: a part that had to leave one out would not agree with the one before it.)
        let alive: [DrawnFigureStep] = blinking(steps, from: mood.posture, at: begins, age: mood.age, since: 0)
        let minute = try? DrawnFigureMinute(clips: clips, age: mood.age, posture: mood.posture, begins: begins, steps: alive)
        guard let minute, isLight ? minute.isLight : minute.isWithinRoundBudget else { return nil }
        return minute
    }

    /// `place` or the next beginning of a round, where he keeps to a loop.
    private func onStep(_ place: Int, _ mood: DrawnFigureMood) -> Int {
        let round: Int = clips.held(mood.age, mood.posture)?.frames ?? 0
        guard round > 0 else { return place }
        return place + (round - DrawnFigureMinute.inMinute(place) % round) % round
    }

    /// How long after a scene a blink may be missing: he does not blink at once after an act, and the part beside it may have him blink there.
    private func blinking(_ mood: DrawnFigureMood) -> Int {
        guard let blink = clips.rests[mood.posture]?.blink, !blinks(mood.age, mood.posture).isEmpty else { return 0 }
        return length(blink, mood.age) + Self.awake
    }

    private func frames(_ steps: [DrawnFigureStep], _ age: FigureAgeLevel) -> Int {
        steps.reduce(0) { sum, step in
            switch step {
            case .stay(let tenths): sum + tenths.lowerBound
            case .act(let action): sum + length(action, age)
            }
        }
    }

    /// How long the clip `action` lasts; none where it is a look he turns to from one tenth to the next (`DrawnFigureMinute`).
    private func length(_ action: DrawnFigureAction, _ age: FigureAgeLevel) -> Int {
        guard let clip = clips.clip(age, action), clip.kind == .act else { return 0 }
        return clip.frames
    }

    /// `steps` as a minute from `begins` on, blinking wherever he rests from the step number `first` on, or where that would be more than the phone
    /// draws in his last rest alone, from which the next part follows. In a minute that passes (`isPassing`: an answer, a way to another posture, a
    /// scene that comes once) he blinks, where that is too much, in each rest no longer than it takes until the next part has followed, however late
    /// (`stays`): the rest of that minute is never on the screen, and with its blinks a stop and a laugh out of the walk would be more than the
    /// phone draws, and so would the grown-up's way from the walk to his seat. nil where that is too much still.
    private func laid(
        _ steps: [DrawnFigureStep], from posture: DrawnFigurePosture, at begins: Int, age: FigureAgeLevel, blinkingSince first: Int = 0,
        isPassing: Bool = false
    ) -> DrawnFigureMinute? {
        let last: Int = steps.endIndex - 1
        let lengths: [Int?] = isPassing ? [nil, Self.stays] : [nil]
        for (since, atMost) in [first, last].flatMap({ since in lengths.map { (since, $0) } }) {
            let alive: [DrawnFigureStep] = blinking(steps, from: posture, at: begins, age: age, since: since, atMost: atMost)
            let minute = try? DrawnFigureMinute(clips: clips, age: age, posture: posture, begins: begins, steps: alive)
            if let minute, minute.isWithinBudget { return minute }
        }
        return nil
    }

    // MARK: - From one posture to another

    /// The clips by which he comes from `posture` to `other`, with a pause after each; nil where one of them is not drawn.
    func way(from posture: DrawnFigurePosture, to other: DrawnFigurePosture, age: FigureAgeLevel) -> [DrawnFigureStep]? {
        var ways: [DrawnFigurePosture: [DrawnFigureStep]] = [posture: []]
        var open: [DrawnFigurePosture] = [posture]
        while let here = open.first {
            open.removeFirst()
            let gone: [DrawnFigureStep] = ways[here] ?? []
            if here == other { return gone }
            for link in Self.links {
                guard let clip = clips.clip(age, link.action), clip.kind == .act, clip.from == here, ways[clip.to] == nil else { continue }
                let pause: Int = gone.isEmpty ? 0 : Self.links.first { gone.last == .act($0.action) }?.pause ?? 0
                ways[clip.to] = gone + (pause > 0 ? [.stay(pause...pause)] : []) + [.act(link.action)]
                open.append(clip.to)
            }
        }
        return nil
    }

    /// A minute that begins in `posture` at `now` and goes by `steps`, and the moment from which on the next part may follow. It is cut a second
    /// before `now`, and has to be gone when that second comes again.
    private func change(
        at now: Int, from posture: DrawnFigurePosture, by steps: [DrawnFigureStep], age: FigureAgeLevel
    ) -> (minute: DrawnFigureMinute, free: Int)? {
        let begins: Int = open(before: now - Self.lead, age, posture)
        let start: Int = onStep(now + Self.quiet, DrawnFigureMood(age: age, posture: posture))
        guard let scene = settledFromHere(steps, from: posture, at: start, age: age) else { return nil }
        let over: Int = start + frames(scene, age)
        let left: Int = begins + DrawnFigureMinute.frames - over
        guard left >= Self.stays else { return nil }
        let whole: [DrawnFigureStep] = [.stay(start - begins...start - begins)] + scene + [.stay(left...left)]
        guard let minute = laid(whole, from: posture, at: begins, age: age, isPassing: true) else { return nil }
        return (minute, over + Self.settled)
    }

    /// A scene that comes once, from `now` on, the beginning of half an hour or a moment in it at which he is at rest: he gets up and looks
    /// round; or he sits down for a minute or two, a stay of whole minutes in between. Where he strolls about and comes back to a rest, he goes on
    /// until he settles at the turn of a minute, so that no scene of the rest has to be left out as he comes to it. nil where it would not be over
    /// before the next change.
    private func play(_ scene: Laid, at now: Int, before next: Int, mood: DrawnFigureMood) -> (parts: [Part], free: Int)? {
        var pieces: [[DrawnFigureStep]] = [[]]
        var stays: [Int] = []
        for step in scene.steps {
            if case .stay(let tenths) = step, tenths.lowerBound >= DrawnFigureMinute.frames {
                stays.append(tenths.lowerBound / DrawnFigureMinute.frames)
                pieces.append([])
            } else {
                pieces[pieces.count - 1].append(step)
            }
        }
        var parts: [Part] = []
        var at: Int = now
        var free: Int = now
        var posture: DrawnFigurePosture = mood.posture
        for (index, piece) in pieces.enumerated() {
            guard var (minute, settled) = change(at: at, from: posture, by: piece, age: mood.age) else { return nil }
            if index > 0, index == stays.count, let round = clips.held(mood.age, posture), round.kind == .loop,
               clips.held(mood.age, mood.posture)?.kind == .rest {
                let left: Int = DrawnFigureMinute.inMinute(Self.turn - settled)
                at += left / round.frames * round.frames
                let steps: [DrawnFigureStep] = Self.longer(piece, by: left % round.frames)
                guard let turned = change(at: at, from: posture, by: steps, age: mood.age) else { return nil }
                (minute, settled) = turned
            }
            parts.append(Part(at: at, minute: minute))
            free = settled
            for case .act(let action) in piece { posture = clips.clip(mood.age, action)?.to ?? posture }
            guard index < stays.count else { continue }
            // Where he keeps still meanwhile, he does what he does on any day he is like that, in minutes that turn where he has settled: he goes on
            // from there after whole ones.
            let meanwhile = DrawnFigureMood(age: mood.age, posture: posture, isTired: mood.isTired)
            let keepsStill: Bool = clips.held(mood.age, posture)?.kind == .rest
            let scenes: Choice = keepsStill ? choice(spell: spell(at: settled + Self.lead), mood: meanwhile) : Choice()
            guard let staying = self.minute(meanwhile, scenes, turn: settled) ?? self.minute(meanwhile, Choice(first: scenes.first), turn: settled)
                ?? self.minute(meanwhile, Choice()) else { return nil }
            parts.append(Part(at: settled, minute: staying))
            at = settled + stays[index] * DrawnFigureMinute.frames
        }
        guard posture == mood.posture, free + Self.quiet < next else { return nil }
        return (parts, free)
    }

    // MARK: - Which scenes

    /// The scenes of the half hour `spell` for `mood`. Each spell's follow from the ones before it since the (UTC) day began, as if he
    /// had been in this mood since: a scene does not come again before its time, and never twice in a row while there is another.
    func choice(spell: Int, mood: DrawnFigureMood) -> Choice {
        let spells: Int = 86_400 * 10 / self.spell
        let first: Int = spell - ((spell % spells) + spells) % spells
        let day = Memory.Day(first: first, mood: mood)
        var choices: [Choice] = memory.choices[day] ?? []
        var used: [String: Int] = memory.used[day] ?? [:]
        while choices.count <= spell - first {
            let index: Int = first + choices.count
            let before: Choice? = choices.last
            let choice: Choice = draw(spell: index, mood: mood, after: before?.second?.name ?? before?.first?.name, used: used)
            for scene in [choice.first, choice.second, choice.own] {
                if let scene { used[scene.name] = index }
            }
            choices.append(choice)
        }
        memory.choices[day] = choices
        memory.used[day] = used
        return choices[spell - first]
    }

    private func draw(spell: Int, mood: DrawnFigureMood, after before: String?, used: [String: Int]) -> Choice {
        let begins = Date(timeIntervalSince1970: Double(spell * self.spell) / 10)
        let hour: Int = calendar.component(.hour, from: begins)
        let day: DrawnFigureScene.Day = mood.isTired ? .tired : .fine
        let may: [DrawnFigureScene] = clips.scenes.filter { scene in
            guard scene.on == mood.posture, scene.ages.contains(mood.age), scene.days.contains(day), scene.weight > 0,
                  scene.hours.count == 2, scene.hours[0] <= hour, hour < scene.hours[1], clips.plays(scene.steps, mood.age),
                  !(isLight && scene.comesOnce)
            else { return false }
            guard let last = used[scene.name] else { return true }
            return (spell - last) * self.spell / DrawnFigureMinute.frames > scene.cooldown
        }
        var dice = DrawnFigureDice(seed: UInt64(bitPattern: Int64(spell)) &* 31 &+ UInt64(FigureAgeLevel.allCases.firstIndex(of: mood.age) ?? 0))
        func drawn(_ scenes: [DrawnFigureScene]) -> DrawnFigureScene? {
            let total: Int = scenes.reduce(0) { $0 + $1.weight }
            guard total > 0 else { return nil }
            var ticket: Int = dice.next(total)
            for scene in scenes {
                ticket -= scene.weight
                if ticket < 0 { return scene }
            }
            return scenes.last
        }
        /// Any but `name`, where there is another.
        func other(_ scenes: [DrawnFigureScene], than name: String?) -> [DrawnFigureScene] {
            let others: [DrawnFigureScene] = scenes.filter { $0.name != name }
            return others.isEmpty ? scenes : others
        }
        var choice = Choice()
        var one: DrawnFigureScene? = drawn(other(may, than: before))
        let everyMinute: [DrawnFigureScene] = may.filter { !$0.comesOnce && fits(mood, $0, nil) }
        let keepsStill: Bool = clips.held(mood.age, mood.posture)?.kind == .rest
        /// What may come half a minute after `scene`.
        func after(_ scene: DrawnFigureScene) -> [DrawnFigureScene] {
            let others: [DrawnFigureScene] = everyMinute.filter { $0.name != scene.name && fits(mood, scene, $0) }
            return others.isEmpty && keepsStill && fits(mood, scene, scene) ? [scene] : others
        }
        if let own = one, own.comesOnce {
            choice.own = settled(own.steps, from: own.on, at: 0, age: mood.age, pick: { dice.pick($0) }).map { Laid(name: own.name, steps: $0) }
            one = drawn(other(everyMinute, than: before))
        } else if let scene = one, !fits(mood, scene, nil) {
            one = drawn(other(everyMinute, than: before))
        }
        if keepsStill, let scene = one, after(scene).isEmpty {
            one = drawn(other(everyMinute.filter { !after($0).isEmpty }, than: before)) ?? one
        }
        guard let one else { return choice }
        let two: DrawnFigureScene? = drawn(after(one))
        func laid(_ pick: (ClosedRange<Int>) -> Int) -> (first: Laid?, second: Laid?) {
            let pair: (first: Laid?, second: Laid?) = lay(one, two, mood, pick: pick)
            return two?.name == one.name ? (pair.first, pair.first) : pair
        }
        (choice.first, choice.second) = laid { dice.pick($0) }
        if minute(mood, choice) == nil {
            // (Two turns of his head that fall on the same lanes with their longest stays and not with these.)
            (choice.first, choice.second) = laid(\.upperBound)
        }
        return choice
    }

    /// A minute with the lightest scene, in whichever half of it nothing plays round the tenth `now`.
    private func lightly(_ mood: DrawnFigureMood, from now: Int) -> DrawnFigureMinute? {
        guard let scene = lightest(mood).first, let plain = minute(mood, Choice()) else { return nil }
        for choice in [Choice(first: scene), Choice(second: scene)] {
            if let minute = minute(mood, choice, quietAt: now), minute != plain { return minute }
        }
        return plain
    }

    /// The scene that takes the fewest texts of those he may play every minute at any hour, once a minute.
    private func lightest(_ mood: DrawnFigureMood) -> Choice {
        if let known = memory.lightest[mood] { return known }
        let day: DrawnFigureScene.Day = mood.isTired ? .tired : .fine
        var least: (texts: Int, choice: Choice)?
        for scene in clips.scenes where scene.on == mood.posture && scene.ages.contains(mood.age) && scene.days.contains(day) {
            guard scene.weight > 0, scene.hours == [0, 24], !scene.comesOnce, clips.plays(scene.steps, mood.age), fits(mood, scene, nil) else { continue }
            let choice = Choice(first: lay(scene, nil, mood, pick: \.lowerBound).first)
            guard let texts = minute(mood, choice)?.texts, texts < least?.texts ?? .max else { continue }
            least = (texts, choice)
        }
        let choice: Choice = least?.choice ?? Choice()
        memory.lightest[mood] = choice
        return choice
    }

    /// Whether `one`, and half a minute after it `two`, go into a minute of `mood` however long their stays are.
    private func fits(_ mood: DrawnFigureMood, _ one: DrawnFigureScene, _ two: DrawnFigureScene?) -> Bool {
        let pair = Memory.Pair(mood: mood, first: one.name, second: two?.name ?? "")
        if let known = memory.fits[pair] { return known }
        let laid: (first: Laid?, second: Laid?) = lay(one, two, mood, pick: \.upperBound)
        var isGood: Bool = laid.first != nil && (two == nil || laid.second != nil)
        if let first = laid.first {
            let over: Int = onStep(Self.first, mood) + frames(first.steps, mood.age)
            isGood = isGood && over <= (two == nil ? Self.last - blinking(mood) : onStep(Self.first + Self.apart, mood) - Self.between)
        }
        if let second = laid.second {
            isGood = isGood && onStep(Self.first + Self.apart, mood) + frames(second.steps, mood.age) <= Self.last - blinking(mood)
        }
        isGood = isGood && minute(mood, Choice(first: laid.first, second: laid.second)) != nil
        memory.fits[pair] = isGood
        return isGood
    }

    /// Two scenes with their lengths. Where both stop and set off, the time between is the same in both (the shorter one's longest stay takes the
    /// difference), so that each of the two clips runs on one set of lanes.
    private func lay(
        _ one: DrawnFigureScene, _ two: DrawnFigureScene?, _ mood: DrawnFigureMood, pick: (ClosedRange<Int>) -> Int
    ) -> (first: Laid?, second: Laid?) {
        let start: Int = onStep(Self.first, mood)
        guard var first = settled(one.steps, from: one.on, at: start, age: mood.age, pick: pick) else { return (nil, nil) }
        guard let two, var second = settled(two.steps, from: two.on, at: start + Self.apart, age: mood.age, pick: pick) else {
            return (Laid(name: one.name, steps: first), nil)
        }
        if let here = begin(of: "start", in: first, mood.age), let there = begin(of: "start", in: second, mood.age),
           begin(of: "stop", in: first, mood.age) == 0, begin(of: "stop", in: second, mood.age) == 0 {
            if here < there {
                first = Self.longer(first, by: there - here)
            } else {
                second = Self.longer(second, by: here - there)
            }
        }
        return (Laid(name: one.name, steps: first), Laid(name: two.name, steps: second))
    }

    /// The tenths before `action` in `steps`.
    private func begin(of action: String, in steps: [DrawnFigureStep], _ age: FigureAgeLevel) -> Int? {
        guard let index = steps.firstIndex(of: .act(DrawnFigureAction(rawValue: action))) else { return nil }
        return frames(Array(steps.prefix(index)), age)
    }

    private static func longer(_ steps: [DrawnFigureStep], by tenths: Int) -> [DrawnFigureStep] {
        var longest: (index: Int, length: Int)?
        for (index, step) in steps.enumerated() {
            if case .stay(let stay) = step, stay.lowerBound > longest?.length ?? 0 { longest = (index, stay.lowerBound) }
        }
        guard tenths > 0, let longest else { return steps }
        var steps: [DrawnFigureStep] = steps
        steps[longest.index] = .stay(longest.length + tenths...longest.length + tenths)
        return steps
    }

    /// `steps` from the tenth `start` on with every stay's length settled by `pick`. A clip that leads into a loop has to end where the loop's
    /// round begins: the stay before it is that much longer. nil where a clip is not drawn, does not follow or cannot be brought into step.
    func settled(
        _ steps: [DrawnFigureStep], from posture: DrawnFigurePosture, at start: Int, age: FigureAgeLevel, pick: (ClosedRange<Int>) -> Int
    ) -> [DrawnFigureStep]? {
        var found: [DrawnFigureStep] = []
        var now: DrawnFigurePosture = posture
        var passed: Int = start
        var stay: Int?
        for step in steps {
            switch step {
            case .stay(let tenths):
                let length: Int = pick(tenths)
                stay = found.count
                found.append(.stay(length...length))
                passed += length
            case .act(let action):
                guard let clip = clips.clip(age, action), clip.kind == .act, clip.from == now else { return nil }
                if let loop = clips.held(age, clip.to), loop.kind == .loop {
                    let over: Int = DrawnFigureMinute.inMinute(passed + clip.frames) % loop.frames
                    if over > 0 {
                        guard let stay, case .stay(let tenths) = found[stay] else { return nil }
                        let length: Int = tenths.lowerBound + loop.frames - over
                        found[stay] = .stay(length...length)
                        passed += loop.frames - over
                    }
                }
                found.append(step)
                passed += clip.frames
                now = clip.to
                if clips.held(age, now)?.kind == .loop { stay = nil }
            }
        }
        return found
    }

    /// The same with every stay as short as it may be, and where he has to wait for the loop's round before he sets off, he waits first.
    private func settledFromHere(
        _ steps: [DrawnFigureStep], from posture: DrawnFigurePosture, at start: Int, age: FigureAgeLevel
    ) -> [DrawnFigureStep]? {
        if let found = settled(steps, from: posture, at: start, age: age, pick: \.lowerBound) { return found }
        return settled([.stay(0...0)] + steps, from: posture, at: start, age: age, pick: \.lowerBound)?.filter { $0 != .stay(0...0) }
    }

    // MARK: - Blinking

    /// The tenths of every half minute at which he blinks in `posture`: at most four places of the six seconds after which a blink's font repeats,
    /// each at most twice, so that however long he sits, blinking takes four sets of lanes. None at the turn of a minute, where it is cut.
    func blinks(_ age: FigureAgeLevel, _ posture: DrawnFigurePosture) -> [Int] {
        let key = Memory.Rest(age: age, posture: posture)
        if let known = memory.blinks[key] { return known }
        var found: [Int] = []
        if let rest = clips.rests[posture], let clip = clips.clip(age, rest.blink), clip.isOver, clip.from == posture, clip.to == posture {
            let half: Int = DrawnFigureMinute.frames / 2
            let turn: Int = Self.turn % half
            found = Self.pattern(
                gaps: rest.every, every: 10 * clip.every, seed: Self.seed(age, posture),
                without: turn - clip.frames - Self.awake + 1...turn + Self.awake - 1
            )
        }
        memory.blinks[key] = found
        return found
    }

    /// The last tenth up to `tenth` at which a minute that begins in `posture` can be cut without cutting a blink in two.
    private func open(before tenth: Int, _ age: FigureAgeLevel, _ posture: DrawnFigurePosture) -> Int {
        (tenth - DrawnFigureMinute.frames / 2 + 1...tenth).last { isOpen($0, age, posture) } ?? tenth
    }

    /// The first one from `tenth` on.
    private func open(from tenth: Int, _ age: FigureAgeLevel, _ posture: DrawnFigurePosture) -> Int {
        (tenth..<tenth + DrawnFigureMinute.frames / 2).first { isOpen($0, age, posture) } ?? tenth
    }

    private func isOpen(_ cut: Int, _ age: FigureAgeLevel, _ posture: DrawnFigurePosture) -> Bool {
        let moments: [Int] = blinks(age, posture)
        guard !moments.isEmpty, let blink = clips.rests[posture]?.blink, let frames = clips.clip(age, blink)?.frames else { return true }
        let half: Int = DrawnFigureMinute.frames / 2
        return moments.allSatisfy { moment in
            let since: Int = (((cut - moment) % half) + half) % half
            return since >= frames + Self.awake && half - since >= Self.awake
        }
    }

    private static func seed(_ age: FigureAgeLevel, _ posture: DrawnFigurePosture) -> UInt64 {
        let ages: Int = FigureAgeLevel.allCases.firstIndex(of: age) ?? 0
        let postures: Int = DrawnFigurePosture.allCases.firstIndex(of: posture) ?? 0
        return UInt64(100 * ages + postures)
    }

    /// Eight moments of half a minute (fewer where the gaps are long), each `gaps` after the one before it, the first after the last; no more than
    /// four remainders of `every` among them, and none in `without`.
    static func pattern(gaps: ClosedRange<Int>, every: Int, seed: UInt64, without: ClosedRange<Int>) -> [Int] {
        let half: Int = DrawnFigureMinute.frames / 2
        let places = 4
        let count: Int = min(max(2 * half / (gaps.lowerBound + gaps.upperBound), 1), 2 * places)
        var dice = DrawnFigureDice(seed: seed)
        var tries = 0
        func search(_ found: [Int]) -> [Int]? {
            tries += 1
            guard tries < 20_000 else { return nil }
            if found.count == count {
                return gaps.contains(half - found[count - 1] + found[0]) ? found : nil
            }
            let from: Int = found.last.map { $0 + gaps.lowerBound } ?? 0
            let to: Int = min(found.last.map { $0 + gaps.upperBound } ?? gaps.upperBound, half - 1)
            guard from <= to else { return nil }
            let used: [Int: Int] = Dictionary(found.map { ($0 % every, 1) }, uniquingKeysWith: +)
            for next in dice.shuffled(Array(from...to)) {
                guard !without.contains(next), used.count < places || used[next % every] != nil, used[next % every] ?? 0 < 2 else { continue }
                if let all = search(found + [next]) { return all }
            }
            return nil
        }
        return search([]) ?? [half / 2]
    }

    /// `steps` with a blink at each of the rest's moments that lies inside a stay, from the step number `first` on; `atMost`: only at those in the
    /// first so many tenths of a stay.
    private func blinking(
        _ steps: [DrawnFigureStep], from posture: DrawnFigurePosture, at begins: Int, age: FigureAgeLevel, since first: Int, atMost: Int? = nil
    ) -> [DrawnFigureStep] {
        var found: [DrawnFigureStep] = []
        var now: DrawnFigurePosture = posture
        var passed: Int = begins
        for (index, step) in steps.enumerated() {
            guard case .stay(let tenths) = step else {
                found.append(step)
                if case .act(let action) = step, let clip = clips.clip(age, action) {
                    now = clip.to
                    passed += length(action, age)
                }
                continue
            }
            let ends: Int = passed + tenths.lowerBound
            let moments: [Int] = index < first ? [] : blinks(age, now)
            guard !moments.isEmpty, let blink = clips.rests[now]?.blink, let clip = clips.clip(age, blink) else {
                found.append(step)
                passed = ends
                continue
            }
            let half: Int = DrawnFigureMinute.frames / 2
            let until: Int = min(ends - clip.frames - Self.awake + 1, atMost.map { passed + $0 } ?? ends)
            var open: Int = passed
            for tenth in passed + Self.awake..<max(until, passed + Self.awake) {
                guard moments.contains(((tenth % half) + half) % half), tenth >= open else { continue }
                if tenth > open { found.append(.stay(tenth - open...tenth - open)) }
                found.append(.act(blink))
                open = tenth + clip.frames
            }
            if ends > open { found.append(.stay(ends - open...ends - open)) }
            passed = ends
        }
        return found
    }

    /// The least he looks before a blink and after it.
    private static let awake = 3

    // MARK: - What is on the screen

    /// The next tenth from `now` on at which he does nothing in `shown` but keep a posture, and blink as every minute of it does: for `quiet`
    /// tenths after it and, where it is not now, for a second before it. Now only where no answer can be about to begin, which waits for the
    /// loop's next round.
    private func calm(in shown: Part, after now: Int) -> Int? {
        let minute: DrawnFigureMinute = shown.minute
        let end: Int = minute.isRound ? now + 2 * DrawnFigureMinute.frames : cut(of: minute, after: now)
        var since: Int = now
        var resting: (posture: DrawnFigurePosture, minute: DrawnFigureMinute)?
        let round: Int = clips.held(minute.age, minute.posture(at: now))?.frames ?? 0
        let unspoken: Int = max(Self.quiet, clips.touch.earliest(touched: 0, now: 0) + round + 1)
        for tenth in now..<end {
            let posture: DrawnFigurePosture = minute.posture(at: tenth)
            // He looks at a finger, and is about to answer it.
            guard !clips.isLook(posture) else {
                since = tenth + 1
                resting = nil
                continue
            }
            if resting?.posture != posture {
                since = tenth
                resting = self.minute(DrawnFigureMood(age: minute.age, posture: posture), Choice(), quietAt: nil).map { (posture, $0) }
            }
            guard let there = resting?.minute.due(at: tenth), there == minute.due(at: tenth) else {
                since = tenth + 1
                continue
            }
            if since == now, tenth + 1 - since >= unspoken { return now }
            if tenth + 1 - since >= Self.lead + Self.quiet { return since + Self.lead }
        }
        return nil
    }

    /// The next moment at which a minute that is not round begins again.
    private func cut(of minute: DrawnFigureMinute, after now: Int) -> Int {
        now + 1 + DrawnFigureMinute.inMinute(minute.begins - now - 1)
    }
}

// MARK: - A touch

extension DrawnFigureProgramme {
    /// Where his answer to a finger begins, and what he does until then: a minute from the tenth `begins`, before now, in which he is in `from`
    /// and goes on by `steps` until `at`. There, at a join of the table, he is in `posture`, and what he does next is the answer.
    struct Meeting: Equatable {
        let begins: Int
        let from: DrawnFigurePosture
        let steps: [DrawnFigureStep]
        let at: Int
        let posture: DrawnFigurePosture
    }

    /// Where a timeline made at `now` over the minute `shown` can go on to an answer to the finger that touched him at `touched`, the best first.
    /// Until there he does what the finger found, which is on the screen since: the toggle's other state (`DrawnFigureLooks.stretches`). The answer
    /// begins no sooner than `touch.soonest` after the touch and `touch.margin` from now, because the phone has to draw this timeline first.
    ///
    /// - **He looks at us** (he walks, stands or sits): he goes on looking until then, on his way to the end of a round of the clock. What he would
    ///   have begun after that he does not begin: he is looking at you.
    /// - **He is in the middle of a clip,** or begins one before this timeline is sure to be on the screen: he finishes it, and answers at the join
    ///   after it, still in the posture it ends in; or, where the answer cannot begin so soon, he goes on as the toggle does until it can.
    /// - **Second best,** for an answer that is more than the phone draws after a clip: he looks at us and does not begin it. Where this timeline is
    ///   late, the toggle has shown the clip's first pictures by then, and he jumps.
    func meetings(in shown: Part, touched: Int, now: Int) -> [Meeting] {
        let minute: DrawnFigureMinute = shown.minute
        let earliest: Int = clips.touch.earliest(touched: touched, now: now)
        // A tenth more than the margin, for a timer that is early.
        let seen: Int = now + clips.touch.margin + 1
        let stretches: [DrawnFigureMinute.Stretch] = DrawnFigureLooks.stretches(of: minute, clips: clips)
        func stretch(at tenth: Int) -> DrawnFigureMinute.Stretch? {
            stretches.first { DrawnFigureMinute.inMinute(tenth - $0.begins) < $0.frames }
        }
        guard let here = stretch(at: now) else { return [] }

        // From where the clip he is in began, or from a moment ago: the minute is cut there.
        let since: Int = DrawnFigureMinute.inMinute(now - here.begins)
        let round: Int = clips.held(minute.age, here.posture)?.frames ?? 0
        let ago: Int = round > 0 ? DrawnFigureMinute.inMinute(now) % round : 0
        let begins: Int
        if here.act != nil {
            begins = now - since
        } else if clips.isLook(here.posture) {
            begins = round > 0 ? now - ago - round : now - Self.lead
        } else {
            begins = round > 0 ? now - ago - (since >= 2 * round ? round : 0)
                : max(open(before: now - Self.lead, minute.age, here.posture), now - since)
        }

        var second: [Meeting] = []
        var steps: [DrawnFigureStep] = []
        var posture: DrawnFigurePosture = here.posture
        var at: Int = begins
        var next: DrawnFigureMinute.Stretch = here
        var ends: Int = now + here.frames - since
        for _ in 0...stretches.count {
            // His head turns to us, or away again, from one tenth to the next.
            if posture != next.posture { steps.append(.act(next.posture.action)) }
            posture = next.posture
            if let act = next.act {
                steps.append(.act(act))
                posture = clips.clip(minute.age, act)?.to ?? posture
                if ends >= earliest { return [Meeting(begins: begins, from: here.posture, steps: steps, at: ends, posture: posture)] + second }
            } else {
                let join: Int = onStep(earliest, DrawnFigureMood(age: minute.age, posture: posture))
                let staying = Meeting(begins: begins, from: here.posture, steps: steps + [.stay(join - at...join - at)], at: join, posture: posture)
                if ends > seen || next.frames == DrawnFigureMinute.frames { return [staying] + second }
                if clips.isLook(posture) { second.append(staying) }
                steps.append(.stay(ends - at...ends - at))
            }
            at = ends
            guard let after = stretch(at: at) else { break }
            next = after
            ends = at + after.frames - DrawnFigureMinute.inMinute(at - after.begins)
        }
        return second
    }

    /// `shown` with his answer to a touch (plan 4.4): what he does until the join at which it can begin (`meetings(in:touched:now:)`), and there
    /// what the table has for a finger in the posture he is in, in the middle of his walk or where he stands or sits. Then he waits a little and
    /// goes back by himself to what the day has him do. nil: there is nothing drawn that he could answer with, and the strokes over him are the
    /// whole answer.
    ///
    /// - `touched`, `now`: when the finger touched him, and when this timeline is made.
    /// - `row`: which of the table's answers the touch gets (`DrawnFigureTouchRule.answer`).
    /// - returns: the part that begins at `now`, and the moment from which on the day's may follow (`course(from:until:moments:shown:atMost:)`
    ///   finds it by itself).
    public func answer(row: Int, touched: Int, now: Int, shown: Part, mood: DrawnFigureMood) -> Part? {
        answered(row: row, touched: touched, now: now, shown: shown, mood: mood)?.part
    }

    /// `answer(row:touched:now:shown:mood:)`, and where in it the answer begins.
    func answered(row: Int, touched: Int, now: Int, shown: Part, mood: DrawnFigureMood) -> (part: Part, met: Meeting)? {
        guard shown.minute.age == mood.age else { return nil }
        let meetings: [Meeting] = meetings(in: shown, touched: touched, now: now)
        for isShorter in [false, true] {
            for met in meetings {
                for answer in answers(to: row, in: met.posture, age: mood.age, isShorter: isShorter) {
                    if let minute = laid(answer, at: met, mood: mood) { return (Part(at: now, minute: minute), met) }
                }
            }
        }
        return nil
    }

    /// What the table has for the finger `row` in `posture`, the best first: the row's own answer, or the last one before it; of two in the table's
    /// order the first. Where one is more than the phone draws after what he is doing, the one before it again; and where every one is, as when he
    /// has just laughed twice, one of the shorter ones that stand after the first (`isShorter`), and he blinks at us: a finger is always answered.
    private func answers(to row: Int, in posture: DrawnFigurePosture, age: FigureAgeLevel, isShorter: Bool) -> [DrawnFigureAnswer] {
        let rows: [DrawnFigureAnswer] = clips.answers.filter { $0.on == posture && $0.ages.contains(age) && clips.plays($0.steps, age) }
        let earlier: [Int] = Set(rows.map(\.touch)).filter { $0 <= row }.sorted(by: >)
        let touches: [Int] = earlier.isEmpty ? rows.map(\.touch).min().map { [$0] } ?? [] : earlier
        if isShorter { return touches.reversed().flatMap { touch in rows.filter { $0.touch == touch }.dropFirst() } }
        return touches.compactMap { touch in rows.first { $0.touch == touch } }
    }

    /// The minute in which he goes on until `met` and gives `answer` there; nil: it is more than the phone draws.
    private func laid(_ answer: DrawnFigureAnswer, at met: Meeting, mood: DrawnFigureMood) -> DrawnFigureMinute? {
        guard let said = settledFromHere(answer.steps, from: met.posture, at: met.at, age: mood.age) else { return nil }
        for steps in endings(of: said, from: met.posture, at: met.at, mood: mood) {
            let left: Int = met.begins + DrawnFigureMinute.frames - met.at - frames(steps, mood.age)
            guard left >= Self.stays else { continue }
            let whole: [DrawnFigureStep] = met.steps + steps + [.stay(left...left)]
            // (Until the join he blinks as he does on the screen, or does not.)
            if let minute = laid(whole, from: met.from, at: met.begins, age: mood.age, blinkingSince: met.steps.count, isPassing: true) {
                return minute
            }
        }
        return nil
    }

    /// What he may do from the join on, the best first: his answer `said`, a wait, and the way back to what the day has him do; his answer alone; and
    /// his answer without its own last clip, by which he sets off or sits down again. The shorter ones are for where the first is more than the
    /// phone draws, as when he was just setting off: he stays where he answered, and the day takes him on from there.
    private func endings(
        of said: [DrawnFigureStep], from posture: DrawnFigurePosture, at join: Int, mood: DrawnFigureMood
    ) -> [[DrawnFigureStep]] {
        var end: DrawnFigurePosture = posture
        for case .act(let action) in said { end = clips.clip(mood.age, action)?.to ?? end }
        var found: [[DrawnFigureStep]] = [said, staying(said, age: mood.age)]
        if end != mood.posture, let way = way(from: end, to: mood.posture, age: mood.age) {
            let wait: DrawnFigureStep = .stay(clips.touch.wait...clips.touch.wait)
            let over: Int = join + frames(said, mood.age)
            if let back = settled([wait] + way, from: end, at: over, age: mood.age, pick: \.lowerBound) { found.insert(said + back, at: 0) }
        }
        return found
    }

    /// `steps` without the clip at their end by which he goes on to another posture, and without the wait before it, if there is a clip before that.
    private func staying(_ steps: [DrawnFigureStep], age: FigureAgeLevel) -> [DrawnFigureStep] {
        // (From a look back to its own posture he does not go anywhere.)
        guard case .act(let last)? = steps.last, let clip = clips.clip(age, last), clip.from != clip.to, clips.looks[clip.to] != clip.from
        else { return steps }
        var kept: [DrawnFigureStep] = Array(steps.dropLast())
        while case .stay? = kept.last { kept.removeLast() }
        return kept.isEmpty ? steps : kept
    }
}

extension DrawnFigureScene {
    /// It comes once, at the beginning of half an hour, and not every minute of it: the table says so, or a stay in it lasts longer than a
    /// minute.
    var comesOnce: Bool {
        once || steps.contains { step in
            if case .stay(let tenths) = step { return tenths.lowerBound >= DrawnFigureMinute.frames }
            return false
        }
    }
}

extension DrawnFigureMinute {
    /// The posture he is in at the tenth `tenth`, or the one the clip he is in begins in.
    func posture(at tenth: Int) -> DrawnFigurePosture { stretch(at: tenth)?.posture ?? .stand }
}

/// Numbers that look thrown and are the same on every phone (SplitMix64).
struct DrawnFigureDice {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    /// 0 ..< `count`.
    mutating func next(_ count: Int) -> Int {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed: UInt64 = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        mixed ^= mixed >> 31
        return Int(mixed % UInt64(max(count, 1)))
    }

    mutating func pick(_ range: ClosedRange<Int>) -> Int { range.lowerBound + next(range.count) }

    mutating func shuffled(_ numbers: [Int]) -> [Int] {
        var numbers: [Int] = numbers
        for index in stride(from: numbers.count - 1, to: 0, by: -1) { numbers.swapAt(index, next(index + 1)) }
        return numbers
    }
}
