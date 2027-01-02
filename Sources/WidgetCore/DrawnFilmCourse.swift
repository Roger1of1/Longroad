import Foundation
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
/// **What is near comes first, and his evening after it.** Until the next timeline is there, every change has its entry. Should the system be late,
/// only he himself counts after that, and the night: he sits down, sleeps, and the picture is dark. Room is kept for these.
struct DrawnFilmCourse {
    /// How many timers all the entries of a timeline may have together, and how many of them are kept for his evening.
    struct Room: Sendable, Equatable {
        let timers: Int
        let evening: Int
    }

    private let film: DrawnFilm
    private let wishes: [DrawnFilmWish]
    /// Until when every change gets its entry, and until when any does.
    private let near: Int
    private let until: Int
    private let ways: [FigureAgeLevel: DrawnFilmWays]

    /// The shortest time between two entries of the day: each has to be drawn and seen before the next.
    private static let apart = 50
    /// How long before its lanes' hours are over an entry is taken on by another one like it.
    private static let renews = 6_000
    /// `wishes`: what the day wants, by time, from the first moment on; nil: nothing.
    init?(film: DrawnFilm, wishes: [DrawnFilmWish], near: Int, until: Int) {
        guard !wishes.isEmpty else { return nil }
        self.film = film
        self.wishes = wishes
        self.near = near
        self.until = until
        self.ways = film.ages.mapValues(DrawnFilmWays.init)
    }

    private func wish(at moment: Int) -> DrawnFilmWish { wishes.last { $0.at <= moment } ?? wishes[0] }

    /// `first` and his day after it, in as much room as there is; and at the very end one still picture, so that no lane ever counts past its hours,
    /// however late the system is. `leftOut`: the first of the near changes there was no room for; from there on only he counts, and the night.
    func goesOn(from first: [DrawnFilmEntry], in room: Room) -> (entries: [DrawnFilmEntry], leftOut: Int?) {
        var entries: [DrawnFilmEntry] = first
        var timers: Int = first.reduce(0) { $0 + film.timers(of: $1) }
        var leftOut: Int?
        while let last = entries.last, let (due, next) = next(after: last, near: min(near, (leftOut ?? .max) - 1)) {
            let sum: Int = timers + film.timers(of: next)
            // (After an answer the day always takes over: what comes after it in its own film is another answer.)
            let isOwed: Bool = last.place.flatMap { film.ages[last.age]?.busy($0, at: last.at) } != nil
            if leftOut == nil, !isOwed, due <= near, sum > room.timers - room.evening {
                leftOut = due
                continue
            }
            guard isOwed || sum <= room.timers else { break }
            timers = sum
            entries.append(next)
        }
        if let last = entries.last, let still = still(after: last) { entries.append(still) }
        return (entries, leftOut)
    }

    // MARK: - The next entry

    /// The entry after `last`: the next change of the day at the first rest it can wait for, or the same film again before its lanes' hours are
    /// over; and when it was due. nil: nothing has to come.
    private func next(after last: DrawnFilmEntry, near: Int) -> (due: Int, entry: DrawnFilmEntry)? {
        guard let place = last.place, let age = film.ages[last.age], let playing = age.channels[place.channel] else { return nil }
        let free: Int = age.busy(place, at: last.at) ?? last.at + Self.apart
        let due: Int? = ([free] + wishes.map(\.at).filter { $0 > free }).first { calls(at: $0, last, place, near: near) }
        let moment: Int = min(due ?? .max, max(free, place.ends(playing) - Self.renews))
        guard moment < until, let next = entry(at: moment, from: last, place), next.at < place.ends(playing) else { return nil }
        return (moment, next)
    }

    /// Whether the day wants something else at `moment` than what `last` shows.
    private func calls(at moment: Int, _ last: DrawnFilmEntry, _ place: DrawnFilmPlace, near: Int) -> Bool {
        let wish: DrawnFilmWish = wish(at: moment)
        if isAnother(than: last, wish.mood) || place.channel != goal(wish.mood, of: last.age)?.rawValue { return true }
        guard moment > near else { return wish.look != last.look }
        let one: DrawnFilmLook.Scene = wish.look.scene
        let other: DrawnFilmLook.Scene = last.look.scene
        return one.light.paintsNight != other.light.paintsNight || one.placeholder != other.placeholder
    }

    private func goal(_ mood: DrawnFilmMood, of age: FigureAgeLevel) -> DrawnFilmDoing? { film.ages[age]?.film(of: mood.doing) }

    /// Whether somebody of another age is to be there. Nobody is woken for it: asleep he stays who he is until he gets up.
    private func isAnother(than last: DrawnFilmEntry, _ mood: DrawnFilmMood) -> Bool {
        mood.age != last.age && film.ages[mood.age] != nil && goal(mood, of: last.age) != .sleep
    }

    /// The first step from `last` to what the day wants at `moment`, from then on.
    private func entry(at moment: Int, from last: DrawnFilmEntry, _ place: DrawnFilmPlace) -> DrawnFilmEntry? {
        let mood: DrawnFilmMood = wish(at: moment).mood
        guard let ways = ways[last.age], let playing = film.channel(last.age, place.channel), let goal = goal(mood, of: last.age) else { return nil }
        let isAnother: Bool = isAnother(than: last, mood)
        if !isAnother, goal.rawValue == place.channel {
            // The same film in another picture, or only on younger lanes.
            guard let turn = ways.turn(in: place, from: moment) else { return nil }
            let again = DrawnFilmPlace(channel: place.channel, of: playing, at: place.passed(at: turn.at), now: turn.at)
            return shows(.film(again), last.age, at: turn.at)
        }
        if let (turn, leg) = ways.next(from: place, after: moment, to: isAnother ? .posture(.stand) : .doing(goal)) {
            if let leg, let next = ways.place(in: leg.channel, resting: turn.rest.posture, for: leg.aim, at: turn.at) {
                return shows(.film(next), last.age, at: turn.at)
            }
            if leg == nil, isAnother, let next = comes(mood, from: turn.rest.posture, at: turn.at) { return next }
        }
        // No rest leads there: he does it from the next one on.
        let at: Int = ways.turn(in: place, from: moment)?.at ?? moment
        let who: FigureAgeLevel = isAnother ? mood.age : last.age
        guard let doing = self.goal(mood, of: who), let next = self.ways[who]?.beginning(of: doing, at: at) else { return nil }
        return shows(.film(next), who, at: at)
    }

    /// Somebody of another age, standing where the last one stood, on the way to what the day wants.
    private func comes(_ mood: DrawnFilmMood, from posture: DrawnFilm.Posture, at moment: Int) -> DrawnFilmEntry? {
        guard let ways = ways[mood.age], let doing = goal(mood, of: mood.age), let place = ways.place(to: .doing(doing), from: posture, at: moment)
        else { return nil }
        return shows(.film(place), mood.age, at: moment)
    }

    private func shows(_ shows: DrawnFilmEntry.Shows, _ age: FigureAgeLevel, at moment: Int) -> DrawnFilmEntry {
        DrawnFilmEntry(at: moment, age: age, shows: shows, look: wish(at: moment).look)
    }

    /// The last rest before the lanes of `last` leave their hours, as one picture that stands still.
    private func still(after last: DrawnFilmEntry) -> DrawnFilmEntry? {
        guard let place = last.place, let playing = film.channel(last.age, place.channel) else { return nil }
        let end: Int = place.ends(playing)
        guard let turn = ways[last.age]?.turn(in: place, from: max(last.at + Self.apart, end - Self.renews)), turn.at < end else { return nil }
        return shows(.still(turn.rest.posture), last.age, at: turn.at)
    }
}

extension DrawnFilm.Age {
    /// Until when the film of `place` shows an answer, or somebody coming, that goes on at `moment`: the day waits for its end. nil: none does.
    func busy(_ place: DrawnFilmPlace, at moment: Int) -> Int? {
        guard let film = channels[place.channel] else { return nil }
        var stretches: [Range<Int>] = answers.filter { $0.channel == place.channel }.map { $0.lead..<$0.calm }
        if let arrive = passage?.arrive, arrive.channel == place.channel { stretches.append(arrive.from..<arrive.calm) }
        let tenth: Int = film.tenth(place.passed(at: moment))
        return stretches.first { $0.contains(tenth) }.map { moment + $0.upperBound - tenth }
    }
}
