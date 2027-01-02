import Foundation
import VitalsCore

/// His answer to a finger (docs/plans/2027-01-01-widget-film.md, 3.3).
///
/// **He goes on in the same step.** Every answer stands in a film of its own behind a lead-in of plain walking, or of rest. Where he walks when he
/// is touched, the new entry begins in that lead-in, in the very step he is in and over the ground as it lies, so that the answer comes when a round
/// of his walk begins, soon after the finger. No look with a fixed smile waits in between: three pencil strokes say that he has felt it.
///
/// **In the middle of something he ends it first.** Then the film on the screen goes on, and a second entry brings the answer as soon as he walks
/// or rests again. His scenes follow each other closely, with rests of three to seven tenths between them, so that second entry takes a short one
/// too: it is made by then and has only to be put up.
///
/// **No cut comes before a quick answer.** Until the system has the new timeline on the screen the old film goes on, for a second and more after the
/// finger. So the answer's film takes over only where the old one still shows the same picture by then (`goesOn`): with less he had often begun his next
/// act when the new timeline threw him back into the walk before it (the review of 2 January 2027: after one touch in nine, and nobody heeds a screen
/// more than after touching it). Half of all fingers wait two and a half seconds for their answer, nine of ten no more than five and a half, and the last
/// ones ten: there he is in the middle of a dash, or getting up slowly.
struct DrawnFilmTouch {

    // What a phone will tell: how long the system takes from the finger to the picture it draws of the new timeline. All in tenths of a second.

    /// The answer begins no sooner than this after the finger: until then the old film may be on the screen, and nobody would see how it begins.
    static let soonest = 18
    /// Nor sooner than this after its entry is due, which the system has still to put up.
    static let margin = 8
    /// And so long after its timeline is made the old film may be there too, where the system was late with asking for it. An answer that takes over before
    /// that begins in the picture the old film still shows then. (The simulator's fingers saw the new one 0.5 to 1.3 s after them; a phone was not
    /// measured yet.)
    static let goesOn = 16
    /// An entry that is due later is in the system's hands by then, and may come a little late: so long he has still to walk in the old film, or to rest,
    /// for a tenth or two into the next scene he looks as he did in the rest.
    static let walks = 6
    static let rests = 3
    /// How long he may go on with what he is doing before he answers: longer than any dash takes, with the catching of breath after it. He is seen to do
    /// that all the while, so that even such a late answer is one. In a workout, where he runs for a minute, none comes; the strokes have to do.
    static let patience = 130

    /// The entry of an answer: from when on, and the place in its film.
    struct Met: Equatable {
        let at: Int
        let place: DrawnFilmPlace
        let answer: DrawnFilm.Answer
        /// When the answer's first picture is due.
        let begins: Int
    }

    private let age: DrawnFilm.Age
    /// Which answer the touch gets, by its place in a row of them (`DrawnFigureTouchRule.answer`).
    private let order: Int
    private let touched: Int
    private let now: Int

    init(_ age: DrawnFilm.Age, order: Int, touched: Int, now: Int) {
        self.age = age
        self.order = order
        self.touched = touched
        self.now = now
    }

    /// The answer to somebody in the film of `place`, in the first stretch of it from `moment` on that takes one; nil: none does in good time.
    /// - `moment`: now; or when that film comes on the screen, if it was due just then.
    func met(in place: DrawnFilmPlace, from moment: Int) -> Met? {
        guard let film = age.channels[place.channel] else { return nil }
        let passed: Int = place.passed(at: moment)
        guard var index = film.part(at: passed) else { return nil }
        var begins: Int = moment - film.tenth(passed) + film.parts[index].at
        // (Nor later than the rest in which an answer ends that he is giving already: what comes after it in its film is another one.)
        let until: Int = min(touched + Self.patience, age.busy(place, at: moment) ?? .max)
        /// From then on the new timeline is on the screen.
        let isThere: Int = max(now + Self.goesOn, touched + Self.soonest)
        while begins <= until {
            let part: DrawnFilm.Part = film.parts[index]
            let at: Int = max(moment, begins)
            let least: Int = max(part.rest != nil ? Self.rests : Self.walks, isThere - at)
            if begins + part.length - at >= least, let met = met(part, at: at, tenth: part.at + at - begins) { return met }
            begins += part.length
            index = (index + 1) % film.parts.count
        }
        return nil
    }

    /// The answer out of `part`, in which he is at `tenth` at the moment `at`.
    private func met(_ part: DrawnFilm.Part, at: Int, tenth: Int) -> Met? {
        let least: Int = max(touched + Self.soonest, at + Self.margin) - at
        let ground: Int = part.ground(at: tenth, strip: strip) ?? 0
        if part.isSteady, let step = part.step(at: tenth) {
            let round: Int = part.round
            let next: Int = (round - step) % round
            let wait: Int = next + max(least - next + round - 1, 0) / round * round
            let fitting: [DrawnFilm.Answer] = answers(from: .walk, after: wait).filter { lead(of: $0)?.round == round }
            // The one over the ground as it lies; where there is none, the ground changes its place while the system holds the picture.
            return meets(fitting.min { away($0, wait, ground) < away($1, wait, ground) }, at: at, wait: wait)
        }
        guard let posture = part.rest else { return nil }
        return meets(answers(from: posture, after: least).first { away($0, least, ground) == 0 }, at: at, wait: least)
    }

    private func meets(_ answer: DrawnFilm.Answer?, at: Int, wait: Int) -> Met? {
        guard let answer, let film = age.channels[answer.channel] else { return nil }
        let place = DrawnFilmPlace(channel: answer.channel, of: film, at: answer.act - wait, now: at)
        return Met(at: at, place: place, answer: answer, begins: at + wait)
    }

    /// Those he has in `posture`, with a lead-in of `wait` at least, in the order asked for; where there is none of it the last one before it, where
    /// there is none of these either the first.
    private func answers(from posture: DrawnFilm.Posture, after wait: Int) -> [DrawnFilm.Answer] {
        let all: [DrawnFilm.Answer] = age.answers.filter { $0.from == posture && $0.act - $0.lead >= wait }
        let orders: Set<Int> = Set(all.map(\.order))
        let given: Int? = orders.filter { $0 <= order }.max() ?? orders.min()
        return all.filter { $0.order == given }
    }

    private func lead(of answer: DrawnFilm.Answer) -> DrawnFilm.Part? {
        guard let film = age.channels[answer.channel] else { return nil }
        return film.part(at: answer.lead).map { film.parts[$0] }
    }

    /// How far off `ground` the ground lies `wait` before `answer`, the shorter way round the strip.
    private func away(_ answer: DrawnFilm.Answer, _ wait: Int, _ ground: Int) -> Int {
        guard strip > 0, let there = lead(of: answer)?.ground(at: answer.act - wait, strip: strip) else { return 0 }
        let apart: Int = abs(there - ground)
        return min(apart, strip - apart)
    }

    private var strip: Int { age.ground?.strip ?? 0 }
}
