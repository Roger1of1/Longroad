import Foundation
import VitalsCore
@testable import WidgetCore

/// A film made up for the tests, as complete as the real one and a good deal shorter: three ages with the numbers of their walks, every channel,
/// the answers to a finger with the ground at every place, the day's moments, the ground itself and the walks out and in.
///
/// It is written as the film lane writes its pages (tools/widget-film/score on `claude/widget-film`), a word for each thing he does, and made into
/// the table as the bake writes it, so it goes through the reader like the real one.
enum MadeUpFilm {

    /// What makes one age's walk (the film lane's numbers): a round of it, how far he goes in one, and how long the strip of his ground is; how long he
    /// takes to set off and to stop, and how far the ground goes back meanwhile. These two are whole rounds together, so that he stops with the ground
    /// at 0 after 2, 8, 14 ... rounds of the child's walk, 5, 12 ... of the grown-up's, 6, 15 ... of the older man's.
    struct Gait {
        let round: Int
        let perRound: Int
        let strip: Int
        let start: (tenths: Int, road: Int)
        let stop: (tenths: Int, road: Int)
        /// How the ground takes up the one who comes up from behind: over so many tenths; at the first of them he is `x` from the place, in that picture
        /// of his round; after them level with it, and the ground lies at `place`. The film shows him after `film` of them.
        let comes: (tenths: Int, x: Int, picture: Int, place: Int, film: Int)

        /// Rounds until the ground looks the same again.
        var rounds: Int { strip / perRound }
        /// The picture of his round in which he is level with the place.
        var level: Int { (comes.picture + comes.tenths) % round }
        /// How far the ground goes in so many pictures of his walk (the bake's rounding).
        func road(_ pictures: Int) -> Int { (2 * perRound * pictures + round) / (2 * round) }
        /// How far it has gone under the one who comes, so many tenths after the first: evenly faster until it goes with his steps.
        func gone(after tenths: Int) -> Int {
            guard tenths >= comes.tenths else { return comes.place * tenths * tenths / (comes.tenths * comes.tenths) }
            return comes.place + road(level + tenths - comes.tenths) - road(level)
        }
        /// Where he stands on the screen so many tenths after the ground has set off under him, or before it.
        func up(after tenths: Int) -> Int {
            let steps: Int = road(comes.picture + 20 * round + tenths) - road(comes.picture + 20 * round)
            return comes.x + steps - (tenths > 0 ? gone(after: tenths) : 0)
        }
    }

    static let gaits: [FigureAgeLevel: Gait] = [
        .child: Gait(round: 10, perRound: 240, strip: 1_440, start: (32, 602), stop: (23, 358), comes: (9, -118, 0, 98, 5)),
        .middle: Gait(round: 10, perRound: 214, strip: 1_498, start: (15, 290), stop: (15, 138), comes: (9, -95, 2, 97, 4)),
        .old: Gait(round: 15, perRound: 142, strip: 1_278, start: (28, 245), stop: (28, 181), comes: (8, -39, 0, 37, 1)),
    ]

    /// How long he takes for what he does on the spot, in tenths: the child, the grown-up, the older man.
    private static let acts: [String: [Int]] = [
        "stretch": [24, 28, 28], "yawn": [36, 26, 29], "knees": [39, 36, 29], "trick": [33, 34, 30], "laugh": [19, 20, 21], "startle": [34, 29, 30],
        "enough": [28, 29, 31], "waveStand": [30, 30, 30], "seatBlink": [4, 4, 4], "nodOff": [27, 29, 25], "stir": [21, 21, 21], "seatWave": [30, 30, 30],
        "seatLaugh": [23, 23, 25],
    ]
    private static let ways: [String: (from: String, to: String, tenths: [Int])] = [
        "sit": ("stand", "seat", [32, 32, 53]), "rise": ("seat", "stand", [32, 33, 53]), "wakeUp": ("sleep", "seat", [23, 21, 27]),
        "fallAsleep": ("seat", "sleep", [23, 21, 27]),
    ]
    /// What he does as he walks on: in how many rounds, and over how many rounds' ground.
    private static let onTheWay: [String: (time: Int, ground: Int)] = ["blinkWalk": (1, 1), "waveWalk": (3, 3), "dashWalk": (3, 5), "runs": (36, 50)]

    /// One channel as it is put together, word after word.
    struct Reel {
        private struct Part { let at: Int; var tenths: Int; let words: String }

        let age: FigureAgeLevel
        let gait: Gait
        private var put: [Part] = []
        private(set) var at: Int = 0
        private(set) var place: Int = 0
        private var posture: String

        init(_ age: FigureAgeLevel, from posture: String) {
            self.age = age
            self.gait = MadeUpFilm.gaits[age] ?? Gait(round: 1, perRound: 1, strip: 1, start: (1, 0), stop: (1, 0), comes: (1, 0, 0, 0, 0))
            self.posture = posture
        }

        var parts: [String] { put.map { "{\"at\": \($0.at), \"for\": \($0.tenths), \($0.words)}" } }

        private mutating func add(_ tenths: Int, _ words: String) {
            put.append(Part(at: at, tenths: tenths, words: words))
            at += tenths
        }

        private func length(_ all: [Int]) -> Int { all[FigureAgeLevel.allCases.firstIndex(of: age) ?? 0] }

        /// He rests where he is, in the posture he is in.
        mutating func rest(_ tenths: Int) {
            add(tenths, "\"is\": \"rest\", \"name\": \"\(posture)\"" + (place == 0 ? "" : ", \"place\": \(place)"))
        }

        private mutating func goes(_ words: String, pictures: Int, road: Int, first: Int = 0) {
            let begins: String = first == 0 ? "" : ", \"first\": \(first)"
            add(pictures, "\(words), \"round\": \(gait.round)\(begins), \"place\": \(place), \"road\": \(road)")
            place = (place + road) % gait.strip
        }

        private mutating func walk(_ rounds: Int) { goes("\"is\": \"walk\"", pictures: rounds * gait.round, road: rounds * gait.perRound) }

        /// As many rounds as it takes until he stops with the ground at 0, and so many at the least.
        private func rounds(atLeast least: Int) -> Int {
            let missing: Int = (2 * gait.strip - place - gait.stop.road) % gait.strip / gait.perRound
            return missing >= least ? missing : missing + (least - missing + gait.rounds - 1) / gait.rounds * gait.rounds
        }

        /// The ground takes up the one who comes in the middle of a round, and the rest of that round he walks.
        private mutating func comes() {
            let up = gait.comes
            goes("\"is\": \"act\", \"name\": \"comes\", \"walks\": true", pictures: up.tenths, road: up.place, first: up.picture)
            goes("\"is\": \"walk\"", pictures: gait.round - gait.level, road: gait.perRound - gait.road(gait.level), first: gait.level)
            posture = "walk"
        }

        /// Begins with the ground at `place`, in the walk (an answer out of it).
        mutating func lay(at place: Int) { (self.place, posture) = (place, "walk") }
        mutating func begin(as posture: String) { (place, self.posture) = (0, posture) }

        /// Plays the words of a page: a number, he rests for so many tenths; "walk 3", three rounds; "walk *", as many as it takes to stop with the
        /// ground at 0, two at the least, "walk 8+" eight; "nobody 90"; and everything else by its name.
        mutating func play(_ page: String) {
            for word in page.split(separator: ",").map({ $0.trimmingCharacters(in: .whitespaces) }) {
                let pieces: [String] = word.split(separator: " ").map(String.init)
                let (name, count): (String, String) = (pieces.first ?? "", pieces.last ?? "")
                if let tenths = Int(word) {
                    rest(tenths)
                } else if name == "walk" {
                    walk(Int(count) ?? rounds(atLeast: Int(count.dropLast()) ?? 2))
                } else if name == "nobody" {
                    add(Int(count) ?? 0, "\"is\": \"nobody\"")
                } else if name == "comes" {
                    comes()
                } else if name == "start" || name == "stop" {
                    let way: (tenths: Int, road: Int) = name == "start" ? gait.start : gait.stop
                    add(way.tenths, "\"is\": \"way\", \"name\": \"\(name)\"")
                    (place, posture) = ((place + way.road) % gait.strip, name == "start" ? "walk" : "stand")
                } else if let way = MadeUpFilm.ways[name] {
                    precondition(way.from == posture, "\(age): \(name) begins in \(way.from), and he is in \(posture): \(page)")
                    add(length(way.tenths), "\"is\": \"way\", \"name\": \"\(name)\"")
                    posture = way.to
                } else if let act = MadeUpFilm.onTheWay[name] {
                    goes("\"is\": \"act\", \"name\": \"\(name)\", \"walks\": true", pictures: act.time * gait.round, road: act.ground * gait.perRound)
                } else {
                    guard let tenths = MadeUpFilm.acts[name] else { preconditionFailure("nobody knows \(name): \(page)") }
                    add(length(tenths), "\"is\": \"act\", \"name\": \"\(name)\"")
                }
            }
        }

        /// As long as the next number of minutes that goes into an hour: what is left over he rests, seated with a blink now and then.
        mutating func close() -> Int {
            let minutes: Int = [1, 2, 3, 4, 5, 6, 10, 12, 15, 20, 30, 60].first { $0 * 600 >= at + 20 } ?? 60
            while posture == "seat", minutes * 600 - at > 90 { play("50, seatBlink") }
            rest(minutes * 600 - at)
            return minutes
        }
    }

    // MARK: - The pages

    /// What goes round, by its channel. Out walking an entry changes on the seat, which comes two minutes and a half later at the latest; in the seat's
    /// films he stands now and then for a second and a half.
    private static func pages(_ age: FigureAgeLevel) -> [(channel: String, from: String, page: String)] {
        let runs: String = age == .child ? "dashWalk" : "blinkWalk"
        let goes: String = age == .old ? "rise, 15, start, walk *, stop, 4, sit" : "rise, 5, start, walk *, stop, 4, sit"
        let walk: [String] = [
            "30, seatBlink, 25, rise, 7, stretch, 7, start, walk 3, blinkWalk, walk *, stop", "4, knees, 4, start, walk 3, \(runs), walk 2, blinkWalk, walk *, stop",
            "6, sit, 42, seatBlink, 41, seatBlink, 17, rise, 5, start, walk 4, blinkWalk, walk 6, blinkWalk, walk *, stop",
            "4, knees, 4, start, walk 3, blinkWalk, walk *, stop", "5, yawn, 4, start, walk 5, blinkWalk, walk *, stop",
            "4, knees, 4, start, walk 9, blinkWalk, walk *, stop", "6, yawn, 4, start, walk 10, blinkWalk, walk *, stop",
            "4, knees, 8, start, walk 3, \(runs), walk *, stop, 4, sit",
        ]
        let tired: [String] = [
            "40, seatBlink, 33, rise, 4, yawn, 6, start, walk 9, blinkWalk, walk *, stop", "5, knees, 5, start, walk 14, blinkWalk, walk *, stop",
            "4, yawn, 4, sit, 34, seatBlink, 28, seatBlink, 19, rise, 5, start, walk 15, blinkWalk, walk 9, blinkWalk, walk *, stop, 4, sit",
        ]
        let seat: [String] = [
            "30, seatBlink, 37, seatBlink, 58, seatBlink, 54, rise, 3, stretch, 15, sit", "50, seatBlink, 41, seatBlink, 75, \(goes)",
            "24, seatBlink, 28, seatBlink, 34, \(goes)", "39, seatBlink, 44, seatBlink, 42, rise, 3, stretch, 15, sit", "40, seatBlink, 60, \(goes)",
        ]
        let seatTired: [String] = [
            "120, nodOff, 200, nodOff, 54, rise, 4, yawn, 15, sit", "150, nodOff, 180, seatBlink, 60, nodOff, 90, rise, 4, yawn, 15, sit",
        ]
        let all: [(channel: String, from: String, page: [String])] = [
            ("walk", "seat", walk), ("walkTired", "seat", tired), ("seat", "seat", seat), ("seatTired", "seat", seatTired),
            ("sleep", "sleep", ["200, stir, 700, stir, 500, stir"]), ("run", "stand", ["23, start, walk 2, runs, walk *, stop, 4, knees"]),
        ]
        // (The older man has no run.)
        return all.filter { $0.channel != "run" || age != .old }.map { ($0.channel, $0.from, $0.page.joined(separator: ", ")) }
    }

    /// One thing that is done once: an answer, a moment of the day, somebody who comes. In tenths of its channel: its first one, its second part's, and that
    /// of the rest it ends in.
    struct Stretch { let name: String; let order: Int; let from: String; let begin: Int; let act: Int; let calm: Int; let to: String }

    /// Plays one after the other. Out of the walk each comes as often as the strip has rounds, with the ground at another place.
    private static func stretches(_ age: FigureAgeLevel, _ pages: [(name: String, order: Int, from: String, page: String)]) -> (reel: Reel, done: [Stretch]) {
        var reel = Reel(age, from: pages[0].from)
        var done: [Stretch] = []
        for (name, order, from, page) in pages {
            let words: [String] = page.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            for place in 0..<(from == "walk" ? reel.gait.rounds : 1) {
                let begin: Int = reel.at
                if from == "walk" {
                    reel.lay(at: (place * reel.gait.perRound + reel.gait.start.road) % reel.gait.strip)
                } else {
                    reel.begin(as: from)
                }
                reel.play(words[0])
                let act: Int = reel.at
                reel.play(words.dropFirst().dropLast().joined(separator: ", "))
                let calm: Int = reel.at
                reel.play(words.last ?? "")
                done.append(Stretch(name: name, order: order, from: from, begin: begin, act: act, calm: calm, to: page.contains("fallAsleep") ? "sleep" : "seat"))
            }
        }
        return (reel, done)
    }

    private static let goesOn = "start, walk *, stop, 4, sit, 150"

    private static let walkAnswers: [(name: String, order: Int, from: String, page: String)] = [
        ("wave", 1, "walk", "walk 3, waveWalk, walk *, stop, 4, sit, 150"), ("laugh", 2, "walk", "walk 3, stop, 4, laugh, 7, \(goesOn)"),
        ("trick", 3, "walk", "walk 3, stop, 4, trick, 7, \(goesOn)"), ("enough", 4, "walk", "walk 3, stop, 4, enough, 7, \(goesOn)"),
        ("wave", 1, "stand", "20, waveStand, 7, \(goesOn)"), ("laugh", 2, "stand", "20, laugh, 7, \(goesOn)"),
        ("trick", 3, "stand", "20, trick, 7, \(goesOn)"), ("enough", 4, "stand", "20, enough, 7, \(goesOn)"),
    ]
    private static let seatAnswers: [(name: String, order: Int, from: String, page: String)] = [
        ("wave", 1, "seat", "20, seatWave, 150"), ("laugh", 2, "seat", "20, seatLaugh, 150"), ("trick", 3, "seat", "20, rise, 4, trick, 5, sit, 150"),
        ("enough", 4, "seat", "20, rise, 4, enough, 5, sit, 150"),
    ]
    private static let sleepAnswers: [(name: String, order: Int, from: String, page: String)] = [
        ("wakes", 1, "sleep", "20, wakeUp, 12, seatBlink, 11, fallAsleep, 150"),
    ]
    private static let arrives: [(name: String, order: Int, from: String, page: String)] = [("arrive", 0, "nobody", "nobody 90, comes, walk 8+, stop, 150")]

    private static func moments(_ age: FigureAgeLevel) -> [(name: String, order: Int, from: String, page: String)] {
        let good: String = "trick, 6, start, walk 5, blinkWalk, walk *, stop, 4, trick, 6, start, walk 9, blinkWalk, walk 9, blinkWalk, walk *, stop, 4, "
            + "sit, 40, seatBlink, 76, rise, 4, trick, 5, \(goesOn)"
        let tired: String = "yawn, 5, sit, 187, nodOff, 270, nodOff, 216, rise, 4, yawn, 5, sit, 220, nodOff, 260, nodOff, 150"
        let breath: String = "start, walk 1, blinkWalk, walk *, stop, 4, knees, 5, \(goesOn)"
        return [
            ("up", 0, "sleep", "20, wakeUp, 22, rise, \(age == .old ? "" : "3, stretch, ")15, \(goesOn)"),
            ("upShort", 0, "sleep", "20, wakeUp, 22, rise, 4, yawn, 15, \(goesOn)"), ("asleep", 0, "seat", "20, fallAsleep, 150"),
            ("workoutOver", 0, "seat", "20, rise, 5, \(breath)"), ("workoutOver", 0, "stand", "20, \(breath)"),
            ("energyDrops", 0, "seat", "20, rise, 4, yawn, 5, sit, 150"), ("energyDrops", 0, "stand", "20, yawn, 5, sit, 150"),
            ("saidGood", 0, "seat", "20, rise, 5, \(good)"), ("saidGood", 0, "stand", "40, \(good)"),
            ("saidTired", 0, "seat", "20, rise, 5, \(tired)"), ("saidTired", 0, "stand", "40, \(tired)"),
        ]
    }

    // MARK: - The table

    /// The characters of each font that are him standing still.
    private static let stills: [String: String] = [
        "Out": "\"walk\": \"A\", \"stand\": \"B\", \"seat\": \"C\", \"run\": \"D\"", "Rest": "\"stand\": \"A\", \"seat\": \"B\", \"sleep\": \"C\"",
        "Answers": "\"walk\": \"A\", \"stand\": \"B\", \"seat\": \"C\", \"sleep\": \"D\"", "Moments": "\"walk\": \"A\", \"stand\": \"B\", \"seat\": \"C\", \"sleep\": \"D\"",
        "Comes": "\"walk\": \"A\", \"stand\": \"B\"",
    ]

    /// `back`: how far the tile reaches behind him, in pixels; `before`: how far before him.
    private static func channel(
        _ age: FigureAgeLevel, _ cut: String, hour: Int, hours: Int, minutes: Int, parts: [String], moves: Bool, back: Int, before: Int
    ) -> String {
        let font: String = "LRFilm\(age.rawValue.capitalized)\(cut)-Regular"
        let high: Int = age == .child ? 290 : 340
        return """
        {"font": "\(font)", "file": "\(font).ttf", "stills": {\(stills[cut] ?? "")}, "hour": \(hour), "hours": \(hours), "minutes": \(minutes),
         "widthPx": \(back + before), "heightPx": \(high), "originPx": [\(back), \(high - 4)],
         "tops": {"from": -80, "column": 6, "heights": [0, 10, 210, 220, 120, 0]},
         "moves": \(moves)\(parts.isEmpty ? "" : ", \"parts\": [\(parts.joined(separator: ",\n  "))]")}
        """
    }

    static func age(_ level: FigureAgeLevel) -> String {
        guard let gait = gaits[level] else { return "{}" }
        var channels: [String] = []
        func add(_ name: String, _ cut: String, hour: Int, hours: Int = 1, _ reel: Reel?, moves: Bool, back: Int = 130) {
            var reel: Reel? = reel
            let minutes: Int = reel?.close() ?? 60
            let made: String = channel(
                level, cut, hour: hour, hours: hours, minutes: minutes, parts: reel?.parts ?? [], moves: moves, back: back, before: 75
            )
            channels.append("\"\(name)\": \(made)")
        }
        for (index, one) in pages(level).enumerated() {
            var reel = Reel(level, from: one.from)
            reel.play(one.page)
            let isOut: Bool = ["walk", "walkTired", "run"].contains(one.channel)
            let hours: Int = one.channel == "run" ? 1 : 6
            add(one.channel, isOut ? "Out" : "Rest", hour: 100 + 120 * index, hours: hours, reel, moves: isOut || one.channel == "seat")
        }
        let out = stretches(level, walkAnswers)
        add("walkAnswers", "Answers", hour: 740, out.reel, moves: true)
        let seated = stretches(level, seatAnswers)
        add("seatAnswers", "Answers", hour: 760, seated.reel, moves: false)
        let asleep = stretches(level, sleepAnswers)
        add("sleepAnswers", "Answers", hour: 780, asleep.reel, moves: false)
        add("frames", "Out", hour: 800, nil, moves: false, back: 90)
        let comes = stretches(level, arrives)
        if level != .old { add("arrive", "Comes", hour: 820, comes.reel, moves: true, back: 90 - gait.up(after: gait.comes.film)) }
        let once = stretches(level, moments(level))
        add("moments", "Moments", hour: 840, once.reel, moves: true)
        let answered: [(channel: String, done: [Stretch])] = [("walkAnswers", out.done), ("seatAnswers", seated.done), ("sleepAnswers", asleep.done)]
        let answers: [String] = answered.flatMap { channel, done in
            done.map { one in
                """
                {"name": "\(one.name)", "order": \(one.order), "from": "\(one.from)", "channel": "\(channel)", \
                "lead": \(one.begin), "act": \(one.act), "calm": \(one.calm)}
                """
            }
        }
        let happened: [String] = once.done.map { one in
            """
            {"name": "\(one.name)", "from": "\(one.from)", "channel": "moments", "begin": \(one.begin), "calm": \(one.calm), \
            "to": "\(one.to)"}
            """
        }
        return """
        {"tall": \(level == .child ? 1_030 : 1_460),
         "channels": {\(channels.joined(separator: ",\n "))},
         "answers": [\(answers.joined(separator: ",\n  "))],
         "moments": [\(happened.joined(separator: ",\n  "))],
         "ground": \(ground(level, gait)),
         "passage": \(passage(level, gait, comes.done[0]))}
        """
    }

    private static func ground(_ level: FigureAgeLevel, _ gait: Gait) -> String {
        let name: String = "LRGround\(level.rawValue.capitalized)"
        let lights: [(String, String)] = [
            ("clear", "Clear"), ("cloudy", "Cloudy"), ("rain", "Rain"), ("night", "Night"), ("pale", "Pale"), ("pale-night", "PaleNight"),
        ]
        let fonts: [String] = lights.map { "\"\($0.0)\": \"\(name)\($0.1)-Regular\"" }
        let below: [String] = lights.map { "\"\($0.0)\": [[104, \"#c8b48c\"], [118, \"#b9a67c\"]]" }
        return """
        {"strip": \(gait.strip), "widthPx": 1160, "heightPx": 144, "originPx": [0, 40], "scale": 2, "stills": {"cut": "A", "full": "B"},
         "shutters": [{"font": "LRFilmShutterWide-Regular", "file": "LRFilmShutterWide-Regular.ttf", "widthPx": 1160},
          {"font": "LRFilmShutterSmall-Regular", "file": "LRFilmShutterSmall-Regular.ttf", "widthPx": 516}],
         "fonts": {\(fonts.joined(separator: ", "))}, "below": {\(below.joined(separator: ", "))}}
        """
    }

    /// The whole ways. Out, for all but the oldest: evenly faster until he walks, without the first two pictures. In, for all but the youngest: he walks
    /// and stops, evenly slower; of the older man every second picture far from the place, and where he stands already. From behind, for all but the
    /// oldest, until the film shows him. And as he stands, going back with the ground under each of the younger ones.
    private static func passage(_ level: FigureAgeLevel, _ gait: Gait, _ arrive: Stretch) -> String {
        var first: Int = 0
        func pictures(_ x: [Int], at: [Int]? = nil, length: Int? = nil) -> String {
            defer { first += 2 * x.count }
            return "{\"first\": \(first), \"x\": \(x)\(at.map { ", \"at\": \($0)" } ?? ""), \"for\": \(length ?? x.count)}"
        }
        var ways: [String] = []
        if level != .old {
            let start: [Int] = (0..<gait.start.tenths).map { gait.start.road * $0 * $0 / (gait.start.tenths * gait.start.tenths) }
            let out: [Int] = start + (0..<200).map { gait.start.road + gait.road($0) }
            ways.append("\"walkOut\": \(pictures(Array(out[2...(out.firstIndex { $0 >= 940 } ?? 0)])))")
            let up: [Int] = (-100...gait.comes.film).map { gait.up(after: $0) }
            ways.append("\"comeUp\": \(pictures(Array(up[(up.lastIndex { $0 <= -460 } ?? 0)...])))")
            let comes: String = "\"comes\": \(arrive.act), \"film\": \(arrive.act + gait.comes.film), \"level\": \(arrive.act + gait.comes.tenths)"
            ways.append("\"arrive\": {\"channel\": \"arrive\", \"from\": \(arrive.begin), \(comes), \"calm\": \(arrive.calm)}")
        }
        if level != .child {
            let stop: [Int] = (0..<gait.stop.tenths).map { tenth in
                let left: Int = gait.stop.tenths - 1 - tenth
                return -gait.stop.road * left * left / ((gait.stop.tenths - 1) * (gait.stop.tenths - 1))
            }
            let walk: [Int] = (-100..<0).map { gait.road(20 * gait.round + $0) - gait.road(20 * gait.round) - gait.stop.road }
            let whole: [Int] = Array((walk + stop)[(walk.lastIndex { $0 <= -460 } ?? 0)...])
            let at: [Int] = whole.indices.filter { level != .old || whole[$0] > -300 && whole[$0] < 0 || $0 % 2 == 0 }
            ways.append("\"walkIn\": \(pictures(at.map { whole[$0] }, at: level == .old ? at : nil, length: whole.count))")
        }
        let behind: [String] = FigureAgeLevel.allCases.filter { $0 < level }.map { next in
            let back: [Int] = (1...200).map { -(gaits[next]?.gone(after: $0) ?? 0) }
            return "\"\(next.rawValue)\": \(pictures(Array(back[...(back.firstIndex { $0 <= -460 } ?? 0)])))"
        }
        return "{\(ways.joined(separator: ",\n  ")), \"behind\": {\(behind.joined(separator: ",\n  "))}}"
    }

    static let json: String = """
    {"format": "longroad-drawn-film", "version": 1, "fps": 10, "pxPerUnit": 0.21, "scale": 3,
     "shutter": {"font": "LRFilmShutter-Regular", "file": "LRFilmShutter-Regular.ttf"},
     "once": {"font": "LRFilmOnce-Regular", "file": "LRFilmOnce-Regular.ttf", "second": 360000, "from": 720000, "until": 1440000},
     "day": {"evening": 22, "night": 23, "morning": 6},
     "touch": {"soonest": 6, "margin": 15, "wait": 40, "peace": 600, "orders": [[1, 2, 3, 4], [2, 1, 3, 4], [1, 3, 2, 4], [3, 1, 2, 4]]},
     "ages": {"child": \(age(.child)), "middle": \(age(.middle)), "old": \(age(.old))}}
    """

    /// The film the tests play. A table made up wrongly is a test's mistake, and it says which.
    static let film: DrawnFilm = {
        do { return try DrawnFilm(json: Data(json.utf8)) } catch { fatalError("the made-up film: \(error)") }
    }()
}
