import Foundation
import VitalsCore

/// What does not add up in the table, in words: what the widget would show as a hole, a jump, or somebody else. The bake proves the pictures
/// (tools/widget-film); this proves that the widget may trust the numbers.
extension DrawnFilm {

    /// Every problem, by age and channel; empty: the film can be played.
    public var problems: [String] {
        var found: [String] = []
        if !(pxPerUnit > 0 && scale > 0) { found.append("The table has no scale.") }
        if ages.isEmpty { found.append("Nobody is in the film.") }
        for (level, age) in ages.sorted(by: { $0.key < $1.key }) {
            found += age.problems.map { "\(level.rawValue): \($0)" }
        }
        return found
    }
}

extension DrawnFilm.Answer {
    /// How much there has to be of the steady walk or the rest before an answer, at least: the widget lets it begin 1.8 s after the finger or up to
    /// a round of his walk later (`DrawnFilmTouch`), and an entry begins in the lead-in.
    static let roundsAtLeast = 3
    static let restAtLeast = 20
    /// How long the rest is in which the day takes over again (tenths).
    static let calmAtLeast = 30
}

extension DrawnFilm.Passage.Arrive {
    /// How long nobody is there and how long the next one only walks, at least (tenths): the time the walk in takes, and the time in which the one
    /// who stays behind goes out of the picture.
    static let nobodyAtLeast = 80
    static let walkAtLeast = 80
}

extension DrawnFilm.Part {
    /// How long a picture has to stand before an entry may change in it and after, and the shortest rest that holds both (tenths; plan, 3.3).
    public static let quiet = 7
    public static let changeAtLeast = 15

    /// Whether an entry may change here: a rest long enough, over the ground that is the same at every rest.
    public var takesAChange: Bool { rest != nil && length >= Self.changeAtLeast && place == 0 }
}

// MARK: - One age

extension DrawnFilm.Age {
    fileprivate var problems: [String] {
        var found: [String] = []
        if !(tall > 0) { found.append("nobody is so tall.") }
        if channels.isEmpty { found.append("there is no channel.") }
        for (name, channel) in channels.sorted(by: { $0.key < $1.key }) {
            found += channel.problems(strip: ground?.strip).map { "\(name): \($0)" }
        }
        found += sharedHours
        found += restsElsewhere
        for posture in DrawnFilm.Posture.allCases where isNeededStill(posture) && still(posture, near: nil) == nil {
            found.append("there is no picture of somebody standing still as \(posture.rawValue).")
        }
        for answer in answers { found += problems(of: answer).map { "the answer \(answer.name) at \(answer.act) \($0)" } }
        if let ground { found += ground.problems.map { "ground: \($0)" } }
        if let passage { found += problems(of: passage).map { "passage: \($0)" } }
        return found
    }

    /// Whether a channel rests in it, or is mostly it: where nothing may move that one picture stands for the film.
    private func isNeededStill(_ posture: DrawnFilm.Posture) -> Bool {
        channels.values.contains { film in
            !film.parts.isEmpty && (film.posture == posture || film.parts.contains { $0.rest == posture })
        }
    }

    /// Two lanes that read the same hour would show each other's pictures; the ground's lanes have the dates of his.
    private var sharedHours: [String] {
        let inOrder = channels.sorted { ($0.value.hour, $0.key) < ($1.value.hour, $1.key) }
        return zip(inOrder, inOrder.dropFirst()).compactMap { one, next in
            guard one.value.allHours.upperBound > next.value.hour else { return nil }
            return "\(one.key) and \(next.key) share the hour \(next.value.hour)."
        }
    }

    /// At every rest the ground is the same picture, so that an entry can change there and nobody sees it. Only inside an answer, which came when
    /// the ground lay somewhere else, may he stop over another place of it.
    private var restsElsewhere: [String] {
        channels.sorted { $0.key < $1.key }.flatMap { name, channel in
            channel.parts.filter { part in
                let isInAnAnswer: Bool = answers.contains { $0.channel == name && part.at >= $0.lead && part.at < $0.calm }
                return part.kind == .rest && part.place != 0 && !isInAnAnswer
            }.map { "\(name): the ground at the rest at \($0.at) lies at \($0.place), not at 0." }
        }
    }

    /// An answer comes out of a steady walk or a rest, and ends in a rest long enough for the day to take over.
    private func problems(of answer: DrawnFilm.Answer) -> [String] {
        guard let channel = channels[answer.channel], !channel.parts.isEmpty else { return ["is in \(answer.channel), which is no film."] }
        guard answer.lead >= 0, answer.lead < answer.act, answer.act < answer.calm, answer.calm < channel.length,
              let first = channel.part(at: answer.lead), let calm = channel.part(at: answer.calm)
        else { return ["does not lie in its film."] }
        var found: [String] = []
        let lead: DrawnFilm.Part = channel.parts[first]
        let before: Int = answer.act - answer.lead
        if lead.end != answer.act { found.append("does not begin where its lead-in ends.") }
        if let posture = lead.rest {
            if posture != answer.from { found.append("is for \(answer.from.rawValue) and comes out of \(posture.rawValue).") }
            if before < DrawnFilm.Answer.restAtLeast { found.append("has only \(before) tenths of rest before it.") }
        } else if lead.isSteady, lead.round > 0 {
            if answer.from != .walk { found.append("is for \(answer.from.rawValue) and comes out of the walk.") }
            if lead.step(at: answer.lead) != 0 { found.append("has a lead-in that begins in the middle of a step.") }
            if before < DrawnFilm.Answer.roundsAtLeast * lead.round { found.append("has only \(before) tenths of walk before it.") }
        } else {
            found.append("comes out of something that goes on.")
        }
        let end: DrawnFilm.Part = channel.parts[calm]
        if !end.takesAChange || end.at != answer.calm || end.length < DrawnFilm.Answer.calmAtLeast {
            found.append("ends in no rest in which the day could take over.")
        }
        return found
    }

    private func problems(of passage: DrawnFilm.Passage) -> [String] {
        var found: [String] = []
        let walks: [(String, DrawnFilm.Passage.Walk?)] = [
            ("walkOut", passage.walkOut), ("walkOn", passage.walkOn), ("walkIn", passage.walkIn),
        ]
        for (name, walk) in walks {
            guard let walk else { continue }
            let values: Range<Int> = walk.first..<(walk.first + 2 * max(walk.length, 0))
            if walk.length < 1 || walk.x.count != walk.length || values.lowerBound < 0 || values.upperBound > 3_600 {
                found.append("\(name) does not say where each of its pictures stands.")
            }
        }
        let singles: DrawnFilm.Channel? = channels[DrawnFilm.Passage.channel]
        if singles == nil || singles?.parts.isEmpty == false { found.append("there are no single pictures for it.") }
        if let arrive = passage.arrive, !isInOrder(arrive) { found.append("the next one does not come into the film.") }
        return found
    }

    /// Nobody, then the steady walk with the ground at 0, and a rest in which the day takes over.
    private func isInOrder(_ arrive: DrawnFilm.Passage.Arrive) -> Bool {
        guard let channel = channels[arrive.channel], arrive.from >= 0, arrive.from < arrive.level, arrive.level < arrive.calm,
              arrive.calm < channel.length, let nobody = channel.part(at: arrive.from), let walk = channel.part(at: arrive.level),
              let calm = channel.part(at: arrive.calm)
        else { return false }
        let parts: [DrawnFilm.Part] = channel.parts
        let isEmpty: Bool = parts[nobody].kind == .nobody && parts[nobody].end == arrive.level
        let isLevel: Bool = parts[walk].isSteady && parts[walk].at == arrive.level && parts[walk].place == 0
        let steady: Int = parts[walk...].prefix { $0.isSteady }.reduce(0) { $0 + $1.length }
        let isLong: Bool = arrive.level - arrive.from >= DrawnFilm.Passage.Arrive.nobodyAtLeast
            && steady >= DrawnFilm.Passage.Arrive.walkAtLeast
        return isEmpty && isLevel && isLong && parts[calm].at == arrive.calm && parts[calm].takesAChange
    }
}

// MARK: - One channel

extension DrawnFilm.Channel {
    /// `strip`: how long the ground is; nil: there is none.
    fileprivate func problems(strip: Int?) -> [String] {
        var found: [String] = []
        if hour < 100 || hours < 1 || allHours.upperBound > 1_000 { found.append("its hours are \(allHours), not from 100 to 999.") }
        if minutes < 1 || 60 % max(minutes, 1) != 0 { found.append("\(minutes) minutes do not go into an hour.") }
        if widthPx < 1 || heightPx < 1 || originPx.count != 2 { found.append("it has no tile.") }
        // (The shutter is a square as high as the tile.)
        if widthPx > heightPx { found.append("its tile is wider than high, and the shutter does not cover it.") }
        if face.font.isEmpty || face.file.isEmpty { found.append("it has no font.") }
        if stills.values.contains(where: { $0.count != 1 }) { found.append("a picture that stands still is one character.") }
        guard !parts.isEmpty else { return found }
        var at: Int = 0
        for part in parts {
            if part.at != at { found.append("its parts do not join: one ends at \(at), the next begins at \(part.at).") }
            if part.length < 1 { found.append("the part at \(part.at) is empty.") }
            at = part.end
            found += problems(of: part, strip: strip)
        }
        if at != length { found.append("its parts end at \(at) and its film at \(length).") }
        if moves, let strip { found += jumps(strip: strip) }
        if moves, strip == nil { found.append("it moves over no ground.") }
        return found
    }

    private func problems(of part: DrawnFilm.Part, strip: Int?) -> [String] {
        var found: [String] = []
        if part.goesRound {
            let round: Int = max(part.round, 1)
            let isWhole: Bool = part.round > 0 && (0..<round).contains(part.first) && (part.first + part.length) % round == 0
            if !isWhole { found.append("the walk at \(part.at) does not end with a whole round.") }
        }
        if part.kind == .rest, part.rest == nil { found.append("nobody rests as \(part.name), at \(part.at).") }
        if moves, let strip, strip > 0, !(0..<strip).contains(part.place) || part.road < 0 {
            found.append("the ground at \(part.at) lies nowhere.")
        }
        return found
    }

    /// Where one stretch of his walk goes over into the next, his steps go on, and the ground goes on from where it is.
    private func jumps(strip: Int) -> [String] {
        zip(parts, parts.dropFirst()).compactMap { one, next in
            guard one.goesRound, next.goesRound, strip > 0, (one.place + one.road) % strip != next.place else { return nil }
            return "the ground jumps at \(next.at)."
        }
    }
}

// MARK: - The ground

extension DrawnFilm.Ground {
    fileprivate var problems: [String] {
        var found: [String] = []
        if strip < 1 || widthPx < 1 || heightPx < 1 || originPx.count != 2 || scale < 1 { found.append("it has no tile.") }
        if cut.count != 1 || full.count != 1 { found.append("the strip that stands still is one character.") }
        if fonts.isEmpty || fonts.values.contains("") { found.append("it has no font.") }
        let hasBadShutter: Bool = shutters.contains { $0.widthPx < 1 || $0.face.font.isEmpty || $0.face.file.isEmpty }
        if shutters.isEmpty || hasBadShutter { found.append("it has no shutter.") }
        return found
    }
}
