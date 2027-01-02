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

    /// Who stays behind stands on the ground that goes with the next one's steps, so every picture of it lies where that ground has gone; and where that
    /// ground is still gathering speed, the steps of the one who comes are true to it all the same.
    private func slips(of level: FigureAgeLevel, _ age: Age) -> [String] {
        (age.passage?.behind ?? [:]).sorted { $0.key < $1.key }.flatMap { next, stands -> [String] in
            let comer: Age? = next < level ? ages[next] : nil
            guard let arrive = comer?.passage?.arrive, let film = comer?.channels[arrive.channel], let strip = comer?.ground?.strip else {
                return ["passage: no \(next.rawValue) comes up from behind."]
            }
            var found: [String] = []
            let goesBack: Bool = zip([0] + stands.x, stands.x).allSatisfy { $0 >= $1 } && stands.at == Array(stands.x.indices)
            let isOnIt: Bool = stands.x.enumerated().allSatisfy { index, x in
                // (Its first picture is due a tenth after the ground has set off.)
                let tenth: Int = film.tenth(arrive.comes + 1 + index)
                guard let part = film.part(at: tenth).map({ film.parts[$0] }), part.first == 0 || part.at == tenth,
                      let ground = part.ground(at: tenth, strip: strip)
                else { return true }
                return x == -ground
            }
            if !goesBack || !isOnIt { found.append("passage: who stays behind the \(next.rawValue) slides on the ground.") }
            if let up = comer?.passage?.comeUp, let pace = comer?.pace(in: arrive) {
                // How far the next one has come on the ground itself, from where the ground sets off until the film takes over.
                let on: [Int] = (arrive.comes...max(arrive.film, arrive.comes)).compactMap { tenth in
                    let gone: Int = tenth - arrive.comes
                    guard let x = up.x(atEndLess: arrive.film - tenth), gone <= stands.x.count else { return nil }
                    return x - (gone > 0 ? stands.x[gone - 1] : 0)
                }
                let isTrue: Bool = zip(on, on.dropFirst()).allSatisfy { abs(Double($1 - $0) - pace) < 2 }
                if !isTrue { found.append("passage: the \(next.rawValue) slides as the ground sets off.") }
            }
            return found
        }
    }
}

extension DrawnFilm.Age {
    /// How far the one who comes goes in a tenth, in pixels, once the ground goes with the steps.
    fileprivate func pace(in arrive: DrawnFilm.Passage.Arrive) -> Double? {
        let walk: DrawnFilm.Part? = channels[arrive.channel]?.parts.first { part in
            part.at >= arrive.level && part.isSteady && part.round > 0 && part.first == 0 && part.length % part.round == 0
        }
        return walk.map { Double($0.road) / Double($0.length) }
    }
}

extension DrawnFilm.Answer {
    /// How much there has to be of the steady walk or the rest before an answer, at least: the widget lets it begin 1.8 s after the finger or up to
    /// a round of his walk later (`DrawnFilmTouch`), and an entry begins in the lead-in.
    static let roundsAtLeast = 3
    static let restAtLeast = 20
    /// How long the rest is in which the day takes over again (tenths). The entry that does comes in its first second; what is left is for a system that
    /// brings it late: in the next part of the film he would answer once more, and nobody has touched him.
    static let calmAtLeast = 150
}

extension DrawnFilm.Passage.Arrive {
    /// How long nobody is there and how long the next one only walks, at least (tenths): the time the walk in takes, and the time in which the one
    /// who stays behind goes out of the picture.
    static let nobodyAtLeast = 80
    static let walkAtLeast = 80
}

extension DrawnFilm.Passage {
    /// How far from the place somebody is out of the widest widget, behind it and before it, in pixels.
    static let outBehind = 460
    static let outBefore = 940
    /// How near the place the film has to take over from the single pictures: on a hill its tile is bent about the place, and not about his feet.
    static let filmWithin = 40
    /// How far from the place the first picture of somebody who sets off may stand: until then he stands still.
    static let setsOffWithin = 12
}

extension DrawnFilm.Passage.Pictures {
    /// Its values, two a picture, in the hour the single pictures have.
    var values: Range<Int> { first..<(first + 2 * max(x.count, 0)) }
    /// Whether there is a place on the screen for each of its pictures, a moment at which it is due, and a value for it.
    fileprivate var isWhole: Bool {
        guard !x.isEmpty, x.count == at.count, at.first == 0 else { return false }
        let stand: [Int] = zip(at, at.dropFirst() + [length]).map { $1 - $0 }
        return stand.allSatisfy { (1...Self.standsAtMost).contains($0) } && first >= 0 && values.upperBound <= 3_600
    }
    /// How long one of its pictures may stand, in tenths: its shutters are open together for no longer than a second, from a tenth before it is due.
    static let standsAtMost = 9
    /// Whether he goes forward in it, picture by picture, from a place in the one range to a place in the other.
    fileprivate func leads(from begins: ClosedRange<Int>, to ends: ClosedRange<Int>) -> Bool {
        guard let one = x.first, let last = x.last, begins.contains(one), ends.contains(last) else { return false }
        return zip(x, x.dropFirst()).allSatisfy { $0 <= $1 }
    }
    /// Where the picture stands that is due so many tenths before the last one; nil: none is.
    fileprivate func x(atEndLess tenths: Int) -> Int? {
        guard let last = at.last, x.count == at.count else { return nil }
        return at.firstIndex(of: last - tenths).map { x[$0] }
    }
}

extension DrawnFilm.Moment.Name {
    /// The postures he may be found in, and the one he is in when it is over.
    var from: [DrawnFilm.Posture] {
        switch self {
        case .up, .upShort: [.sleep]
        case .asleep: [.seat]
        case .workoutOver, .energyDrops, .saidGood, .saidTired: [.seat, .stand]
        }
    }
    var to: DrawnFilm.Posture { self == .asleep ? .sleep : .seat }
    /// He gets up in it, and stands a while before he sets off: there somebody else comes, if the night has made one.
    var getsUp: Bool { self == .up || self == .upShort }
}

extension DrawnFilm.Part {
    /// How long a picture has to stand before an entry may change in it and after, and the shortest rest that holds both (tenths; plan, 3.3).
    public static let quiet = 7
    public static let changeAtLeast = 15
    /// How long the day may have to wait for such a rest in one of its films, and another person for a stand in those of the seat, at the most.
    static let doorWithin = 1_800
    static let standWithin = 2_400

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
        found += doors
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

    /// The day comes into its films and leaves them only through the rests in which an entry may change, so these have to come often enough. Into
    /// sleep and out of it none of the films leads, but the moments do.
    private var doors: [String] {
        var found: [String] = []
        for doing in DrawnFilmDoing.allCases {
            guard let film = channels[doing.rawValue], !film.parts.isEmpty else { continue }
            let (name, door, stand) = (doing.rawValue, DrawnFilm.Part.doorWithin, DrawnFilm.Part.standWithin)
            if film.longest(without: { $0.takesAChange }) > door { found.append("\(name): for more than \(door) tenths no entry could change.") }
            if doing.rest == .seat, film.longest(without: { $0.takesAChange && $0.rest == .stand }) > stand {
                found.append("\(name): for more than \(stand) tenths nobody stands where another one could come.")
            }
            guard doing == .sleep else { continue }
            if film.parts.contains(where: { $0.rest != nil && $0.rest != .sleep }) { found.append("\(name): he rests in it awake.") }
            for missing in [DrawnFilm.Moment.Name.asleep, .up] where !moments.contains(where: { $0.name == missing }) {
                found.append("\(name): there is no moment \(missing.rawValue) that leads \(missing == .up ? "out of" : "into") it.")
            }
        }
        return found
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
        if !moment.name.from.contains(moment.from) || moment.to != moment.name.to {
            found.append("leads from \(moment.from.rawValue) to \(moment.to.rawValue).")
        }
        if moments.count(where: { $0.name == moment.name && $0.from == moment.from }) > 1 { found.append("is there twice.") }
        if moment.name.getsUp, stand(in: moment) == nil { found.append("has no stand in which another one could come.") }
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
        typealias Passage = DrawnFilm.Passage
        var found: [String] = []
        let (place, left, right): (ClosedRange<Int>, ClosedRange<Int>, ClosedRange<Int>) = (0...0, -3_000...(-Passage.outBehind), Passage.outBefore...3_000)
        var ways: [(name: String, pictures: Passage.Pictures, from: ClosedRange<Int>, to: ClosedRange<Int>)] = []
        if let out = passage.walkOut { ways.append(("walkOut", out, 0...Passage.setsOffWithin, right)) }
        if let way = passage.walkIn { ways.append(("walkIn", way, left, place)) }
        if let up = passage.comeUp { ways.append(("comeUp", up, left, -Passage.filmWithin...(-1))) }
        for way in ways {
            if !way.pictures.isWhole { found.append("\(way.name) does not say where each of its pictures stands, and when.") }
            if !way.pictures.leads(from: way.from, to: way.to) { found.append("\(way.name) is not the whole way.") }
        }
        let behind: [(name: String, pictures: Passage.Pictures)] = passage.behind.sorted { $0.key < $1.key }.map { ("behind the \($0.key.rawValue)", $0.value) }
        for stands in behind {
            if !stands.pictures.isWhole { found.append("\(stands.name) does not say where each of its pictures stands, and when.") }
            if stands.pictures.x.last ?? 0 > -Passage.outBehind { found.append("\(stands.name) is not the whole way.") }
        }
        let values: [Range<Int>] = (ways.map(\.pictures.values) + behind.map(\.pictures.values)).sorted { $0.lowerBound < $1.lowerBound }
        for (one, next) in zip(values, values.dropFirst()) where one.upperBound > next.lowerBound {
            found.append("two of its ways share the second \(next.lowerBound).")
        }
        let singles: DrawnFilm.Channel? = channels[Passage.channel]
        if singles == nil || singles?.parts.isEmpty == false { found.append("there are no single pictures for it.") }
        if let arrive = passage.arrive { found += problems(of: arrive, passage.comeUp) }
        if passage.arrive == nil, passage.comeUp != nil { found.append("the next one comes up, and no film goes on with him.") }
        return found
    }

    /// Nobody, then somebody whom the ground takes up in the middle of a round, then the steady walk, and a stand in which the day takes over.
    private func problems(of arrive: DrawnFilm.Passage.Arrive, _ up: DrawnFilm.Passage.Pictures?) -> [String] {
        guard let channel = channels[arrive.channel], arrive.from >= 0, arrive.from < arrive.comes, arrive.comes < arrive.film,
              arrive.film <= arrive.level, arrive.level < arrive.calm, arrive.calm < channel.length, let first = channel.part(at: arrive.from),
              let last = channel.part(at: arrive.calm), first + 2 < last
        else { return ["the next one does not come into the film."] }
        let parts: [DrawnFilm.Part] = channel.parts
        let comes: DrawnFilm.Part = parts[first + 1]
        let steady: Int = parts[(first + 2)...].prefix { $0.isSteady }.reduce(0) { $0 + $1.length }
        let isEmpty: Bool = parts[first].kind == .nobody && arrive.comes - arrive.from >= DrawnFilm.Passage.Arrive.nobodyAtLeast
        let isTakenUp: Bool = comes.takesUp(after: parts[first]) && comes.tenths == arrive.comes..<arrive.level && comes.place == 0
        let isCalm: Bool = parts[last].isCalm(from: arrive.calm) && parts[last].rest == .stand
        guard isEmpty, isTakenUp, isCalm, steady >= DrawnFilm.Passage.Arrive.walkAtLeast, let pace = pace(in: arrive) else {
            return ["the next one does not come into the film."]
        }
        guard let up, let shown = up.x.last, let begins = up.x(atEndLess: arrive.film - arrive.comes) else {
            return ["nobody comes up until the film shows the next one."]
        }
        var found: [String] = []
        // His steps are what he comes forward on the screen and what the ground goes back, together; they are whole pixels, a round of them is even.
        let steps: Double = pace * Double(comes.length)
        if abs(Double(comes.road - begins) - steps) >= 2 { found.append("the next one slides as the ground sets off.") }
        if channel.originPx.first ?? 0 <= -shown { found.append("the tile does not reach back to where the film shows the next one.") }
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

    /// Where he stands in a moment in which he gets up, before he sets off: the last stand in which an entry may change. nil: in no such one.
    func stand(in moment: DrawnFilm.Moment) -> DrawnFilm.Part? {
        guard moment.name.getsUp else { return nil }
        return channels[moment.channel]?.parts.last { part in
            part.at >= moment.begin && part.end <= moment.calm && part.rest == .stand && part.takesAChange
        }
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

    /// The longest stretch of the film without such a part, in tenths, as it goes round; without end where there is none at all.
    fileprivate func longest(without isOne: (DrawnFilm.Part) -> Bool) -> Int {
        let all: [DrawnFilm.Part] = parts.filter(isOne)
        guard let first = all.first, let last = all.last else { return .max }
        let between: [Int] = zip(all, all.dropFirst()).map { $1.at - $0.end }
        return max(between.max() ?? 0, first.at + length - last.end)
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
