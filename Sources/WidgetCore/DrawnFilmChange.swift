import Foundation
import SceneEngine
import SceneRendering
import VitalsCore

/// How far a widget shows the road behind the place where its person stands, and before it: pixels of the film, along the picture's width.
public struct DrawnFilmEdges: Sendable, Equatable, Hashable, Codable {
    public let behind: Int
    public let before: Int

    public init(behind: Int, before: Int) {
        self.behind = behind
        self.before = before
    }
}

/// One goes and another comes, in one entry (docs/plans/2027-01-01-widget-film.md, 3.5; `DrawnFilm.Passage`). Somebody younger comes up from behind
/// and passes the one who stands there, and the picture goes along: the other one stays behind. Before somebody older the younger one goes ahead and
/// out of the picture, while the other one comes into it at the back and stops at the place.
///
/// Who comes is the entry's own person. All there is to see follows from these three (`DrawnFilm.crossing`), so a timeline made in the middle of it
/// asks for the very texts that are on the screen.
public struct DrawnFilmChange: Sendable, Equatable, Hashable, Codable {
    /// Who stood there until now.
    public let leaves: FigureAgeLevel
    /// The moment of the entry it began with, in tenths of a second since 1970.
    public let begins: Int
    /// Of a whole way only what the widget shows is made into texts.
    public let edges: DrawnFilmEdges

    public init(leaves: FigureAgeLevel, begins: Int, edges: DrawnFilmEdges) {
        self.leaves = leaves
        self.begins = begins
        self.edges = edges
    }
}

extension DrawnFilm {
    /// How far a widget of `size` shows a road of `slope` round the place where he stands.
    public func edges(canvas: SceneCanvas, slope: SlopeTier, size: CGSize) -> DrawnFilmEdges {
        let reach: (behind: Double, before: Double) = SceneLivingStand.reach(canvas: canvas, slope: slope, size: size)
        return DrawnFilmEdges(behind: Int((reach.behind * pxPerUnit).rounded(.up)), before: Int((reach.before * pxPerUnit).rounded(.up)))
    }
}

// MARK: - The change, worked out

extension DrawnFilm {
    /// Who is where in a change of the person, from its first moment to the one at which the day takes over. Every moment is a number of tenths of a
    /// second since 1970.
    struct Crossing: Sendable, Equatable {
        /// A picture that stands on the screen once: from `due` until `gone`, `x` pixels from the place. In its font it is the value `picture`, and
        /// the one before it, where that one stood, the value before.
        struct Single: Sendable, Equatable {
            let age: FigureAgeLevel
            let picture: Int
            let x: Int
            let due: Int
            let gone: Int
        }

        /// A film that goes on with somebody, and the moment at which it shows that one first.
        struct Film: Sendable, Equatable {
            let place: DrawnFilmPlace
            let shows: Int
        }

        /// Until when the one who leaves stands at the place, as before the change.
        let stays: Int
        let leaves: [Single]
        let comes: [Single]
        /// From when on the one who comes stands at the place, where the ground stood still for the way in; nil: a film shows that one.
        let stands: Int?
        /// The film that takes up somebody who comes up from behind.
        let film: Film?
        /// When the day takes over: the one who comes has stood there for a while.
        let ends: Int
    }

    /// The change of the person from `change.leaves` to `age`; nil: the film does not have it.
    func crossing(_ change: DrawnFilmChange, to age: FigureAgeLevel) -> Crossing? {
        guard once != nil, let leaver = ages[change.leaves], let comer = ages[age] else { return nil }
        return age < change.leaves ? passes(change, leaver, age, comer) : follows(change, leaver, age, comer)
    }

    /// The younger one goes ahead, over a ground at rest, and while the last of that one is still to be seen the older one comes in.
    private func follows(_ change: DrawnFilmChange, _ leaver: Age, _ age: FigureAgeLevel, _ comer: Age) -> Crossing? {
        guard let out = leaver.passage?.walkOut, let way = comer.passage?.walkIn, let before = leaver.channels[Passage.channel],
              let after = comer.channels[Passage.channel], let last = out.seen(in: before, change.edges)?.last,
              let first = way.seen(in: after, change.edges)?.first
        else { return nil }
        let sets: Int = change.begins + Crossing.rests
        let comes: Int = sets + out.at[last] + 1 - Crossing.together - way.at[first]
        let stands: Int = comes + way.length
        return Crossing(
            stays: sets, leaves: out.singles(change.leaves, from: sets, 0...last), comes: way.singles(age, from: comes, first...(way.x.count - 1)),
            stands: stands, film: nil, ends: stands + Part.quiet
        )
    }

    /// The younger one comes up from behind and goes on over a ground that goes along, and with it the one who stands there.
    private func passes(_ change: DrawnFilmChange, _ leaver: Age, _ age: FigureAgeLevel, _ comer: Age) -> Crossing? {
        guard let up = comer.passage?.comeUp, let arrive = comer.passage?.arrive, let behind = leaver.passage?.behind[age],
              let before = leaver.channels[Passage.channel], let after = comer.channels[Passage.channel],
              let first = up.seen(in: after, change.edges)?.first, let last = behind.seen(in: before, change.edges)?.last, let end = up.at.last
        else { return nil }
        let comes: Int = change.begins + Crossing.rests - up.at[first]
        /// The film's own first tenth: the last of the pictures is the first one it shows.
        let origin: Int = comes + end - arrive.film
        guard change.begins - origin >= max(arrive.from, DrawnFilmPlace.begins) else { return nil }
        let goes: Int = origin + arrive.comes + 1
        // (The lanes are bare, and one of them may be a tenth late: so long the last picture stays.)
        let singles: [Crossing.Single] = up.singles(age, from: comes, first...(up.x.count - 1), until: origin + arrive.film + 1)
        return Crossing(
            stays: goes, leaves: behind.singles(change.leaves, from: goes, 0...last), comes: singles, stands: nil,
            film: Crossing.Film(place: DrawnFilmPlace(channel: arrive.channel, origin: origin), shows: origin + arrive.film),
            ends: origin + arrive.calm + Part.quiet
        )
    }
}

extension DrawnFilm.Crossing {
    /// How long the one who stands there goes on standing when the entry has changed: the system holds the picture then.
    static let rests = 8
    /// For so many tenths one sees both, the last of the one who goes ahead and the first of the one who follows.
    static let together = 8
}

extension DrawnFilm.Passage.Pictures {
    /// Those of its pictures of which a widget shows something, by the edges of their tile.
    fileprivate func seen(in film: DrawnFilm.Channel, _ edges: DrawnFilmEdges) -> ClosedRange<Int>? {
        let inside: [Int] = x.indices.filter { index in
            let left: Int = x[index] - (film.originPx.first ?? 0)
            return left < edges.before && left + film.widthPx > -edges.behind
        }
        guard let first = inside.first, let last = inside.last else { return nil }
        return first...last
    }

    /// The pictures `wanted` when the first of all is due at `start`, each until the next one is due; the last of all until the way is over, or `until`.
    fileprivate func singles(
        _ age: FigureAgeLevel, from start: Int, _ wanted: ClosedRange<Int>, until: Int? = nil
    ) -> [DrawnFilm.Crossing.Single] {
        wanted.map { index in
            let gone: Int = index + 1 < at.count ? start + at[index + 1] : until ?? start + length
            return DrawnFilm.Crossing.Single(age: age, picture: first + 2 * index + 1, x: x[index], due: start + at[index], gone: gone)
        }
    }
}
