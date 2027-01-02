import Foundation
import VitalsCore

/// Something has happened in the owner's day, and he answers it with a moment of his film (2 January 2027, D-UI-36; docs/plans/2027-01-01-widget-film.md,
/// 3.7; docs/plans/2027-01-01-acts-by-reason.md, section 4). That he gets up when the owner is up and falls asleep at bedtime is not among these: he
/// has to, on the way out of sleep and into it (`DrawnFilmWays`).
///
/// **Once, and in time.** The system asks for a timeline whenever it likes, and the app whenever it has something new. So the widget keeps what he has begun
/// and for what (`DrawnFilmPlayed`), and each call has its time: what cannot begin in it is dropped, and his page changes without it.
///
/// Every moment is a number of tenths of a second since 1970.
struct DrawnFilmCall: Sendable, Equatable {
    let name: DrawnFilm.Moment.Name
    /// What has happened, by its time.
    let of: Int
    /// When he may begin, and until when.
    let from: Int
    let until: Int

    /// For so long after the owner has said how they feel he answers it. The app is in front of the widget then; who comes back later has seen nothing.
    static let said = 1_200

    /// Whether he has answered it already.
    func isAnswered(in played: [DrawnFilmPlayed]) -> Bool { played.contains { $0.name == name && $0.of == of } }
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
    /// The moments of his day in `entries`, each with the one of `calls` it answers, after those in `played`. (Of these one may go on here.)
    func played(in entries: [DrawnFilmEntry], for calls: [DrawnFilmCall], after played: [DrawnFilmPlayed]) -> [DrawnFilmPlayed] {
        entries.reduce(into: played) { all, entry in
            guard let place = entry.place, let (moment, began) = ages[entry.age]?.playing(place, at: entry.at) else { return }
            guard !all.contains(where: { $0.name == moment.name && $0.at == began }) else { return }
            let call: DrawnFilmCall? = calls.first { $0.name == moment.name && ($0.from...$0.until).contains(entry.at) }
            all.append(DrawnFilmPlayed(name: moment.name, at: began, of: call?.of))
        }
    }
}
