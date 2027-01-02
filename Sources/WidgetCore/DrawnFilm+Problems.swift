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
            found += (age.problems + slips(of: level, age)).map { "\(level.rawValue): \($0)" }
        }
        return found
    }

    /// Who stays behind stands on the ground that goes with the next one's steps, so every picture of it lies where that ground has gone.
    private func slips(of level: FigureAgeLevel, _ age: Age) -> [String] {
        (age.passage?.behind ?? [:]).sorted { $0.key < $1.key }.compactMap { next, stands in
            let comer: Age? = next < level ? ages[next] : nil
            guard let arrive = comer?.passage?.arrive, let film = comer?.channels[arrive.channel], let strip = comer?.ground?.strip else {
                return "passage: no \(next.rawValue) comes up from behind."
            }
            let goesBack: Bool = zip([0] + stands.x, stands.x).allSatisfy { $0 >= $1 }
            let isOnIt: Bool = stands.x.enumerated().allSatisfy { index, x in
                // (Its first picture is due a tenth after the next one is there.)
                let tenth: Int = film.tenth(arrive.comes + 1 + index)
                guard let part = film.part(at: tenth).map({ film.parts[$0] }), part.first == 0 || part.at == tenth,
                      let ground = part.ground(at: tenth, strip: strip)
                else { return true }
                return x == -ground
            }
            return goesBack && isOnIt ? nil : "passage: who stays behind the \(next.rawValue) slides on the ground."
        }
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

extension DrawnFilm.Passage.Pictures {
    /// Whether there is a place on the screen for each of its pictures, and a value for it in the hour the single pictures have.
    fileprivate var isWhole: Bool { length > 0 && x.count == length && first >= 0 && first + 2 * length <= 3_600 }
    /// Whether he goes on from the place, and beyond the last picture.
    fileprivate var goesOn: Bool { x.first == 0 && road > x.max() ?? 0 }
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
        for moment in moments { found += problems(of: moment).map { "the moment \(moment.name.rawValue) at \(moment.begin) \($0)" } }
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

    /// At every rest the ground is the same picture, so that an entry can change there and nobody sees it. Only where none may change may he stop
    /// over another place of it: inside an answer, which came when the ground lay somewhere else, and inside a moment.
    private var restsElsewhere: [String] {
        channels.sorted { $0.key < $1.key }.flatMap { name, channel in
            let stretches: [Range<Int>] = stretches(in: name)
            return channel.parts.filter { part in
                part.kind == .rest && part.place != 0 && !stretches.contains { $0.contains(part.at) }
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
        if !channel.parts[calm].isCalm(from: answer.calm) { found.append("ends in no rest in which the day could take over.") }
        return found
    }

    /// A moment begins in a rest in which an entry may change, and ends in one long enough for the day to take over. What one ends in is not what
    /// another one begins in.
    private func problems(of moment: DrawnFilm.Moment) -> [String] {
        guard let channel = channels[moment.channel], !channel.parts.isEmpty else { return ["is in \(moment.channel), which is no film."] }
        guard moment.begin >= 0, moment.calm < channel.length, let first = channel.part(at: moment.begin), let last = channel.part(at: moment.calm),
              first < last
        else { return ["does not lie in its film."] }
        var found: [String] = []
        let begins: DrawnFilm.Part = channel.parts[first]
        if begins.rest != moment.from { found.append("is for \(moment.from.rawValue) and comes out of something else.") }
        if begins.end - moment.begin < DrawnFilm.Part.changeAtLeast || begins.place != 0 {
            found.append("begins in no rest in which an entry could change.")
        }
        let ends: DrawnFilm.Part = channel.parts[last]
        if !ends.isCalm(from: moment.calm) || ends.rest != moment.to { found.append("ends in no rest in which the day could take over.") }
        let own: Range<Int> = moment.begin..<(moment.calm + DrawnFilm.Answer.calmAtLeast)
        if stretches(in: moment.channel).filter(own.overlaps).count > 1 { found.append("has no rests of its own.") }
        return found
    }

    private func problems(of passage: DrawnFilm.Passage) -> [String] {
        var found: [String] = []
        let walks: [(String, DrawnFilm.Passage.Pictures?)] = [("walkOut", passage.walkOut), ("walkOn", passage.walkOn)]
        for (name, walk) in walks {
            guard let walk else { continue }
            if !walk.isWhole { found.append("\(name) does not say where each of its pictures stands.") }
            if !walk.goesOn { found.append("\(name) does not go on from the place.") }
        }
        for (next, stands) in passage.behind.sorted(by: { $0.key < $1.key }) where !stands.isWhole {
            found.append("behind the \(next.rawValue) does not say where each of its pictures stands.")
        }
        let singles: DrawnFilm.Channel? = channels[DrawnFilm.Passage.channel]
        if singles == nil || singles?.parts.isEmpty == false { found.append("there are no single pictures for it.") }
        if let arrive = passage.arrive { found += problems(of: arrive, passage.walkOn) }
        return found
    }

    /// Nobody, then somebody whom the ground takes up in the middle of a round, then the steady walk, and a rest in which the day takes over.
    private func problems(of arrive: DrawnFilm.Passage.Arrive, _ walk: DrawnFilm.Passage.Pictures?) -> [String] {
        guard let channel = channels[arrive.channel], arrive.from >= 0, arrive.from < arrive.comes, arrive.comes < arrive.level,
              arrive.level < arrive.calm, arrive.calm < channel.length, let first = channel.part(at: arrive.from),
              let last = channel.part(at: arrive.calm), first + 2 < last
        else { return ["the next one does not come into the film."] }
        let parts: [DrawnFilm.Part] = channel.parts
        let comes: DrawnFilm.Part = parts[first + 1]
        let steady: Int = parts[(first + 2)...].prefix { $0.isSteady }.reduce(0) { $0 + $1.length }
        let isEmpty: Bool = parts[first].kind == .nobody && arrive.comes - arrive.from >= DrawnFilm.Passage.Arrive.nobodyAtLeast
        let isTakenUp: Bool = comes.takesUp(after: parts[first]) && comes.tenths == arrive.comes..<arrive.level && comes.place == 0
        let isCalm: Bool = steady >= DrawnFilm.Passage.Arrive.walkAtLeast && parts[last].isCalm(from: arrive.calm)
        guard isEmpty, isTakenUp, isCalm else { return ["the next one does not come into the film."] }
        guard let walk, walk.length == comes.round, walk.length > 0 else { return ["the next one has no walk of so many pictures to come in."] }
        var found: [String] = []
        // His steps are what he comes forward on the screen and what the ground goes back, together; they are whole pixels, a round of them is even.
        let steps: Double = Double(walk.road * comes.length) / Double(walk.length)
        if abs(Double(comes.road - arrive.x) - steps) >= 2 { found.append("the next one slides as the ground sets off.") }
        if channel.originPx.first ?? 0 <= -arrive.x { found.append("the tile does not reach back to where the next one comes.") }
        return found
    }
}

extension DrawnFilm.Age {
    /// The stretches of a channel that are one piece: an answer, a moment, somebody who comes. The rest they end in is not in them.
    func stretches(in channel: String) -> [Range<Int>] {
        var found: [Range<Int>] = []
        func add(_ name: String, _ begin: Int, _ end: Int) {
            if name == channel, begin < end { found.append(begin..<end) }
        }
        for answer in answers { add(answer.channel, answer.lead, answer.calm) }
        for moment in moments { add(moment.channel, moment.begin, moment.calm) }
        if let arrive = passage?.arrive { add(arrive.channel, arrive.from, arrive.calm) }
        return found
    }
}

extension DrawnFilm.Part {
    /// Whether the day may take over in it from the tenth `calm` on.
    fileprivate func isCalm(from calm: Int) -> Bool { takesAChange && at == calm && length >= DrawnFilm.Answer.calmAtLeast }

    /// Whether the ground takes somebody up in it, who was not there before.
    fileprivate func takesUp(after before: DrawnFilm.Part?) -> Bool { name == Self.comes && walks && round > 0 && before?.kind == .nobody }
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
        found += steps
        if at != length { found.append("its parts end at \(at) and its film at \(length).") }
        if moves, let strip { found += jumps(strip: strip) }
        if moves, strip == nil { found.append("it moves over no ground.") }
        return found
    }

    private func problems(of part: DrawnFilm.Part, strip: Int?) -> [String] {
        var found: [String] = []
        if part.kind == .rest, part.rest == nil { found.append("nobody rests as \(part.name), at \(part.at).") }
        if moves, let strip, strip > 0, !(0..<strip).contains(part.place) || part.road < 0 {
            found.append("the ground at \(part.at) lies nowhere.")
        }
        return found
    }

    /// Every stretch of his walk begins with a round and ends with one, so that an entry can go on with another film in the same step. Only the
    /// ground takes somebody up in the middle of a round, and the stretch after that begins in the step this one ends in.
    private var steps: [String] {
        var found: [String] = []
        var before: DrawnFilm.Part?
        var begins: Int = 0
        for part in parts {
            defer { before = part }
            guard part.goesRound else {
                begins = 0
                continue
            }
            let ends: Int = part.round > 0 ? (part.first + part.length) % part.round : -1
            if part.takesUp(after: before) {
                begins = ends
                continue
            }
            if part.first != begins { found.append("the walk at \(part.at) begins in the middle of a step.") }
            if ends != 0 { found.append("the walk at \(part.at) does not end with a whole round.") }
            begins = 0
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
