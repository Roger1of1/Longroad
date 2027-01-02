import Foundation
import VitalsCore
@testable import WidgetCore

/// A film made up for the tests, as complete as the real one and a good deal shorter: three ages with the numbers of their walks, every channel,
/// the answers to a finger with the ground at every place, the ground itself and the walks out and in. It is written as the bake writes the
/// table, so it goes through the reader like the real one.
enum MadeUpFilm {

    /// What makes one age's walk: its round and step, how far it goes as he sets off and stops, and how long these take. Setting off and stopping
    /// are four rounds of the child's and the grown-up's walk together, as in the real film, so that a stop lies at the ground's place 0 after 2,
    /// 8, 14 ... rounds of walking (the older man's after 4 and 12).
    struct Gait {
        let round: Int
        let step: Int
        let strip: Int
        let start: (tenths: Int, road: Int)
        let stop: (tenths: Int, road: Int)

        var perRound: Int { round * step }
        /// Rounds until the ground looks the same again.
        var rounds: Int { strip / perRound }
        /// The round's picture at which the ground lies at 0 as he walks: a round never begins there.
        var level: Int { (perRound - start.road % perRound) / step }
        /// The fewest rounds between setting off and stopping.
        var least: Int {
            let rest: Int = (start.road + stop.road) / perRound % rounds
            return rest == 0 ? rounds : rounds - rest
        }
    }

    static let gaits: [FigureAgeLevel: Gait] = [
        .child: Gait(round: 10, step: 23, strip: 1_380, start: (32, 575), stop: (23, 345)),
        .middle: Gait(round: 10, step: 21, strip: 1_260, start: (31, 588), stop: (24, 252)),
        .old: Gait(round: 15, step: 10, strip: 1_200, start: (53, 210), stop: (51, 390)),
    ]

    /// One channel as it is put together, part after part.
    struct Reel {
        private struct Part { let at: Int; var tenths: Int; let words: String }

        let gait: Gait
        private var put: [Part] = []
        private(set) var at: Int = 0
        private(set) var place: Int = 0

        init(_ gait: Gait) { self.gait = gait }

        var parts: [String] { put.map { "{\"at\": \($0.at), \"for\": \($0.tenths), \($0.words)}" } }

        private mutating func add(_ tenths: Int, _ words: String) {
            put.append(Part(at: at, tenths: tenths, words: words))
            at += tenths
        }

        mutating func walk(_ rounds: Int, act: String? = nil, runs: Bool = false) {
            guard rounds > 0 else { return }
            let road: Int = rounds * gait.perRound
            let steady: String = runs ? "\"is\": \"walk\", \"name\": \"run\"" : "\"is\": \"walk\""
            let what: String = act.map { "\"is\": \"act\", \"name\": \"\($0)\", \"walks\": true" } ?? steady
            add(rounds * gait.round, "\(what), \"round\": \(gait.round), \"place\": \(place), \"road\": \(road)")
            place = (place + road) % gait.strip
        }

        mutating func act(_ name: String, _ tenths: Int) { add(tenths, "\"is\": \"act\", \"name\": \"\(name)\"") }
        mutating func way(_ name: String, _ tenths: Int) { add(tenths, "\"is\": \"way\", \"name\": \"\(name)\"") }
        mutating func nobody(_ tenths: Int) { add(tenths, "\"is\": \"nobody\"") }

        /// A rest goes on where there is one already.
        mutating func rest(_ posture: String, _ tenths: Int) {
            let elsewhere: String = place == 0 ? "" : ", \"place\": \(place)"
            let words: String = "\"is\": \"rest\", \"name\": \"\(posture)\"\(elsewhere)"
            guard let last = put.last, last.words == words else { return add(tenths, words) }
            put[put.count - 1].tenths += tenths
            at += tenths
        }

        /// The next one comes level with the place in the middle of a round, with the ground at 0.
        mutating func comeLevel() {
            let tenths: Int = gait.round - gait.level
            let road: Int = tenths * gait.step
            add(tenths, "\"is\": \"walk\", \"round\": \(gait.round), \"first\": \(gait.level), \"place\": 0, \"road\": \(road)")
            place = road
        }

        mutating func start() {
            way("start", gait.start.tenths)
            place = (place + gait.start.road) % gait.strip
        }

        mutating func stop() {
            way("stop", gait.stop.tenths)
            place = (place + gait.stop.road) % gait.strip
        }

        /// Begins with the ground at `place` (a variant of an answer).
        mutating func lay(at place: Int) { self.place = place }

        /// From wherever the ground lies now: as many rounds as it takes until the stop lies at 0.
        mutating func walkToAStop() {
            let missing: Int = (2 * gait.strip - place - gait.stop.road) % gait.strip
            walk(missing / gait.perRound)
            stop()
        }
    }

    // MARK: - The channels

    /// Out walking: he sets off, looks at something as he walks, stops, does something, rests. Every second stop has a long rest.
    static func walking(_ gait: Gait, minutes: Int, acts: [(String, Int)]) -> Reel {
        var reel = Reel(gait)
        var turn: Int = 0
        let length: Int = minutes * 600
        while true {
            let isLong: Bool = turn % 2 == 1
            let rounds: Int = gait.least + (isLong ? gait.rounds : 0)
            reel.start()
            let looks: Int = rounds >= 8 ? 2 : 0
            reel.walk((rounds - looks) / 2)
            reel.walk(looks, act: turn % 3 == 0 ? "glance" : "lookUp")
            reel.walk(rounds - looks - (rounds - looks) / 2)
            reel.stop()
            reel.rest("stand", 12)
            let act: (String, Int) = acts[turn % acts.count]
            reel.act(act.0, act.1)
            // The longest turn there is, twice: what is left is the last rest's.
            let longest: Int = gait.start.tenths + (gait.least + gait.rounds) * gait.round + gait.stop.tenths + 12 + 42 + 35
            guard length - reel.at >= longest + 35 else {
                reel.rest("stand", length - reel.at)
                return reel
            }
            reel.rest("stand", isLong ? 35 : 10)
            turn += 1
        }
    }

    /// By the road: he looks about, and once a minute gets up, does something and sits down again.
    static func seated(_ gait: Gait, minutes: Int, acts: [(String, Int)]) -> Reel {
        var reel = Reel(gait)
        for minute in 0..<minutes {
            let end: Int = (minute + 1) * 600
            let act: (String, Int) = acts[minute % acts.count]
            reel.act(act.0, act.1)
            reel.rest("seat", 60)
            reel.act("seatBlink", 4)
            reel.rest("seat", 50)
            reel.way("rise", 37)
            reel.rest("stand", 20)
            reel.act("stretch", 28)
            reel.rest("stand", 18)
            reel.way("sit", 32)
            reel.rest("seat", end - reel.at)
        }
        return reel
    }

    /// Asleep by the road: now and then his eyes open.
    static func asleep(_ gait: Gait, minutes: Int) -> Reel {
        var reel = Reel(gait)
        for minute in 0..<minutes {
            let end: Int = (minute + 1) * 600
            reel.act("headSinks", 30)
            reel.rest("sleep", 150)
            reel.way("wake", 2)
            reel.rest("seat", 30)
            reel.way("doze", 2)
            reel.rest("sleep", end - reel.at)
        }
        return reel
    }

    /// A workout: from the stand over a round of the walk into the run, and back the same way.
    static func running(_ gait: Gait) -> Reel {
        var reel = Reel(gait)
        reel.rest("stand", 30)
        reel.start()
        reel.walk(1)
        reel.walk(gait.least + 5 * gait.rounds - 2, runs: true)
        reel.walk(1)
        reel.stop()
        reel.rest("stand", 600 - reel.at)
        return reel
    }

    struct Answer { let name: String; let order: Int; let from: String; let channel: String; let lead: Int; let act: Int; let calm: Int }

    /// Every answer out of the walk, with the ground at each place of its lead-in, then those out of the stand, the same way.
    static func walkAnswers(_ gait: Gait) -> (reel: Reel, answers: [Answer], arrive: (from: Int, level: Int, calm: Int)) {
        var reel = Reel(gait)
        var answers: [Answer] = []
        let leadIn: Int = 3
        for place in 0..<gait.rounds {
            for (order, name) in ["waveWalk", "startle", "trick", "enough"].enumerated() {
                reel.lay(at: (place * gait.perRound + gait.start.road) % gait.strip)
                let lead: Int = reel.at
                reel.walk(leadIn)
                let act: Int = reel.at
                if order == 0 {
                    reel.walk(2, act: name)
                } else {
                    reel.stop()
                    reel.rest("stand", 10)
                    reel.act(name, 30)
                    reel.rest("stand", 10)
                    reel.start()
                }
                reel.walkToAStop()
                let calm: Int = reel.at
                reel.rest("stand", 30)
                answers.append(Answer(name: name, order: order + 1, from: "walk", channel: "walkAnswers", lead: lead, act: act, calm: calm))
            }
        }
        for (order, name) in ["waveStand", "laugh", "trick", "enough"].enumerated() {
            reel.lay(at: 0)
            let lead: Int = reel.at
            reel.rest("stand", 20)
            let act: Int = reel.at
            reel.act(name, 30)
            let calm: Int = reel.at
            reel.rest("stand", 30)
            answers.append(Answer(name: name, order: order + 1, from: "stand", channel: "walkAnswers", lead: lead, act: act, calm: calm))
        }
        let from: Int = reel.at
        reel.nobody(100)
        let level: Int = reel.at
        reel.comeLevel()
        reel.walk(gait.rounds)
        reel.walkToAStop()
        let calm: Int = reel.at
        reel.rest("stand", 30)
        return (reel, answers, (from, level, calm))
    }

    /// Answers out of a rest, one after the other.
    static func restAnswers(_ gait: Gait, _ channel: String, from posture: String, _ names: [String]) -> (reel: Reel, answers: [Answer]) {
        var reel = Reel(gait)
        var answers: [Answer] = []
        for (order, name) in names.enumerated() {
            let lead: Int = reel.at
            reel.rest(posture, 20)
            let act: Int = reel.at
            reel.act(name, 26)
            let calm: Int = reel.at
            reel.rest(posture, 40)
            answers.append(Answer(name: name, order: order + 1, from: posture, channel: channel, lead: lead, act: act, calm: calm))
        }
        return (reel, answers)
    }

    // MARK: - The table

    /// A film as long as the next number of minutes that goes into an hour; what is left over he rests.
    private static func closed(_ reel: Reel, resting posture: String) -> (Reel, Int) {
        var reel = reel
        let minutes: Int = [1, 2, 3, 4, 5, 6, 10, 12, 15, 20, 30, 60].first { $0 * 600 >= reel.at + 20 } ?? 60
        reel.rest(posture, minutes * 600 - reel.at)
        return (reel, minutes)
    }

    private static func channel(_ age: FigureAgeLevel, _ cut: String, hour: Int, hours: Int, minutes: Int, parts: [String], moves: Bool) -> String {
        let font: String = "LRFilm\(age.rawValue.capitalized)\(cut)-Regular"
        let stills: [String: String] = [
            "Out": "\"walk\": \"A\", \"stand\": \"B\", \"run\": \"C\"",
            "Rest": "\"stand\": \"A\", \"seat\": \"B\", \"sleep\": \"C\"",
            "Answers": "\"walk\": \"A\", \"stand\": \"B\", \"seat\": \"C\", \"sleep\": \"D\"",
        ]
        return """
        {"font": "\(font)", "file": "\(font).ttf", "stills": {\(stills[cut] ?? "")}, "hour": \(hour), "hours": \(hours), "minutes": \(minutes),
         "widthPx": 170, "heightPx": 320, "originPx": [80, 316], "tops": {"from": -80, "column": 6, "heights": [0, 10, 280, 290, 120, 0]},
         "moves": \(moves)\(parts.isEmpty ? "" : ", \"parts\": [\(parts.joined(separator: ",\n  "))]")}
        """
    }

    static func age(_ level: FigureAgeLevel) -> String {
        guard let gait = gaits[level] else { return "{}" }
        let standing: [(String, Int)] = [("lookFar", 28), ("stretch", 24), ("scratchHead", 29)]
        let sitting: [(String, Int)] = [("seatLaugh", 21), ("lookUp", 30)]
        var channels: [String] = []
        func add(_ name: String, _ cut: String, hour: Int, hours: Int, minutes: Int, _ reel: Reel?, moves: Bool) {
            let made: String = channel(level, cut, hour: hour, hours: hours, minutes: minutes, parts: reel?.parts ?? [], moves: moves)
            channels.append("\"\(name)\": \(made)")
        }
        add("walk", "Out", hour: 100, hours: 6, minutes: 5, walking(gait, minutes: 5, acts: standing), moves: true)
        add("walkTired", "Out", hour: 220, hours: 6, minutes: 4, walking(gait, minutes: 4, acts: [("yawn", 42), ("lookFar", 28)]), moves: true)
        add("seat", "Rest", hour: 340, hours: 6, minutes: 4, seated(gait, minutes: 4, acts: sitting), moves: false)
        add("seatTired", "Rest", hour: 460, hours: 6, minutes: 3, seated(gait, minutes: 3, acts: [("nodOff", 27)]), moves: false)
        add("sleep", "Rest", hour: 580, hours: 6, minutes: 2, asleep(gait, minutes: 2), moves: false)
        if level != .old { add("run", "Out", hour: 700, hours: 1, minutes: 1, running(gait), moves: true) }
        let answersOut = walkAnswers(gait)
        let walkedOut: (Reel, Int) = closed(answersOut.reel, resting: "stand")
        add("walkAnswers", "Answers", hour: 740, hours: 1, minutes: walkedOut.1, walkedOut.0, moves: true)
        let answersSeated = restAnswers(gait, "seatAnswers", from: "seat", ["seatWave", "seatLaugh", "getUp", "seatLaugh"])
        let sat: (Reel, Int) = closed(answersSeated.reel, resting: "seat")
        add("seatAnswers", "Answers", hour: 760, hours: 1, minutes: sat.1, sat.0, moves: false)
        let answersAsleep = restAnswers(gait, "sleepAnswers", from: "sleep", ["peep"])
        let slept: (Reel, Int) = closed(answersAsleep.reel, resting: "sleep")
        add("sleepAnswers", "Answers", hour: 780, hours: 1, minutes: slept.1, slept.0, moves: false)
        add("frames", "Out", hour: 800, hours: 1, minutes: 60, nil, moves: false)
        let answers: [String] = (answersOut.answers + answersSeated.answers + answersAsleep.answers).map { answer in
            """
            {"name": "\(answer.name)", "order": \(answer.order), "from": "\(answer.from)", "channel": "\(answer.channel)", \
            "lead": \(answer.lead), "act": \(answer.act), "calm": \(answer.calm)}
            """
        }
        return """
        {"tall": \(level == .child ? 1_030 : 1_460),
         "channels": {\(channels.joined(separator: ",\n "))},
         "answers": [\(answers.joined(separator: ",\n  "))],
         "ground": \(ground(level, gait)),
         "passage": \(passage(level, gait, arrive: answersOut.arrive))}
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

    /// The walks out and in: evenly gathering speed and losing it.
    private static func passage(_ level: FigureAgeLevel, _ gait: Gait, arrive: (from: Int, level: Int, calm: Int)) -> String {
        let out: [Int] = (0..<gait.start.tenths).map { gait.start.road * $0 * $0 / (gait.start.tenths * gait.start.tenths) }
        let on: [Int] = (0..<gait.round).map { gait.step * $0 }
        let last: Int = gait.stop.tenths
        let into: [Int] = (0..<last).map { -gait.stop.road * (last - 1 - $0) * (last - 1 - $0) / ((last - 1) * (last - 1)) }
        var first: Int = 0
        func walk(_ x: [Int]) -> String {
            defer { first += 2 * x.count }
            return "{\"first\": \(first), \"x\": \(x), \"for\": \(x.count)}"
        }
        let walks: String = "\"walkOut\": \(walk(out)), \"walkOn\": \(walk(on)), \"walkIn\": \(walk(into))"
        let younger: [FigureAgeLevel] = FigureAgeLevel.allCases.filter { $0 < level }
        let behind: [String] = younger.enumerated().map { index, age in
            "\"\(age.rawValue)\": {\"first\": \(first + 2 * index), \"step\": \(gaits[age]?.step ?? 0)}"
        }
        return """
        {\(walks), "behind": {\(behind.joined(separator: ", "))},
         "arrive": {"channel": "walkAnswers", "from": \(arrive.from), "level": \(arrive.level), "calm": \(arrive.calm)}}
        """
    }

    static let json: String = """
    {"format": "longroad-drawn-film", "version": 1, "fps": 10, "pxPerUnit": 0.21, "scale": 3,
     "shutter": {"font": "LRFilmShutter-Regular", "file": "LRFilmShutter-Regular.ttf"},
     "once": {"font": "LRFilmOnce-Regular", "file": "LRFilmOnce-Regular.ttf", "second": 360000},
     "day": {"evening": 22, "night": 23, "morning": 6},
     "touch": {"soonest": 6, "margin": 15, "wait": 40, "peace": 600, "orders": [[1, 2, 3, 4], [2, 1, 3, 4], [1, 3, 2, 4], [3, 1, 2, 4]]},
     "ages": {"child": \(age(.child)), "middle": \(age(.middle)), "old": \(age(.old))}}
    """

    /// The film the tests play. A table made up wrongly is a test's mistake, and it says which.
    static let film: DrawnFilm = {
        do { return try DrawnFilm(json: Data(json.utf8)) } catch { fatalError("the made-up film: \(error)") }
    }()
}
