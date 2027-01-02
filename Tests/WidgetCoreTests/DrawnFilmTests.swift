import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import WidgetCore

/// The table between the bake and the widget (1 January 2027, docs/plans/2027-01-01-widget-film.md, section 5): the example in the plan is read as
/// it stands there, and a table that does not add up is refused with the reason in words.
@Suite("The widget's film: the table")
struct DrawnFilmTests {

    /// The whole table that stands in the plan's section 5: what the two lanes agreed on is what the reader takes.
    private static let example: String = planTable()

    private static func planTable() -> String {
        let file: URL = ExportSchemaFiles.repositoryRoot.appendingPathComponent("docs/plans/2027-01-01-widget-film.md")
        let page: String = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        let blocks: [String] = page.components(separatedBy: "```json\n")
        guard blocks.count > 1 else { return "" }
        return blocks[1].components(separatedBy: "```")[0]
    }

    private static func film(_ json: String) throws -> DrawnFilm { try DrawnFilm(json: Data(json.utf8)) }

    /// Why a table is refused; empty when it is not.
    private static func refusal(_ json: String) -> String {
        do {
            _ = try film(json)
            return ""
        } catch DecodingError.dataCorrupted(let context) {
            return context.debugDescription
        } catch {
            return "\(error)"
        }
    }

    /// The example with one place written otherwise.
    private static func changed(_ old: String, _ new: String) throws -> String {
        try #require(example.contains(old), "the plan's example no longer says \(old)")
        return example.replacingOccurrences(of: old, with: new)
    }

    @Test("the example in the plan is read: fonts by channel, lanes by hours, parts, answers, the ground and the walks out and in")
    func theContract() throws {
        let film: DrawnFilm = try Self.film(Self.example)
        #expect(film.problems == [])
        #expect(film.pxPerUnit == 0.21 && film.scale == 3)
        let once = DrawnFilm.Once(font: "LRFilmOnce-Regular", file: "LRFilmOnce-Regular.ttf", second: 360_000, from: 720_000, until: 1_440_000)
        #expect(film.once == once)
        #expect(film.day == DrawnFigureDay(evening: 22, night: 23, morning: 6))
        #expect(film.touch.orders == [[1, 2, 3, 4], [2, 1, 3, 4], [1, 3, 2, 4], [3, 1, 2, 4]] && film.touch.peace == 600)
        let child: DrawnFilm.Age = try #require(film.ages[.child])
        #expect(child.tall == 1_030 && Set(child.channels.keys) == ["walk", "walkAnswers", "arrive", "moments", "frames"])

        let walk: DrawnFilm.Channel = try #require(film.channel(.child, "walk"))
        #expect(walk.face == DrawnFilm.Face(font: "LRFilmChildWalk-Regular", file: "LRFilmChildWalk-Regular.ttf"))
        #expect(walk.stills == [.walk: "A", .stand: "B", .seat: "C"] && walk.moves)
        #expect(walk.length == 600 && walk.lanes == 20 && walk.allHours == 100..<220 && walk.life == 216_000)
        #expect(walk.firstHour(lane: 0) == 100 && walk.firstHour(lane: 19) == 214)
        #expect(walk.parts.count == 18 && walk.parts[4].name == "dashWalk" && walk.parts[4].goesRound && !walk.parts[4].isSteady)
        #expect(walk.parts[7].rest == .stand && !walk.parts[7].takesAChange && walk.parts[17].rest == .seat && walk.parts[17].takesAChange)

        let frames: DrawnFilm.Channel = try #require(film.channel(.child, "frames"))
        #expect(frames.parts.isEmpty && frames.lanes == 1 && frames.allHours == 800..<801 && frames.part(at: 0) == nil)

        #expect(child.answers.map(\.name) == ["wave", "laugh"] && child.answers.map(\.calm) == [137, 474])
        #expect(child.moments == [
            DrawnFilm.Moment(name: .up, from: .sleep, channel: "moments", begin: 0, calm: 251, to: .seat),
            DrawnFilm.Moment(name: .asleep, from: .seat, channel: "moments", begin: 401, calm: 445, to: .sleep),
        ])
        #expect(child.moments.map { child.stand(in: $0)?.at } == [127, nil])
        let ground: DrawnFilm.Ground = try #require(child.ground)
        #expect(ground.strip == 1_440 && ground.scale == 2 && ground.cut == "A" && ground.full == "B")
        #expect(ground.shutters.map(\.widthPx) == [516, 1_160])
        #expect(Set(ground.fonts.keys) == ["clear", "cloudy", "rain", "night", "pale", "pale-night"])
        #expect(ground.below["clear"] == [.init(row: 136, colour: 0xC9_B183), .init(row: 150, colour: 0xB8_A06F)])
        let passage: DrawnFilm.Passage = try #require(child.passage)
        #expect(passage.walkOut?.x.count == 46 && passage.walkOut?.at == Array(0..<46) && passage.walkOut?.length == 46 && passage.behind.isEmpty)
        #expect(passage.comeUp?.x.count == 21 && passage.comeUp?.x.last == -28 && passage.walkIn == nil, "nobody is younger than the child")
        #expect(passage.arrive == DrawnFilm.Passage.Arrive(channel: "arrive", from: 0, comes: 91, film: 96, level: 100, calm: 224))
        #expect(film.files == [
            "LRFilmChildAnswers-Regular.ttf", "LRFilmChildMoments-Regular.ttf", "LRFilmChildWalk-Regular.ttf", "LRFilmOnce-Regular.ttf",
            "LRFilmShutter-Regular.ttf", "LRFilmShutterSmall-Regular.ttf", "LRFilmShutterWide-Regular.ttf", "LRGroundChildClear-Regular.ttf",
            "LRGroundChildCloudy-Regular.ttf", "LRGroundChildNight-Regular.ttf", "LRGroundChildPale-Regular.ttf",
            "LRGroundChildPaleNight-Regular.ttf", "LRGroundChildRain-Regular.ttf",
        ])
    }

    @Test("a film goes round: every tenth lies in the part that says so, and the ground is where the bake put it")
    func places() throws {
        let walk: DrawnFilm.Channel = try #require(try Self.film(Self.example).channel(.child, "walk"))
        #expect(walk.tenth(600) == 0 && walk.tenth(-1) == 599 && walk.tenth(1_250) == 50)
        #expect([0, 29, 30, 66, 67, 599].map { walk.part(at: $0) } == [0, 0, 1, 2, 3, 17] && walk.part(at: 667) == 3)
        let steady: DrawnFilm.Part = walk.parts[3]
        #expect(steady.step(at: 67) == 0 && steady.step(at: 82) == 5 && steady.step(at: 87) == nil)
        // 24 pixels a tenth, round a strip of 1,440.
        #expect([67, 68, 86].map { steady.ground(at: $0, strip: 1_440) } == [602, 626, 1_058])
        #expect([117, 126].map { walk.parts[5].ground(at: $0, strip: 1_440) } == [842, 1_058] && steady.ground(at: 67, strip: 600) == 2)
        #expect(walk.parts[2].ground(at: 40, strip: 1_440) == nil && walk.parts[7].ground(at: 152, strip: 1_440) == 0)
        // An act in the walk begins somewhere, and how the ground goes back inside it is its own affair: the child dashes off.
        #expect([87, 88, 116].map { walk.parts[4].ground(at: $0, strip: 1_440) } == [1_082, nil, nil])
        // The one place where a walk begins in the middle of a round: the ground has taken up the next one, over nine tenths.
        let arrive: DrawnFilm.Channel = try #require(try Self.film(Self.example).channel(.child, "arrive"))
        let parts: [DrawnFilm.Part] = [91, 100, 101].compactMap { arrive.part(at: $0) }.map { arrive.parts[$0] }
        #expect(parts.map(\.isSteady) == [false, true, true] && parts.map { $0.step(at: $0.at) } == [0, 9, 0])
        #expect(parts.map { $0.ground(at: $0.at, strip: 1_440) } == [0, 98, 122] && parts[0].ground(at: 95, strip: 1_440) == nil)
        for channel in MadeUpFilm.film.ages.values.flatMap(\.channels.values) where !channel.parts.isEmpty {
            for (index, part) in channel.parts.enumerated() {
                #expect(channel.part(at: part.at) == index && channel.part(at: part.end - 1) == index)
            }
        }
    }

    @Test("the film the other tests play has every channel of every age, and an answer out of the walk for each place of the ground")
    func theMadeUpOne() throws {
        let film: DrawnFilm = MadeUpFilm.film
        #expect(film.problems == [] && Set(film.ages.keys) == Set(FigureAgeLevel.allCases))
        let everyone: Set<String> = [
            "walk", "walkTired", "seat", "seatTired", "sleep", "walkAnswers", "seatAnswers", "sleepAnswers", "moments", "frames",
        ]
        for (level, age) in film.ages {
            #expect(Set(age.channels.keys) == (level == .old ? everyone : everyone.union(["run", "arrive"])))
            let strip: Int = try #require(age.ground?.strip)
            let walk: DrawnFilm.Channel = try #require(age.channels["walk"])
            let round: DrawnFilm.Part = try #require(walk.parts.first { $0.isSteady })
            let perRound: Int = round.road / (round.length / round.round)
            for order in 1...4 {
                let places: [Int] = age.answers.filter { $0.from == .walk && $0.order == order }.compactMap { answer in
                    let channel: DrawnFilm.Channel? = age.channels[answer.channel]
                    return channel?.part(at: answer.lead).flatMap { channel?.parts[$0].ground(at: answer.lead, strip: strip) }
                }
                #expect(Set(places).count == strip / perRound, "\(level) \(order)")
            }
            #expect(walk.parts.contains { $0.takesAChange })
            // The oldest never goes ahead of somebody older nor comes up from behind, the youngest never comes after somebody younger.
            let passage: DrawnFilm.Passage = try #require(age.passage)
            #expect((passage.walkOut != nil) == (level != .old) && (passage.comeUp != nil) == (level != .old) && (passage.arrive != nil) == (level != .old))
            #expect((passage.walkIn != nil) == (level != .child))
            for name in DrawnFilm.Moment.Name.allCases {
                #expect(Set(age.moments.filter { $0.name == name }.map(\.from)) == Set(name.from), "\(level) \(name)")
            }
            #expect(Set((age.passage?.behind ?? [:]).keys) == Set(FigureAgeLevel.allCases.filter { $0 < level }))
        }
    }

    @Test("a table of another format, version or rate is not this widget's", arguments: [
        ("\"longroad-drawn-film\"", "\"longroad-drawn-clips\""), ("\"version\": 1", "\"version\": 2"), ("\"fps\": 10", "\"fps\": 15"),
        ("\"child\": {\n", "\"uncle\": {\n"), ("\"stand\": \"B\"", "\"float\": \"B\""), ("\"#c9b183\"", "\"sand\""), ("\"is\": \"way\"", "\"is\": \"hop\""),
        ("\"name\": \"asleep\"", "\"name\": \"nodding\""),
    ])
    func another(change: (old: String, new: String)) throws {
        #expect(try Self.refusal(Self.changed(change.old, change.new)) != "")
    }

    @Test("what does not add up is refused, and the reason is said", arguments: [
        // A hole, an overlap, a film that ends too early.
        ("{\"at\": 150, \"for\": 4", "{\"at\": 150, \"for\": 3", "child: walk: its parts do not join: one ends at 153, the next begins at 154."),
        ("{\"at\": 150, \"for\": 4", "{\"at\": 150, \"for\": 5", "one ends at 155, the next begins at 154."),
        ("\"for\": 256", "\"for\": 255", "walk: its parts end at 599 and its film at 600."),
        ("\"hour\": 100, \"hours\": 6, \"minutes\": 1", "\"hour\": 100, \"hours\": 6, \"minutes\": 7", "7 minutes do not go into an hour."),
        // The hours are the lanes: three digits, and none twice.
        ("\"hour\": 100, \"hours\": 6", "\"hour\": 99, \"hours\": 6", "its hours are 99..<219, not from 100 to 999."),
        ("\"hour\": 800, \"hours\": 1", "\"hour\": 1000, \"hours\": 1", "its hours are 1000..<1001, not from 100 to 999."),
        ("\"hour\": 740", "\"hour\": 219", "walk and walkAnswers share the hour 219."),
        ("\"hour\": 780", "\"hour\": 779", "arrive and moments share the hour 779."),
        // The ground: every rest at 0, and no jump under his feet.
        ("{\"at\": 344, \"for\": 256, \"is\": \"rest\", \"name\": \"seat\"}", "{\"at\": 344, \"for\": 256, \"is\": \"rest\", \"name\": \"seat\", \"place\": 240}",
         "walk: the ground at the rest at 344 lies at 240, not at 0."),
        ("\"round\": 10, \"place\": 1082, \"road\": 1200", "\"round\": 10, \"place\": 1083, \"road\": 1200", "walk: the ground jumps at 87."),
        ("\"place\": 1322", "\"place\": 1440", "walkAnswers: the ground at 30 lies nowhere."),
        ("\"first\": 9, \"place\": 98", "\"first\": 8, \"place\": 98", "the walk at 100 begins in the middle of a step."),
        ("\"at\": 67, \"for\": 20, \"is\": \"walk\", \"round\": 10", "\"at\": 67, \"for\": 20, \"is\": \"walk\", \"round\": 10, \"first\": 5",
         "the walk at 67 begins in the middle of a step."),
        ("\"at\": 67, \"for\": 20, \"is\": \"walk\", \"round\": 10", "\"at\": 67, \"for\": 20, \"is\": \"walk\", \"round\": 7",
         "the walk at 67 does not end with a whole round."),
        // The answers and the coming of the next one.
        ("\"lead\": 0, \"act\": 30", "\"lead\": 10, \"act\": 30", "the answer wave at 30 has only 20 tenths of walk before it."),
        ("\"lead\": 287", "\"lead\": 285", "the answer laugh at 317 does not begin where its lead-in ends."),
        ("\"act\": 317, \"calm\": 474", "\"act\": 317, \"calm\": 440", "the answer laugh at 317 ends in no rest in which the day could take over."),
        ("{\"at\": 137, \"for\": 150, \"is\": \"rest\", \"name\": \"seat\"}",
         "{\"at\": 137, \"for\": 146, \"is\": \"rest\", \"name\": \"seat\"}, {\"at\": 283, \"for\": 4, \"is\": \"act\", \"name\": \"seatBlink\"}",
         "the answer wave at 30 ends in no rest in which the day could take over."),
        ("\"order\": 2, \"from\": \"walk\"", "\"order\": 2, \"from\": \"seat\"", "the answer laugh at 317 is for seat and comes out of the walk."),
        ("\"channel\": \"walkAnswers\", \"lead\": 0", "\"channel\": \"frames\", \"lead\": 0", "the answer wave at 30 is in frames, which is no film."),
        ("\"from\": 0, \"comes\": 91", "\"from\": 20, \"comes\": 91", "passage: the next one does not come into the film."),
        ("\"level\": 100", "\"level\": 99", "passage: the next one does not come into the film."),
        ("\"film\": 96", "\"film\": 91", "passage: the next one does not come into the film."),
        ("\"name\": \"comes\"", "\"name\": \"strolls\"", "passage: the next one does not come into the film."),
        ("{\"at\": 224, \"for\": 376, \"is\": \"rest\", \"name\": \"stand\"}", "{\"at\": 224, \"for\": 376, \"is\": \"rest\", \"name\": \"seat\"}",
         "passage: the next one does not come into the film."),
        ("-142, -118, -95", "-142, -112, -95", "passage: the next one slides as the ground sets off."),
        ("\"originPx\": [108, 286]", "\"originPx\": [28, 286]", "passage: the tile does not reach back to where the film shows the next one."),
        ("\"first\": 0, \"for\": 46", "\"first\": 0, \"for\": 45", "passage: walkOut does not say where each of its pictures stands, and when."),
        ("\"first\": 92, \"for\": 21", "\"first\": 91, \"for\": 21", "passage: two of its ways share the second 91."),
        ("\"first\": 92, \"for\": 21", "\"first\": 3580, \"for\": 21", "passage: comeUp does not say where each of its pictures stands, and when."),
        ("938, 962]", "938, 930]", "passage: walkOut is not the whole way."),
        ("[5, 11, 20", "[15, 16, 20", "passage: walkOut is not the whole way."),
        ("[-478, -454", "[-458, -454", "passage: comeUp is not the whole way."),
        ("-41, -28]", "-41, -41]", "passage: comeUp is not the whole way."),
        ("\"comeUp\"", "\"walkIn\"", "passage: nobody comes up until the film shows the next one."),
        ("\"arrive\": {\"channel\"", "\"arrives\": {\"channel\"", "passage: the next one comes up, and no film goes on with him."),
        ("\"arrive\": {\"channel\"", "\"behind\": {\"middle\": {\"first\": 134, \"for\": 1, \"x\": [-1]}}, \"arrive\": {\"channel\"",
         "child: passage: no middle comes up from behind."),
        // The day's moments.
        ("\"begin\": 0", "\"begin\": 6", "the moment up at 6 begins in no rest in which an entry could change."),
        ("\"begin\": 0", "\"begin\": 24", "the moment up at 24 is for sleep and comes out of something else."),
        ("\"calm\": 251", "\"calm\": 250", "the moment up at 0 ends in no rest in which the day could take over."),
        ("\"calm\": 445, \"to\": \"sleep\"", "\"calm\": 445, \"to\": \"seat\"", "the moment asleep at 401 leads from seat to seat."),
        ("\"begin\": 401", "\"begin\": 251", "the moment up at 0 has no rests of its own."),
        ("\"name\": \"asleep\", \"from\": \"seat\"", "\"name\": \"up\", \"from\": \"seat\"", "the moment up at 401 leads from seat to sleep."),
        ("{\"at\": 127, \"for\": 15, \"is\": \"rest\"", "{\"at\": 127, \"for\": 15, \"is\": \"act\"", "the moment up at 0 has no stand in which another one could come."),
        ("\"channel\": \"moments\", \"begin\": 0", "\"channel\": \"frames\", \"begin\": 0", "the moment up at 0 is in frames, which is no film."),
        // What is missing altogether.
        ("\"widthPx\": 220, \"heightPx\": 290", "\"widthPx\": 0, \"heightPx\": 290", "walk: it has no tile."),
        ("\"widthPx\": 220, \"heightPx\": 290", "\"widthPx\": 291, \"heightPx\": 290", "walk: its tile is wider than high, and the shutter does not cover it."),
        ("\"font\": \"LRFilmChildAnswers-Regular\"", "\"font\": \"\"", "walkAnswers: it has no font."),
        ("\"cut\": \"A\"", "\"cut\": \"\"", "ground: the strip that stands still is one character."),
        ("\"name\": \"stand\", \"place\": 480", "\"name\": \"kneel\", \"place\": 480", "nobody rests as kneel, at 340."),
    ])
    func refused(change: (old: String, new: String, why: String)) throws {
        let why: String = try Self.refusal(Self.changed(change.old, change.new))
        #expect(why.contains(change.why), "\(change.new): \(why)")
    }

    @Test("a film of the day whose doors are too far apart is refused, a seat's in which nobody stands, a sleep in which somebody wakes, and one that no moment leads to")
    func doors() throws {
        let film: DrawnFilm = MadeUpFilm.film
        let him: DrawnFilm.Age = try #require(film.ages[.middle])
        /// What is wrong with the film when the parts of his channel `name` are others.
        func problems(_ name: String, _ change: (DrawnFilm.Part) -> DrawnFilm.Part) throws -> [String] {
            var channels: [String: DrawnFilm.Channel] = him.channels
            let was: DrawnFilm.Channel = try #require(channels[name])
            channels[name] = DrawnFilm.Channel(
                face: was.face, stills: was.stills, hour: was.hour, hours: was.hours, minutes: was.minutes, widthPx: was.widthPx, heightPx: was.heightPx,
                originPx: was.originPx, tops: was.tops, moves: was.moves, parts: was.parts.map(change)
            )
            var ages: [FigureAgeLevel: DrawnFilm.Age] = film.ages
            ages[.middle] = DrawnFilm.Age(
                tall: him.tall, channels: channels, answers: him.answers, moments: him.moments, ground: him.ground, passage: him.passage
            )
            return DrawnFilm(pxPerUnit: film.pxPerUnit, scale: film.scale, shutter: film.shutter, once: film.once, ages: ages).problems
        }
        func act(_ part: DrawnFilm.Part) -> DrawnFilm.Part { DrawnFilm.Part(at: part.at, length: part.length, kind: .act, name: "looks") }
        #expect(try problems("walk") { $0 } == [])
        #expect(try problems("walk") { $0.rest == .seat ? act($0) : $0 } == ["middle: walk: for more than 1800 tenths no entry could change."])
        #expect(try problems("seat") { $0.rest == .stand ? act($0) : $0 } == ["middle: seat: for more than 2400 tenths nobody stands where another one could come."])
        let wakes: [String] = try problems("sleep") { $0.at == 200 ? DrawnFilm.Part(at: 200, length: $0.length, kind: .rest, name: "seat") : $0 }
        #expect(wakes == ["middle: sleep: he rests in it awake."])
        // Without the moments: nobody would come to sleep and out of it.
        let sleeper = DrawnFilm.Age(tall: him.tall, channels: him.channels, answers: him.answers, ground: him.ground, passage: him.passage)
        let alone = DrawnFilm(pxPerUnit: film.pxPerUnit, scale: film.scale, shutter: film.shutter, once: film.once, ages: [.middle: sleeper])
        #expect(alone.problems.filter { $0.contains("sleep") } == [
            "middle: sleep: there is no moment asleep that leads into it.", "middle: sleep: there is no moment up that leads out of it.",
        ])
    }

    @Test("who stays behind stands on the ground that goes with the next one's steps, picture by picture")
    func behind() throws {
        let film: DrawnFilm = MadeUpFilm.film
        let old: DrawnFilm.Age = try #require(film.ages[.old])
        let passage: DrawnFilm.Passage = try #require(old.passage)
        /// What is wrong with the film when the older man stays behind the child at `x`.
        func problems(_ x: [Int]) -> [String] {
            let stands = DrawnFilm.Passage.Pictures(first: 400, x: x, length: x.count)
            let other = DrawnFilm.Passage(walkIn: passage.walkIn, behind: [.child: stands])
            var ages: [FigureAgeLevel: DrawnFilm.Age] = film.ages
            ages[.old] = DrawnFilm.Age(
                tall: old.tall, channels: old.channels, answers: old.answers, moments: old.moments, ground: old.ground, passage: other
            )
            return DrawnFilm(pxPerUnit: film.pxPerUnit, scale: film.scale, shutter: film.shutter, once: film.once, ages: ages).problems
        }
        let right: [Int] = try #require(passage.behind[.child]).x
        #expect(problems(right) == [] && right.first == -1 && (right.last ?? 0) <= -460)
        #expect(problems(Array(right.dropLast())) == ["old: passage: behind the child is not the whole way."])
        // A pixel too far once the ground runs; forward again while it sets off, and then the next one's shoes slide on it too.
        var wrong: [Int] = right
        wrong[20] -= 1
        #expect(problems(wrong) == ["old: passage: who stays behind the child slides on the ground."])
        wrong = right
        wrong[3] = 0
        #expect(problems(wrong) == ["old: passage: who stays behind the child slides on the ground.", "old: passage: the child slides as the ground sets off."])
    }

    @Test("the older man walks in with every second picture far from the place and where he settles, and stands at the place when his way is over")
    func walksIn() throws {
        let passage: DrawnFilm.Passage = try #require(MadeUpFilm.film.ages[.old]?.passage)
        let way: DrawnFilm.Passage.Pictures = try #require(passage.walkIn)
        #expect(way.x.count == way.at.count && way.x.count < way.length && way.x.last == 0 && way.values == way.first..<(way.first + 2 * way.x.count))
        #expect(zip(way.at, way.at.dropFirst()).map { $1 - $0 }.max() == 2)
        // A list whose moments are missing where pictures are, or the other way round, is none.
        let short = DrawnFilm.Passage.Pictures(first: way.first, x: way.x, at: Array(way.at.dropLast()), length: way.length)
        let late = DrawnFilm.Passage.Pictures(first: way.first, x: way.x, at: way.at, length: way.at.last ?? 0)
        for wrong in [short, late] {
            let him: DrawnFilm.Age = try #require(MadeUpFilm.film.ages[.old])
            let other = DrawnFilm.Passage(walkIn: wrong)
            let age = DrawnFilm.Age(tall: him.tall, channels: him.channels, answers: him.answers, moments: him.moments, ground: him.ground, passage: other)
            let film = DrawnFilm(pxPerUnit: 0.21, scale: 3, shutter: MadeUpFilm.film.shutter, once: nil, ages: [.old: age])
            #expect(film.problems == ["old: passage: walkIn does not say where each of its pictures stands, and when."])
        }
    }

    @Test("a shared hour is found between any two channels, and the ground needs a table of its own to move over")
    func sharedAndMissing() throws {
        let child: DrawnFilm.Age = try #require(try Self.film(Self.example).ages[.child])
        func film(_ channels: [String: DrawnFilm.Channel], ground: DrawnFilm.Ground?) -> DrawnFilm {
            let age = DrawnFilm.Age(tall: 1_030, channels: channels, ground: ground)
            let face = DrawnFilm.Face(font: "LRFilmShutter-Regular", file: "LRFilmShutter-Regular.ttf")
            return DrawnFilm(pxPerUnit: 0.21, scale: 3, shutter: face, once: nil, ages: [.child: age])
        }
        let walk: DrawnFilm.Channel = try #require(child.channels["walk"])
        #expect(film(["walk": walk], ground: child.ground).problems == [])
        #expect(film(["walk": walk], ground: nil).problems == ["child: walk: it moves over no ground."])
        #expect(film(["walk": walk, "again": walk], ground: child.ground).problems == ["child: again and walk share the hour 100."])
        #expect(film([:], ground: nil).problems == ["child: there is no channel."])
    }
}
