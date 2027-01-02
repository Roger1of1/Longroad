import Foundation
import VitalsCore

/// Something has happened in the owner's day, and he answers it with a moment of his film (2 January 2027, D-UI-36; docs/plans/2027-01-01-widget-film.md,
/// 3.7; docs/plans/2027-01-01-acts-by-reason.md, section 4). That he gets up when the owner is up and falls asleep at bedtime is not among these: he
/// has to, on the way out of sleep and into it (`DrawnFilmWays`).
///
/// **Once, and in time.** The system asks for a timeline whenever it likes, and the app whenever it has something new. So the widget keeps what he has begun
/// and for what (`DrawnFilmPlayed`), and since when it has known of what he has yet to answer (`DrawnFilmRecord.heard`). Each call has its time: what
/// cannot begin in it is dropped, and his page changes without it.
///
/// Every moment is a number of tenths of a second since 1970.
struct DrawnFilmCall: Codable, Sendable, Hashable {
    let name: DrawnFilm.Moment.Name
    /// What has happened, by its time.
    let of: Int
    /// When he may begin, and until when.
    let from: Int
    let until: Int

    /// For so long after the owner has said how they feel he answers it. The app is in front of the widget then; who comes back later has seen nothing.
    static let said = 1_200
    /// And for so long after the widget has heard of a workout that is over, or the energy has dropped.
    static let workout = 18_000
    static let drop = 6_000
    /// What ends or begins by a few minutes sooner or later in the next picture, when more is known of it, is the same workout, and the same drop.
    private static let same = 18_000
    /// That energy drops is nothing to tell so soon after another moment of his day.
    private static let alone = 18_000

    /// Whether he has answered it already.
    func isAnswered(in played: [DrawnFilmPlayed]) -> Bool {
        played.contains { one in one.of.map { isSame(one.name, of: $0) } ?? false }
    }

    /// Whether the last timeline had this one already.
    func isSame(as other: DrawnFilmCall) -> Bool { isSame(other.name, of: other.of) }

    private func isSame(_ name: DrawnFilm.Moment.Name, of other: Int) -> Bool {
        let isExact: Bool = name == .saidGood || name == .saidTired
        return name == self.name && abs(other - of) <= (isExact ? 0 : Self.same)
    }

    /// Whether he has done something else just before `moment`, and this one is no more than another yawn.
    func isTooSoon(at moment: Int, after played: [DrawnFilmPlayed]) -> Bool {
        name == .energyDrops && played.contains { abs($0.at - moment) < Self.alone }
    }
}

/// A moment of his day that he has begun, or will in this timeline.
struct DrawnFilmPlayed: Codable, Sendable, Hashable {
    let name: DrawnFilm.Moment.Name
    /// When its first picture is due.
    let at: Int
    /// What it answers (`DrawnFilmCall.of`); nil: nothing but the hour of his day.
    let of: Int?

    /// How long the widget remembers it: longer than anything that calls for one lasts.
    static let remembered = 108_000
}

extension DrawnFilm {
    /// The moments of his day in the timeline of `entries`, each with the one of `calls` it answers, after those in `played`, which are the last one's: what
    /// had begun when this one does, and of what was to begin just then only what is taken along here. (A finger or an answer may have come in between.)
    func played(in entries: [DrawnFilmEntry], for calls: [DrawnFilmCall], after played: [DrawnFilmPlayed]) -> [DrawnFilmPlayed] {
        guard let start = entries.first?.at else { return played }
        return entries.reduce(into: played.filter { $0.at <= start }) { all, entry in
            guard let place = entry.place, let (moment, began) = ages[entry.age]?.playing(place, at: entry.at) else { return }
            func isIt(_ one: DrawnFilmPlayed) -> Bool { one.name == moment.name && one.at == began }
            guard !all.contains(where: isIt) else { return }
            let call: DrawnFilmCall? = calls.first { $0.name == moment.name && ($0.from...$0.until).contains(entry.at) }
            all.append(played.first(where: isIt) ?? DrawnFilmPlayed(name: moment.name, at: began, of: call?.of))
        }
    }
}
