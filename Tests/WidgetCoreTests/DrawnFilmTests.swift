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
        #expect(walk.stills == [.walk: "A", .stand: "B"] && walk.moves)
        #expect(walk.length == 600 && walk.lanes == 20 && walk.allHours == 100..<220 && walk.life == 216_000)
        #expect(walk.firstHour(lane: 0) == 100 && walk.firstHour(lane: 19) == 214)
        #expect(walk.parts.count == 7 && walk.parts[2].name == "lookUp" && walk.parts[2].goesRound && !walk.parts[2].isSteady)
        #expect(walk.parts[4].rest == .stand && !walk.parts[4].takesAChange && walk.parts[6].takesAChange)

        let frames: DrawnFilm.Channel = try #require(film.channel(.child, "frames"))
        #expect(frames.parts.isEmpty && frames.lanes == 1 && frames.allHours == 800..<801 && frames.part(at: 0) == nil)

        #expect(child.answers.map(\.name) == ["waveWalk", "laugh"] && child.answers.map(\.calm) == [103, 283])
        #expect(child.moments == [
            DrawnFilm.Moment(name: .up, from: .sleep, channel: "moments", begin: 0, calm: 98, to: .stand),
            DrawnFilm.Moment(name: .energyDrops, from: .stand, channel: "moments", begin: 128, calm: 230, to: .seat),
        ])
        let ground: DrawnFilm.Ground = try #require(child.ground)
        #expect(ground.strip == 1_380 && ground.scale == 2 && ground.cut == "A" && ground.full == "B")
        #expect(ground.shutters.map(\.widthPx) == [516, 1_160])
        #expect(Set(ground.fonts.keys) == ["clear", "cloudy", "rain", "night", "pale", "pale-night"])
        #expect(ground.below["clear"] == [.init(row: 136, colour: 0xC9_B183), .init(row: 150, colour: 0xB8_A06F)])
        let passage: DrawnFilm.Passage = try #require(child.passage)
        #expect(passage.walkOut?.x.count == 32 && passage.walkOut?.road == 575 && passage.walkOn?.road == 230 && passage.behind.isEmpty)
        #expect(passage.arrive == DrawnFilm.Passage.Arrive(channel: "arrive", from: 0, comes: 91, x: -115, level: 100, calm: 224))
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
        #expect([0, 31, 32, 91, 92, 599].map { walk.part(at: $0) } == [0, 0, 1, 1, 2, 6] && walk.part(at: 632) == 1)
        let steady: DrawnFilm.Part = walk.parts[1]
        #expect(steady.step(at: 32) == 0 && steady.step(at: 47) == 5 && steady.step(at: 92) == nil)
        // 23 pixels a tenth, from 575 on, round a strip of 1,380.
        #expect([32, 33, 67, 91].map { steady.ground(at: $0, strip: 1_380) } == [575, 598, 0, 552])
        #expect(walk.parts[0].ground(at: 5, strip: 1_380) == nil && walk.parts[4].ground(at: 140, strip: 1_380) == 0)
        // An act in the walk begins somewhere, and how the ground goes back inside it is its own affair: the child dashes off.
        #expect([92, 93, 111].map { walk.parts[2].ground(at: $0, strip: 1_380) } == [575, nil, nil])
        // The one place where a walk begins in the middle of a round: the ground has taken up the next one, over nine tenths.
        let arrive: DrawnFilm.Channel = try #require(try Self.film(Self.example).channel(.child, "arrive"))
        let parts: [DrawnFilm.Part] = [91, 100, 101].compactMap { arrive.part(at: $0) }.map { arrive.parts[$0] }
        #expect(parts.map(\.isSteady) == [false, true, true] && parts.map { $0.step(at: $0.at) } == [0, 9, 0])
        #expect(parts.map { $0.ground(at: $0.at, strip: 1_380) } == [0, 92, 115] && parts[0].ground(at: 95, strip: 1_380) == nil)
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
            "walk", "walkTired", "seat", "seatTired", "sleep", "walkAnswers", "seatAnswers", "sleepAnswers", "moments", "arrive", "frames",
        ]
        for (level, age) in film.ages {
            #expect(Set(age.channels.keys) == (level == .old ? everyone : everyone.union(["run"])))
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
            #expect(walk.parts.contains { $0.takesAChange } && age.passage?.arrive != nil)
            #expect(Set(age.moments.map(\.name)) == Set(DrawnFilm.Moment.Name.allCases))
            #expect(Set((age.passage?.behind ?? [:]).keys) == Set(FigureAgeLevel.allCases.filter { $0 < level }))
        }
    }

    @Test("a table of another format, version or rate is not this widget's", arguments: [
        ("\"longroad-drawn-film\"", "\"longroad-drawn-clips\""), ("\"version\": 1", "\"version\": 2"), ("\"fps\": 10", "\"fps\": 15"),
        ("\"child\": {\n", "\"uncle\": {\n"), ("\"stand\": \"B\"", "\"float\": \"B\""), ("\"#c9b183\"", "\"sand\""), ("\"is\": \"way\"", "\"is\": \"hop\""),
        ("\"name\": \"energyDrops\"", "\"name\": \"nodding\""),
    ])
    func another(change: (old: String, new: String)) throws {
        #expect(try Self.refusal(Self.changed(change.old, change.new)) != "")
    }

    @Test("what does not add up is refused, and the reason is said", arguments: [
        // A hole, an overlap, a film that ends too early.
        ("{\"at\": 135, \"for\": 12", "{\"at\": 135, \"for\": 11", "child: walk: its parts do not join: one ends at 146, the next begins at 147."),
        ("{\"at\": 135, \"for\": 12", "{\"at\": 135, \"for\": 13", "one ends at 148, the next begins at 147."),
        ("\"for\": 425", "\"for\": 424", "walk: its parts end at 599 and its film at 600."),
        ("\"hour\": 100, \"hours\": 6, \"minutes\": 1", "\"hour\": 100, \"hours\": 6, \"minutes\": 7", "7 minutes do not go into an hour."),
        // The hours are the lanes: three digits, and none twice.
        ("\"hour\": 100, \"hours\": 6", "\"hour\": 99, \"hours\": 6", "its hours are 99..<219, not from 100 to 999."),
        ("\"hour\": 800, \"hours\": 1", "\"hour\": 1000, \"hours\": 1", "its hours are 1000..<1001, not from 100 to 999."),
        ("\"hour\": 740", "\"hour\": 219", "walk and walkAnswers share the hour 219."),
        ("\"hour\": 780", "\"hour\": 779", "arrive and moments share the hour 779."),
        // The ground: every rest at 0, and no jump under his feet.
        ("{\"at\": 175, \"for\": 425, \"is\": \"rest\", \"name\": \"stand\"}", "{\"at\": 175, \"for\": 425, \"is\": \"rest\", \"name\": \"stand\", \"place\": 230}",
         "walk: the ground at the rest at 175 lies at 230, not at 0."),
        ("\"walks\": true, \"round\": 10, \"place\": 575, \"road\": 460}", "\"walks\": true, \"round\": 10, \"place\": 576, \"road\": 460}",
         "walk: the ground jumps at 92."),
        ("\"place\": 1265", "\"place\": 1380", "walkAnswers: the ground at 30 lies nowhere."),
        ("\"first\": 9, \"place\": 92", "\"first\": 8, \"place\": 92", "the walk at 100 begins in the middle of a step."),
        ("\"at\": 32, \"for\": 60, \"is\": \"walk\", \"round\": 10", "\"at\": 32, \"for\": 60, \"is\": \"walk\", \"round\": 10, \"first\": 5",
         "the walk at 32 begins in the middle of a step."),
        ("\"round\": 10, \"place\": 575, \"road\": 1380", "\"round\": 7, \"place\": 575, \"road\": 1380", "the walk at 32 does not end with a whole round."),
        // The answers and the coming of the next one.
        ("\"lead\": 0, \"act\": 30", "\"lead\": 10, \"act\": 30", "the answer waveWalk at 30 has only 20 tenths of walk before it."),
        ("\"lead\": 133", "\"lead\": 131", "the answer laugh at 163 does not begin where its lead-in ends."),
        ("\"act\": 163, \"calm\": 283", "\"act\": 163, \"calm\": 186", "the answer laugh at 163 ends in no rest in which the day could take over."),
        ("\"order\": 2, \"from\": \"walk\"", "\"order\": 2, \"from\": \"seat\"", "the answer laugh at 163 is for seat and comes out of the walk."),
        ("\"channel\": \"walkAnswers\", \"lead\": 0", "\"channel\": \"frames\", \"lead\": 0", "the answer waveWalk at 30 is in frames, which is no film."),
        ("\"from\": 0, \"comes\": 91", "\"from\": 20, \"comes\": 91", "passage: the next one does not come into the film."),
        ("\"level\": 100", "\"level\": 99", "passage: the next one does not come into the film."),
        ("\"name\": \"comes\"", "\"name\": \"strolls\"", "passage: the next one does not come into the film."),
        ("\"x\": -115", "\"x\": -110", "passage: the next one slides as the ground sets off."),
        ("\"originPx\": [195, 286]", "\"originPx\": [95, 286]", "passage: the tile does not reach back to where the next one comes."),
        ("\"first\": 64, \"for\": 10", "\"first\": 64, \"for\": 11", "passage: walkOn does not say where each of its pictures stands."),
        ("\"first\": 64, \"for\": 10, \"road\": 230", "\"first\": 64, \"for\": 10", "passage: walkOn does not go on from the place."),
        ("\"behind\": {}", "\"behind\": {\"middle\": {\"first\": 84, \"for\": 1, \"x\": [-1]}}", "child: passage: no middle comes up from behind."),
        // The day's moments.
        ("\"begin\": 0", "\"begin\": 6", "the moment up at 6 begins in no rest in which an entry could change."),
        ("\"begin\": 0", "\"begin\": 24", "the moment up at 24 is for sleep and comes out of something else."),
        ("\"calm\": 98", "\"calm\": 100", "the moment up at 0 ends in no rest in which the day could take over."),
        ("\"calm\": 230, \"to\": \"seat\"", "\"calm\": 230, \"to\": \"stand\"", "the moment energyDrops at 128 ends in no rest in which the day could take over."),
        ("\"begin\": 128", "\"begin\": 98", "the moment up at 0 has no rests of its own."),
        ("\"channel\": \"moments\", \"begin\": 0", "\"channel\": \"frames\", \"begin\": 0", "the moment up at 0 is in frames, which is no film."),
        // What is missing altogether.
        ("\"widthPx\": 170, \"heightPx\": 290", "\"widthPx\": 0, \"heightPx\": 290", "walk: it has no tile."),
        ("\"widthPx\": 170, \"heightPx\": 290", "\"widthPx\": 291, \"heightPx\": 290", "walk: its tile is wider than high, and the shutter does not cover it."),
        ("\"font\": \"LRFilmChildAnswers-Regular\"", "\"font\": \"\"", "walkAnswers: it has no font."),
        ("\"cut\": \"A\"", "\"cut\": \"\"", "ground: the strip that stands still is one character."),
        ("\"name\": \"stand\", \"place\": 460", "\"name\": \"kneel\", \"place\": 460", "nobody rests as kneel, at 186."),
    ])
    func refused(change: (old: String, new: String, why: String)) throws {
        let why: String = try Self.refusal(Self.changed(change.old, change.new))
        #expect(why.contains(change.why), "\(change.new): \(why)")
    }

    @Test("who stays behind stands on the ground that goes with the next one's steps, picture by picture")
    func behind() throws {
        let film: DrawnFilm = MadeUpFilm.film
        let old: DrawnFilm.Age = try #require(film.ages[.old])
        let passage: DrawnFilm.Passage = try #require(old.passage)
        /// What is wrong with the film when the older man stays behind the child at `x`.
        func problems(_ x: [Int]) -> [String] {
            let stands = DrawnFilm.Passage.Pictures(first: 90, x: x, length: x.count)
            let other = DrawnFilm.Passage(walkOut: passage.walkOut, walkOn: passage.walkOn, behind: [.child: stands], arrive: passage.arrive)
            var ages: [FigureAgeLevel: DrawnFilm.Age] = film.ages
            ages[.old] = DrawnFilm.Age(
                tall: old.tall, channels: old.channels, answers: old.answers, moments: old.moments, ground: old.ground, passage: other
            )
            return DrawnFilm(pxPerUnit: film.pxPerUnit, scale: film.scale, shutter: film.shutter, once: film.once, ages: ages).problems
        }
        let right: [Int] = try #require(passage.behind[.child]).x
        #expect(problems(right) == [] && right.first == -1 && (right.last ?? 0) <= -514)
        let slides: [String] = ["old: passage: who stays behind the child slides on the ground."]
        // A pixel too far once the ground runs; forward again while it sets off.
        var wrong: [Int] = right
        wrong[20] -= 1
        #expect(problems(wrong) == slides)
        wrong = right
        wrong[3] = 0
        #expect(problems(wrong) == slides)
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
