import Foundation
import SceneEngine
import SceneRendering
import VitalsCore

/// What the day wants from a moment on, until the next one: who is there and what he does, and what it looks like round him.
struct DrawnFilmWish: Sendable, Equatable {
    /// In tenths of a second since 1970, as every moment here.
    let at: Int
    let mood: DrawnFilmMood
    let look: DrawnFilmLook
}

/// His day from one moment on, entry after entry (docs/plans/2027-01-01-widget-film.md, 3.3).
///
/// **An entry for every change, and none but for a change.** A film goes round by itself for hours, so as long as the day is the same nothing has
/// to come. Another light, another sky, another thing to do: it waits for the next rest in the film that plays, and both entries show that
/// picture over the same ground.
///
/// **What counts is where he is, not what was planned.** Each entry is worked out from the one before it and from what the day wants then, so a
/// timeline made in the middle of another one comes to the same entries, and one that is cut off anywhere goes on by itself: the film he is in
/// knows what comes next.
///
/// **What is begun is brought to its end.** An answer, or a moment of the day that leads him into sleep, is a stretch of a film in which something else
/// comes after it: its entry and the one in which the day takes over are in a timeline together, or neither is. So are a change of the person and
/// what the next one does then.
///
/// **What happens in the owner's day comes before its page** (`DrawnFilmCall`). Out of a film of the day he begins the moment that answers it at his next rest,
/// with the change of page that goes with it or before, and the page is there when the moment is over. Not while he runs or sleeps, nor without a picture of
/// the day, nor while somebody else is to come: that one does it then, if there is still time.
///
/// **Nobody turns into somebody else.** Another person comes where the last one stands, and that is an entry of its own (`DrawnFilmChange`). What it is
/// played with is more than any other entry has, so on a phone that does not draw the whole the road is empty for two seconds instead.
///
/// **What is near comes first, and his evening after it.** Until the next timeline is there, every change has its entry. Should the system be late,
/// only he himself counts after that, and the night: he sits down, sleeps, and the picture is dark. Room is kept for what is left of these, but
/// never in place of a change that comes before another timeline could.
struct DrawnFilmCourse {
    /// How many timers all the entries of a timeline may have together, and how many of them are kept for his evening, at the most.
    struct Room: Sendable, Equatable {
        let timers: Int
        let evening: Int
    }

    private let film: DrawnFilm
    private let weight: DrawnFigureWeight
    /// How far the widget shows the road of a day.
    private let edges: @Sendable (SlopeTier) -> DrawnFilmEdges
    private let wishes: [DrawnFilmWish]
    /// What has happened that he answers, the more important first; and the moments he had begun before.
    private let calls: [DrawnFilmCall]
    private let played: [DrawnFilmPlayed]
    /// Until when no other timeline can be there, until when every change gets its entry, and until when any does.
    private let firm: Int
    private let near: Int
    private let until: Int
    /// Whether other words for VoiceOver over the same picture get an entry too.
    private let speaks: Bool
    private let ways: [FigureAgeLevel: DrawnFilmWays]

    /// The shortest time between two entries of the day: each has to be drawn and seen before the next.
    private static let apart = 50
    /// How long before its lanes' hours are over an entry is taken on by another one like it.
    private static let renews = 6_000
    /// How long nobody is there between two people where their change cannot be played.
    static let empty = 20
    /// `wishes`: what the day wants, by time, from the first moment on; nil: nothing.
    init?(
        film: DrawnFilm, weight: DrawnFigureWeight = .whole, edges: @escaping @Sendable (SlopeTier) -> DrawnFilmEdges, wishes: [DrawnFilmWish],
        calls: [DrawnFilmCall] = [], played: [DrawnFilmPlayed] = [], firm: Int, near: Int, until: Int, speaks: Bool = true
    ) {
        guard !wishes.isEmpty else { return nil }
        self.film = film
        self.weight = weight
        self.edges = edges
        self.wishes = wishes
        self.calls = calls
        self.played = played
        self.firm = firm
        self.near = near
        self.until = until
        self.speaks = speaks
        self.ways = film.ages.mapValues { DrawnFilmWays($0) }
    }

    private func wish(at moment: Int) -> DrawnFilmWish { wishes.last { $0.at <= moment } ?? wishes[0] }

    /// `first` and his day after it, in as much room as there is; and at the very end one still picture, so that no lane ever counts past its hours,
    /// however late the system is. `leftOut`: the first of the near changes there was no room for; from there on only he counts, and the night.
    func goesOn(from first: [DrawnFilmEntry], in room: Room) -> (entries: [DrawnFilmEntry], leftOut: Int?) {
        var entries: [DrawnFilmEntry] = first
        if let last = first.last { entries += ends(last, near: near) ?? [] }
        let evening: [(due: Int, timers: Int)] = room.evening > 0 ? self.evening(after: entries) : []
        var leftOut: Int?
        while let last = entries.last {
            let near: Int = min(self.near, (leftOut ?? .max) - 1)
            let day: (due: Int, entry: DrawnFilmEntry)? = next(after: last, near: near)
            guard let (due, next) = called(after: entries, near: near, before: day) ?? day, let end = ends(next, near: near) else { break }
            let sum: Int = timers(of: entries + [next] + end)
            let kept: Int = due <= firm ? 0 : min(evening.reduce(0) { $1.due > due ? $0 + $1.timers : $0 }, room.evening)
            if leftOut == nil, due <= near, sum + kept > room.timers {
                leftOut = due
                continue
            }
            guard sum <= room.timers else { break }
            entries += [next] + end
        }
        if let last = entries.last, let still = still(after: last) { entries.append(still) }
        return (DrawnFilmEntry.inOrder(entries), leftOut)
    }

    /// What would come after `first` if he alone counted from now on, and the night: when each of it is due, and how many timers it has.
    private func evening(after first: [DrawnFilmEntry]) -> [(due: Int, timers: Int)] {
        var found: [(due: Int, timers: Int)] = []
        var last: DrawnFilmEntry? = first.last
        while let here = last, let (due, next) = next(after: here, near: .min), let end = ends(next, near: .min) {
            found.append((due, timers(of: [next] + end)))
            last = end.last ?? next
        }
        return found
    }

    private func timers(of entries: [DrawnFilmEntry]) -> Int {
        DrawnFilmEntry.inOrder(entries).reduce(0) { $0 + film.timers(of: $1, weight) }
    }

    /// The entries that bring to its end what `entry` begins; empty for a film of the day, which goes round by itself. nil: its end lies beyond the
    /// timeline's.
    private func ends(_ entry: DrawnFilmEntry, near: Int) -> [DrawnFilmEntry]? {
        var found: [DrawnFilmEntry] = []
        var last: DrawnFilmEntry = entry
        while hasAnEnd(last) {
            guard let (_, next) = next(after: last, near: near) else { return nil }
            found.append(next)
            last = next
        }
        return found
    }

    /// Whether what `entry` begins is over at some moment and does not go round.
    private func hasAnEnd(_ entry: DrawnFilmEntry) -> Bool {
        switch entry.shows {
        case .film(let place): film.ages[entry.age]?.busy(place, at: entry.at) != nil
        case .changes, .nobody: true
        case .still: false
        }
    }

    // MARK: - The next entry

    /// A moment that something in the owner's day calls for, out of the film of the last entry: before `day`, the next change there is, or in its place, for
    /// that comes when the moment is over. nil: nothing calls for one, or none can begin in its time.
    private func called(
        after entries: [DrawnFilmEntry], near: Int, before day: (due: Int, entry: DrawnFilmEntry)?
    ) -> (due: Int, entry: DrawnFilmEntry)? {
        guard weight != .oneEntry, !calls.isEmpty, let last = entries.last, let place = last.place, DrawnFilmDoing(rawValue: place.channel) != nil,
              let playing = film.channel(last.age, place.channel), let ways = ways[last.age]
        else { return nil }
        let played: [DrawnFilmPlayed] = film.played(in: entries, for: calls, after: played)
        for call in calls where !call.isAnswered(in: played) {
            let from: Int = max(call.from, last.at + Self.apart)
            guard from <= near, let (at, begins) = ways.turn(to: call.name, from: place, after: from), at <= call.until, at < place.ends(playing),
                  !call.isTooSoon(at: at, after: played)
            else { continue }
            // (Where there is no picture of the day nothing of it may show: the day is over, or the trial is.)
            let wish: DrawnFilmWish = wish(at: at)
            guard wish.look.scene.placeholder == nil, let goal = goal(wish.mood, of: last.age), goal != .run, goal != .sleep, !isAnother(than: last, wish.mood)
            else { continue }
            if let day, day.entry.at < at, day.due < call.from { continue }
            return (from, shows(.film(begins), last.age, at: at))
        }
        return nil
    }

    /// The entry after `last`: the next change of the day at the first rest it can wait for, or the same film again before its lanes' hours are
    /// over; where somebody has come, what the day wants from that one; and when it was due. nil: nothing has to come.
    private func next(after last: DrawnFilmEntry, near: Int) -> (due: Int, entry: DrawnFilmEntry)? {
        switch last.shows {
        case .film(let place): return next(after: last, place, near: near)
        case .changes(let change): return film.crossing(change, to: last.age).flatMap { stands(last.age, at: $0.ends) }
        case .nobody(let until): return weight == .oneEntry ? begins(last.age, at: until) : stands(last.age, at: until)
        case .still: return nil
        }
    }

    private func next(after last: DrawnFilmEntry, _ place: DrawnFilmPlace, near: Int) -> (due: Int, entry: DrawnFilmEntry)? {
        guard let age = film.ages[last.age], let playing = age.channels[place.channel] else { return nil }
        let free: Int = self.free(after: last, place, of: age)
        let due: Int? = ([free] + wishes.map(\.at).filter { $0 > free }).first { calls(at: $0, last, place, near: near) }
        let moment: Int = min(due ?? .max, max(free, place.ends(playing) - Self.renews))
        guard moment < until, let next = entry(at: moment, from: last, place), next.at < place.ends(playing) else { return nil }
        return (moment, next)
    }

    /// From when on something else may come after `last`: when what it has begun is over; or, where somebody else is due, as soon as he has got up in
    /// the morning.
    private func free(after last: DrawnFilmEntry, _ place: DrawnFilmPlace, of age: DrawnFilm.Age) -> Int {
        guard let ends = age.busy(place, at: last.at) else { return last.at + Self.apart }
        if let stands = age.stands(place, at: last.at), stands >= last.at + Self.apart, isAnother(than: last, wish(at: stands).mood) { return stands }
        return ends
    }

    /// Whether the day wants something else at `moment` than what `last` shows.
    private func calls(at moment: Int, _ last: DrawnFilmEntry, _ place: DrawnFilmPlace, near: Int) -> Bool {
        let wish: DrawnFilmWish = wish(at: moment)
        if isAnother(than: last, wish.mood) || place.channel != goal(wish.mood, of: last.age)?.rawValue { return true }
        guard moment > near else { return speaks ? wish.look != last.look : wish.look.scene != last.look.scene }
        let one: DrawnFilmLook.Scene = wish.look.scene
        let other: DrawnFilmLook.Scene = last.look.scene
        return one.light.paintsNight != other.light.paintsNight || one.placeholder != other.placeholder
    }

    private func goal(_ mood: DrawnFilmMood, of age: FigureAgeLevel) -> DrawnFilmDoing? { film.ages[age]?.film(of: mood.doing) }

    private func isAnother(than last: DrawnFilmEntry, _ mood: DrawnFilmMood) -> Bool { film.isAnother(mood, than: last.age) }

    /// The first step from `last` to what the day wants at `moment`, from then on.
    private func entry(at moment: Int, from last: DrawnFilmEntry, _ place: DrawnFilmPlace) -> DrawnFilmEntry? {
        let mood: DrawnFilmMood = wish(at: moment).mood
        guard let playing = film.channel(last.age, place.channel), let goal = goal(mood, of: last.age), let ways = ways[last.age]?.waking(to: goal)
        else { return nil }
        let isAnother: Bool = isAnother(than: last, mood)
        if !isAnother, goal.rawValue == place.channel {
            // The same film in another picture, or only on younger lanes.
            guard let turn = ways.turn(in: place, from: moment) else { return nil }
            let again = DrawnFilmPlace(channel: place.channel, of: playing, at: place.passed(at: turn.at), now: turn.at)
            return shows(.film(again), last.age, at: turn.at)
        }
        if let (turn, leg) = ways.next(from: place, after: moment, to: isAnother ? .posture(.stand) : .doing(goal)) {
            if let leg, let next = ways.place(in: leg.film, resting: turn.rest.posture, for: leg.aim, at: turn.at) {
                return shows(.film(next), last.age, at: turn.at)
            }
            if leg == nil, isAnother { return changes(from: last.age, to: mood.age, at: turn.at) }
        }
        // No rest leads there: he does it from the next one on, or is gone from there.
        let at: Int = ways.turn(in: place, from: moment)?.at ?? moment
        if isAnother { return shows(.nobody(until: at + Self.empty), mood.age, at: at) }
        return ways.beginning(of: goal, at: at).map { shows(.film($0), last.age, at: at) }
    }

    /// Somebody of another age comes where the last one stands.
    private func changes(from one: FigureAgeLevel, to next: FigureAgeLevel, at moment: Int) -> DrawnFilmEntry {
        let change = DrawnFilmChange(leaves: one, begins: moment, edges: edges(wish(at: moment).look.scene.slope))
        let isPlayed: Bool = weight == .whole && film.crossing(change, to: next) != nil
        return shows(isPlayed ? .changes(change) : .nobody(until: moment + Self.empty), next, at: moment)
    }

    /// Somebody of `age` who has just come, standing, on the way to what the day wants.
    private func stands(_ age: FigureAgeLevel, at moment: Int) -> (due: Int, entry: DrawnFilmEntry)? {
        guard moment < until, let ways = ways[age], let doing = goal(wish(at: moment).mood, of: age) else { return nil }
        let place: DrawnFilmPlace? = ways.place(to: .doing(doing), from: .stand, at: moment) ?? ways.beginning(of: doing, at: moment)
        return place.map { (moment, shows(.film($0), age, at: moment)) }
    }

    /// Somebody of `age` in the middle of what the day wants: where that entry is the only one, nothing can come on the way to it.
    private func begins(_ age: FigureAgeLevel, at moment: Int) -> (due: Int, entry: DrawnFilmEntry)? {
        guard moment < until, let doing = goal(wish(at: moment).mood, of: age) else { return nil }
        return ways[age]?.beginning(of: doing, at: moment).map { (moment, shows(.film($0), age, at: moment)) }
    }

    private func shows(_ shows: DrawnFilmEntry.Shows, _ age: FigureAgeLevel, at moment: Int) -> DrawnFilmEntry {
        DrawnFilmEntry(at: moment, age: age, shows: shows, look: wish(at: moment).look)
    }

    /// The last rest before the lanes of `last` leave their hours, as one picture that stands still: seated or asleep where he can be, for out of that he
    /// takes his time to go on with the next timeline, whenever it comes.
    private func still(after last: DrawnFilmEntry) -> DrawnFilmEntry? {
        guard let place = last.place, let playing = film.channel(last.age, place.channel), let ways = ways[last.age] else { return nil }
        let end: Int = place.ends(playing)
        let from: Int = max(last.at + Self.apart, end - Self.renews)
        let turns: [DrawnFilmWays.Turn] = [.seat, .sleep, .stand].compactMap { ways.calm(in: place, from: from, posture: $0) }
        guard let turn = turns.first(where: { $0.at < end }) else { return nil }
        return shows(.still(turn.rest.posture), last.age, at: turn.at)
    }
}

extension DrawnFilm {
    /// Whether the day wants somebody of another age than `age` to be there. Nobody is woken for it: asleep he stays who he is until he gets up.
    func isAnother(_ mood: DrawnFilmMood, than age: FigureAgeLevel) -> Bool {
        mood.age != age && ages[mood.age] != nil && ages[age]?.film(of: mood.doing) != .sleep
    }
}

extension DrawnFilm.Age {
    /// Until when the film of `place` shows an answer, a moment or somebody coming that goes on at `moment`: the day waits for its end. nil: none
    /// does.
    func busy(_ place: DrawnFilmPlace, at moment: Int) -> Int? {
        guard let film = channels[place.channel] else { return nil }
        let tenth: Int = film.tenth(place.passed(at: moment))
        return stretches(in: place.channel).first { $0.contains(tenth) }.map { moment + $0.upperBound - tenth }
    }

    /// The moment of his day that the film of `place` shows at `moment`, and when that began; nil: none.
    func playing(_ place: DrawnFilmPlace, at moment: Int) -> (moment: DrawnFilm.Moment, began: Int)? {
        guard let film = channels[place.channel] else { return nil }
        let tenth: Int = film.tenth(place.passed(at: moment))
        return moments.first { $0.channel == place.channel && ($0.begin..<$0.calm).contains(tenth) }.map { ($0, moment - (tenth - $0.begin)) }
    }

    /// When he stands in the film of `place`, up in the morning and not yet on his way, for somebody else to come there; nil: he does not any more, or is
    /// doing something else.
    func stands(_ place: DrawnFilmPlace, at moment: Int) -> Int? {
        guard let (waking, began) = playing(place, at: moment), let stand = stand(in: waking) else { return nil }
        return moment <= began + stand.end - waking.begin - DrawnFilm.Part.quiet ? began + stand.at - waking.begin : nil
    }

    /// Whether the ground goes back in what the film of `place` shows from `moment` on, until `end` if something else comes after it. In an answer or a
    /// moment in which nobody walks it does not, nor while somebody sits down on the way to something else: its lanes would count for nothing.
    func walks(_ place: DrawnFilmPlace, at moment: Int, until end: Int? = nil) -> Bool {
        guard let film = channels[place.channel], film.moves else { return false }
        let tenth: Int = film.tenth(place.passed(at: moment))
        if let stretch = stretches(in: place.channel).first(where: { $0.contains(tenth) }) {
            return film.parts.contains { $0.goesRound && stretch.overlaps($0.tenths) }
        }
        // (Out of a rest he has to set off first; anywhere else the last of his steps may not be over. And the system may be late with the next one.)
        guard let end, film.part(at: tenth).map({ film.parts[$0].rest != nil }) == true else { return true }
        let seen: Range<Int> = tenth..<tenth + min(max(end - moment, 0) + Self.late, film.length)
        return film.parts.contains { part in
            part.goesRound && (seen.overlaps(part.tenths) || seen.overlaps(part.at + film.length..<part.end + film.length))
        }
    }

    /// How late the system may be with an entry without a step over a ground that stands still, in tenths.
    private static let late = 20
}

extension DrawnFilm {
    /// The posture in which somebody of `age` rests all the while from one moment until another, the ground at its beginning; nil: they do something.
    func rest(_ age: FigureAgeLevel, _ shows: DrawnFilmEntry.Shows, from begin: Int, until end: Int) -> Posture? {
        switch shows {
        case .still(let posture):
            return posture
        case .film(let place):
            guard let film = channel(age, place.channel), place.passed(at: begin) >= DrawnFilmPlace.begins,
                  let index = film.part(at: place.passed(at: begin))
            else { return nil }
            let part: Part = film.parts[index]
            let isLongEnough: Bool = film.tenth(place.passed(at: begin)) + end - begin <= part.end
            return isLongEnough && part.place == 0 ? part.rest : nil
        case .changes(let change):
            // The one who has come stands there for a while before the day takes over.
            guard let crossing = crossing(change, to: age) else { return nil }
            return begin >= crossing.ends - Part.quiet && end <= crossing.ends ? .stand : nil
        case .nobody:
            return nil
        }
    }
}
