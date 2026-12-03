import Foundation
import Testing
import VitalsCore
@testable import WidgetCore

/// The drawn cycles (2 December 2026; Roger: "主要是现在把微静的很僵硬的动态问题改掉"): a period of 20, 30 or 60 seconds that rests
/// and acts, its holds on hold lanes (one picture between two window shutters) and every other frame on relay lanes of the
/// period whose pictures share chain fonts (`DrawnFigureCycle`, `DrawnFigureCycleLanes`). The relay invariant over every 10 ms of
/// a minute, the holds' edges and the periods' wraps included, on time and with every timer late by up to a frame; what makes a
/// cycle unplayable; its cold start; its table entry, read leniently; which states play it (`DrawnFigurePlays`); and the bundled
/// table's cycles against the bake's recipe and the moves table they are composed from (tools/drawn-moves/moves.json). Pure:
/// they run on Linux too (`pureWidgetCore`). tools/widget-bake/lanes.py plays the same lanes on the baked fonts at 1 ms.
@Suite("Drawn figure prototype: the cycles, their hold lanes and the period they play")
struct DrawnFigureCycleTests {

    typealias Lanes = DrawnFigureCycleLanes

    // MARK: - The lanes

    @Test("the test cycle as the bake plans it, over a minute and over half a minute: 21 relay lanes round the action, the second ten on the first ten's values, and 5 hold lanes over the rest, usable, every frame covered twice")
    func fixture() {
        let shutters: [Int: [String]] = [
            60: ["LRDrawnPulse60-Regular", "LRDrawnWindow30-Regular"], 30: ["LRDrawnPulse30-Regular", "LRDrawnWindow15Of30-Regular"],
        ]
        for seconds in [60, 30] {
            let cycle = Self.minute(seconds: seconds)
            #expect(cycle.isUsable, "\(seconds) s")
            #expect(cycle.lanes == 26 && cycle.relays.count == 21 && cycle.holds.count == 5)
            #expect(cycle.framePictures?.count == 10 * seconds && cycle.windowSeconds == seconds / 2)
            #expect(cycle.sampledFontNames == ["LRDrawnCycleChildIdleTiredSeat0-Regular"] + (shutters[seconds] ?? []))
            #expect(cycle.fontNames == cycle.sampledFontNames)
            // Each relay lane's two values are its frame before and its own, in every period of the minute (its timer a period
            // on); each hold lane's the hold's picture.
            let pictures: [Int] = cycle.framePictures ?? []
            for relay in cycle.relays {
                for period in stride(from: 0, to: 60, by: seconds) {
                    let before: Int = pictures[(relay.frame + cycle.frames - 1) % cycle.frames]
                    #expect(cycle.picture(font: relay.font, value: relay.value + period) == pictures[relay.frame], "frame \(relay.frame)")
                    #expect(cycle.picture(font: relay.font, value: relay.value - 1 + period) == before, "frame \(relay.frame)")
                }
            }
            // The action played twice is stored once: its 21 relay lanes on 12 values.
            #expect(Set(cycle.relays.map(\.value)).count == 12)
            #expect(cycle.holds.allSatisfy { cycle.picture(font: $0.font, value: $0.value) == 10 })
        }
    }

    @Test("on time, at every 10 ms of a minute and across its periods' wraps: exactly two lanes open, both drawing the picture due, the holds' edges included")
    func onTime() throws {
        for cycle in try [Self.minute(), Self.minute(seconds: 30), Self.bundled()] {
            let reference = DrawnFigureSequenceLanes.reference(for: Date(timeIntervalSince1970: 1_795_000_000.4))
            var seen: Set<Int> = []
            // From 0.5 s before a whole minute, every 10 ms (off the frames' edges by 3 ms), a whole minute and a second.
            for step in 0..<6_100 {
                let now: Date = reference.addingTimeInterval(60 * 7 - 0.5 + 0.003 + Double(step) * 0.01)
                let due: Int = try #require(Lanes.pictureDue(cycle, at: now, reference: reference))
                let drawn: [Int] = Lanes.picturesDrawn(cycle, at: now, reference: reference)
                #expect(drawn == [due, due], "\(step): \(drawn) for \(due)")
                seen.insert(due)
            }
            #expect(seen.count == cycle.pictures)
        }
    }

    @Test("with every timer late, each change on its own: up to a frame late there is always a lane, at most three, and only the picture due or the one before it; at one and a half frames there is not")
    func late() throws {
        let fps = 10
        let tolerance: Double = DrawnFigureSequenceLanes.lagTolerance(fps: fps)
        let cases: [(name: String, lateness: Lateness, holds: Bool)] = [
            ("mixed, up to a frame", .mixed(tolerance), true),
            ("opening shutters a frame late", .opensLate(0.99 * tolerance), true),
            ("closing shutters a frame late", .closesLate(0.99 * tolerance), true),
            ("opening shutters one and a half frames late", .opensLate(1.5 * tolerance), false),
        ]
        for cycle in try [Self.minute(), Self.minute(seconds: 30), Self.bundled()] {
            let reference = DrawnFigureSequenceLanes.reference(for: Date(timeIntervalSince1970: 1_795_000_000.4))
            let pictures: [Int] = try #require(cycle.framePictures)
            for (name, lateness, holds) in cases {
                var faults = 0
                var most = 0
                // A whole minute and a second from half a second before a minute's start, every 7 ms (off the frames' edges).
                for step in 0..<Int(61 / 0.007) {
                    let now: Date = reference.addingTimeInterval(60 * 8 - 0.5 + 0.0003 + Double(step) * 0.007)
                    let frame: Int = DrawnFigureSequenceLanes.frameDue(fps: fps, seconds: cycle.seconds, at: now, reference: reference)
                    let allowed: Set<Int> = [pictures[frame], pictures[(frame + cycle.frames - 1) % cycle.frames]]
                    let drawn: [Int] = Self.drawn(cycle, at: now, reference: reference, lateness: lateness)
                    if drawn.isEmpty || !Set(drawn).isSubset(of: allowed) { faults += 1 }
                    most = max(most, drawn.count)
                }
                #expect((faults == 0) == holds, "\(name): \(faults) faults")
                if holds { #expect(most <= 3, "\(name): \(most) lanes drawing at once") }
            }
        }
    }

    @Test("a cycle the lanes cannot play is refused: a hold lane missing or doubled, two lanes of a layer overlapping, both layers cut at one frame, a relay lane missing or on the wrong values, a window longer than its shutter allows, the hold on another picture, too many lanes, not a whole period, a font that does not repeat every period, a window shutter of more than half the period")
    func refused() {
        let good = Self.minute()
        var cycles: [(String, DrawnFigureCycle)] = []
        cycles.append(("a hold lane missing", Self.minute(holds: Array(good.holds.dropFirst()))))
        cycles.append(("a hold lane doubled", Self.minute(holds: good.holds + [good.holds[0]])))
        var shifted = good.holds
        shifted[0] = DrawnFigureCycle.Hold(opens: 20, closes: 311, font: 0, value: 24)
        cycles.append(("two lanes of a layer overlapping", Self.minute(holds: shifted)))
        // Both layers cut at second 31: every frame still covered twice, but at that instant both layers change lane, and an
        // opening shutter a moment late would leave no lane at all.
        let meeting: [(Int, Int)] = [(20, 310), (310, 599), (21, 310), (310, 600)]
        cycles.append(("both layers cut at one frame", Self.minute(holds: meeting.map { .init(opens: $0.0, closes: $0.1, font: 0, value: 24) })))
        var long = good.holds
        long[0] = DrawnFigureCycle.Hold(opens: 20, closes: 320, font: 0, value: 24)
        long[1] = DrawnFigureCycle.Hold(opens: 320, closes: 599, font: 0, value: 24)
        cycles.append(("a window of 30 s under a 30 s shutter", Self.minute(holds: long)))
        var wrong = good.relays
        wrong[5] = DrawnFigureCycle.Relay(frame: 5, font: 0, value: 13)
        cycles.append(("a relay lane on the wrong values", Self.minute(relays: wrong)))
        cycles.append(("a relay lane missing", Self.minute(relays: good.relays.filter { $0.frame != 20 })))
        cycles.append(("the hold drawing another picture", Self.minute(holds: good.holds.map { .init(opens: $0.opens, closes: $0.closes, font: 0, value: 1) })))
        cycles.append(("not a whole period", Self.minute(score: Array(good.score.dropLast()) + [[579, 10]])))
        let many: [DrawnFigureCycle.Relay] = good.relays + (21..<101).map { DrawnFigureCycle.Relay(frame: $0, font: 0, value: 1) }
        cycles.append(("more than 100 lanes", Self.minute(relays: many)))
        cycles.append(("a font missing a value", Self.minute(values: [Array(good.values[0].dropLast())])))
        cycles.append(("a picture out of range", Self.minute(values: [good.values[0].map { $0 == 10 ? 11 : $0 }])))
        // Half a minute: its lanes open twice a minute, their timers then 30 values on, so the font must draw the same there.
        let half = Self.minute(seconds: 30)
        var drifting: [Int?] = half.values[0]
        drifting[33] = 5
        cycles.append(("a font that does not repeat every half minute", Self.minute(seconds: 30, values: [drifting])))
        // A window shutter of 16 s in half a minute: its two squares would meet again outside the window.
        cycles.append(("a window shutter of more than half the period", Self.minute(seconds: 30, windowSeconds: 16)))
        for (name, cycle) in cycles {
            #expect(!cycle.isUsable, "\(name)")
            #expect(cycle.startFrame(at: Date(timeIntervalSince1970: 1_795_534_201)) == nil, "\(name)")
        }
        #expect(good.isUsable && half.isUsable)
        #expect(DrawnFigureCycle.periods == [20, 30, 60])
    }

    // MARK: - The cold start

    @Test("a cycle's cold start draws the frame due as the lane that draws it as its own: a relay lane's value in the action, the hold's in the rest; its text is \"0:\" and the value")
    func startFrame() throws {
        for cycle in try [Self.minute(), Self.minute(seconds: 30), Self.bundled()] {
            let pictures: [Int] = try #require(cycle.framePictures)
            let reference = DrawnFigureSequenceLanes.reference(for: Date(timeIntervalSince1970: 1_795_534_201))
            for frame in 0..<cycle.frames {
                let date: Date = reference.addingTimeInterval(60 * 9 + (Double(frame) + 0.5) / Double(cycle.fps))
                let start = try #require(cycle.startFrame(at: date), "frame \(frame)")
                #expect(start.frame == frame)
                let address = try #require(cycle.address(ofFrame: frame))
                #expect(start.font == cycle.fonts[address.font] && start.value == address.value)
                #expect(cycle.picture(font: address.font, value: start.value) == pictures[frame], "frame \(frame)")
                #expect(start.text == "0:" + String(format: "%02d", start.value))
                // The two lanes open then both draw that picture.
                #expect(Lanes.picturesDrawn(cycle, at: date, reference: reference) == [pictures[frame], pictures[frame]])
            }
        }
        let fixture = Self.minute()
        #expect(fixture.address(ofFrame: 300)?.value == 24 && fixture.address(ofFrame: 3)?.value == 7)
        #expect(fixture.address(ofFrame: 13)?.value == 7 && fixture.address(ofFrame: 10)?.value == 21)
        #expect(DrawnFigureStartFrame(frame: 0, font: "f").text == DrawnFigureStartFrame.text)
        #expect(DrawnFigureStartFrame(frame: 0, font: "f", value: 7).text == "0:07")
    }

    // MARK: - The table

    @Test("a table's cycles read leniently: by age and action, an unknown age left out, a cycle that cannot be read left out and named; a table without them reads as before, version 2")
    func decoding() throws {
        let cycle: String = try Self.json(Self.minute())
        let walk: String = #"{"fps": 10, "seconds": 2, "lanes": 20, "frames": 20, "scale": 3, "widthPx": 116, "heightPx": 198, "pxPerUnit": 0.157192, "originPx": [52.6, 193.97], "fonts": [], "files": [], "pulseFont": "LRDrawnPulse2-Regular", "pulseFile": "LRDrawnPulse2-Regular.ttf"}"#
        let json: String = """
            {"format": "longroad-drawn-loops", "version": 2, "loops": {"walk": \(walk)},
             "cycles": {"child": {"idleTiredSeat": \(cycle), "idleStand": 3}, "teen": {"idleTiredSeat": \(cycle)}, "old": 4}}
            """
        let table = try DrawnFigureLoops.decode(Data(json.utf8))
        #expect(table.isReadable && table.version == 2)
        #expect(table.cycles?[.child]?[.idleTiredSeat] == Self.minute())
        #expect(table.cycles?[.child]?[.idleStand] == nil)
        #expect(table.unreadable == ["cycles.child.idleStand", "cycles.old"])
        #expect(table.cycle(DrawnFigurePack(.child, .idleTiredSeat)) == Self.minute())
        #expect(table.cyclePacks == [DrawnFigurePack(.child, .idleTiredSeat)])
        #expect(table.availability(cycle: DrawnFigurePack(.child, .idleTiredSeat)) { _ in true } == .ready)
        #expect(table.availability(cycle: DrawnFigurePack(.child, .idleTiredSeat)) { !$0.hasPrefix("LRDrawnWindow") } == .fontsMissing(1))
        #expect(table.availability(cycle: DrawnFigurePack(.middle, .idleTiredSeat)) { _ in true } == .notInTable)
        let plain = try DrawnFigureLoops.decode(Data(#"{"format": "longroad-drawn-loops", "version": 2, "loops": {}}"#.utf8))
        #expect(plain.cycles == nil && plain.cyclePacks.isEmpty)
        let unreadable = DrawnFigureLoops(version: 1, loops: [:], cycles: [.child: [.idleTiredSeat: Self.minute()]])
        #expect(unreadable.cycle(DrawnFigurePack(.child, .idleTiredSeat)) == nil)
        #expect(unreadable.availability(cycle: DrawnFigurePack(.child, .idleTiredSeat)) { _ in true } == .noTable)
    }

    @Test("a cycle's tile is placed as a clip's: its natural size at 3x, never stretched, and its origin from the table")
    func tile() throws {
        let cycle = Self.minute()
        #expect(cycle.naturalSize.width == 54 && cycle.naturalSize.height == 54)
        let fitted = cycle.size(fittingWidth: 27, height: 500)
        #expect(fitted.width == 27 && fitted.height == 27)
        #expect(cycle.size(fittingWidth: 500, height: 500).width == 54)
        let origin = try #require(cycle.origin)
        #expect(origin.x == 96.4 && origin.y == 146.7)
    }

    // MARK: - Which states play it

    @Test("the idle states play a cycle where the day's age has one: the child's tired idle seat when he sits tired, his seated loop as before when he sits fine (a yawn says tired); a fine cycle would play for the fine seat and, with no tired one, the tired seat; a tired cycle beats a tired pack, a tired pack a fine cycle; no fine state lists a tired action; every other state and age as before; a cycle picked in the beta Settings plays whatever the day")
    func plays() {
        let cycle = Self.minute()
        let ages = DrawnFigureAgesTests.ages(without: [])
        let without = DrawnFigureLoops(loops: [:], ages: ages)
        let table = DrawnFigureLoops(loops: [:], ages: ages, cycles: [.child: [.idleTiredSeat: cycle]])
        let tired = DrawnFigurePack(.child, .idleTiredSeat)
        #expect(DrawnFigurePlays.play(.seatedTired, age: .child, table: table) == DrawnFigurePlay(cycle: tired))
        #expect(DrawnFigurePlays.play(.seatedTired, age: .child, table: table)?.isCycle == true)
        // The fine seated child, and every other state: as without the cycle (his seated loop, today's choice).
        #expect(DrawnFigurePlays.play(.seated, age: .child, table: table) == nil)
        for state in DrawnFigurePlayState.allCases where state != .seatedTired {
            #expect(DrawnFigurePlays.play(state, age: .child, table: table) == DrawnFigurePlays.play(state, age: .child, table: without), "\(state)")
        }
        // The grown-up and the older man: their packs, as before.
        #expect(DrawnFigurePlays.play(.seated, age: .middle, table: table) == DrawnFigurePlay(DrawnFigurePack(.middle, .seat)))
        #expect(DrawnFigurePlays.play(.seatedTired, age: .old, table: table) == DrawnFigurePlay(DrawnFigurePack(.old, .seat)))
        // The lists: each idle state its cycles first, a tired one its tired cycle, its tired pack, the fine cycle, the fine pack;
        // no fine state lists a tired action.
        #expect(DrawnFigurePlays.table[.seated] == [.idleSeat, .seat])
        #expect(DrawnFigurePlays.table[.seatedTired] == [.idleTiredSeat, .tiredSeat, .idleSeat, .seat])
        #expect(DrawnFigurePlays.table[.standing] == [.idleStand, .stand])
        #expect(DrawnFigurePlays.table[.standingTired] == [.idleTiredStand, .tell, .idleStand, .stand])
        let tiredActions: Set<DrawnFigureAction> = [.idleTiredSeat, .idleTiredStand, .tiredSeat, .tell]
        for state in [DrawnFigurePlayState.seated, .standing, .walking, .running] {
            for age in FigureAgeLevel.allCases {
                #expect(tiredActions.isDisjoint(with: DrawnFigurePlays.actions(state, age: age)), "\(state) at \(age)")
            }
        }
        // A fine idle seat, when one is drawn: the fine seat plays it, and the tired seat too while it has no tired one.
        let fine = DrawnFigurePack(.child, .idleSeat)
        let fineOnly = DrawnFigureLoops(loops: [:], ages: ages, cycles: [.child: [.idleSeat: cycle]])
        #expect(DrawnFigurePlays.play(.seated, age: .child, table: fineOnly) == DrawnFigurePlay(cycle: fine))
        #expect(DrawnFigurePlays.play(.seatedTired, age: .child, table: fineOnly) == DrawnFigurePlay(cycle: fine))
        let both = DrawnFigureLoops(loops: [:], ages: ages, cycles: [.child: [.idleSeat: cycle, .idleTiredSeat: cycle]])
        #expect(DrawnFigurePlays.play(.seated, age: .child, table: both) == DrawnFigurePlay(cycle: fine))
        #expect(DrawnFigurePlays.play(.seatedTired, age: .child, table: both) == DrawnFigurePlay(cycle: tired))
        // A tired cycle beats a tired pack; a tired pack beats the fine cycle.
        var withTiredPack = ages
        withTiredPack[.child]?[.tiredSeat] = DrawnFigureAgesTests.loop(family: "LRDrawnChildTiredSeat")
        let packAndTired = DrawnFigureLoops(loops: [:], ages: withTiredPack, cycles: [.child: [.idleTiredSeat: cycle]])
        #expect(DrawnFigurePlays.play(.seatedTired, age: .child, table: packAndTired) == DrawnFigurePlay(cycle: tired))
        let packAndFine = DrawnFigureLoops(loops: [:], ages: withTiredPack, cycles: [.child: [.idleSeat: cycle]])
        #expect(DrawnFigurePlays.play(.seatedTired, age: .child, table: packAndFine) == DrawnFigurePlay(DrawnFigurePack(.child, .tiredSeat)))
        // Picked in Settings: the cycle whatever the day, so the phone can test it on any day; a cycle the table does not hold
        // leaves the day's choice.
        #expect(DrawnFigurePlays.play(.seated, age: .child, chosen: tired, table: table) == DrawnFigurePlay(cycle: tired))
        #expect(DrawnFigurePlays.play(.running, age: .old, chosen: tired, table: table) == DrawnFigurePlay(cycle: tired))
        let missing = DrawnFigurePack(.old, .idleSeat)
        #expect(DrawnFigurePlays.play(.seated, age: .old, chosen: missing, table: table) == DrawnFigurePlay(DrawnFigurePack(.old, .seat)))
        // The decision: the environment's still first, then the cycle; the bundle's answer last.
        typealias Motion = DrawnFigureMotion
        let play = DrawnFigurePlay(cycle: tired)
        #expect(Motion.decide(play: play, environment: .homeScreen) == .playCycle(tired))
        #expect(Motion.decide(play: DrawnFigurePlay(tired), environment: .homeScreen) == .playPack(tired))
        #expect(Motion.decide(play: play, environment: Motion.Environment(reduceMotion: true)) == .still(.reduceMotion))
        #expect(Motion.resolve(.playCycle(tired), cycleAvailability: .ready) == .playCycle(tired))
        #expect(Motion.resolve(.playCycle(tired), cycleAvailability: .noTable) == .still(.noTable))
        #expect(Motion.resolve(.playCycle(tired), cycleAvailability: .notInTable) == .still(.noCycle(tired)))
        #expect(Motion.resolve(.playCycle(tired), cycleAvailability: .fontsMissing(2)) == .still(.cycleFontsMissing(tired, count: 2)))
        #expect(Motion.resolve(.playPack(tired), cycleAvailability: .noTable) == .playPack(tired))
    }

    // MARK: - The bundled table

    @Test("the bundled table holds exactly the cycles of the bake's recipe, each usable at the child's scale, of a period of 20, 30 or 60 s with its shutters, its fonts beside it, no name a pack's; the tired seated child's composed from the moves table")
    func bundledCycles() throws {
        let folder: URL = Self.root.appendingPathComponent("Widget/DrawnFigure")
        let table = try DrawnFigureLoops.decode(Data(contentsOf: folder.appendingPathComponent("drawn-loops.json")))
        #expect(table.unreadable.isEmpty, "\(table.unreadable)")
        let url: URL = Self.root.appendingPathComponent("tools/widget-bake/drawn-cycles/cycles.json")
        let recipe = try #require((try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])?["cycles"] as? [String: Any])
        let held: Set<String> = Set((table.cycles ?? [:]).flatMap { age, actions in actions.keys.map { age.rawValue + "." + $0.rawValue } })
        #expect(held == Set(recipe.keys), "the table holds \(held.sorted()); the recipe lists \(recipe.keys.sorted())")
        #expect(Set(table.cyclePacks.map(\.rawValue)) == held, "a cycle the table holds is not usable")
        #expect(held.isDisjoint(with: Set(table.packs.map(\.rawValue))), "a cycle's name is a pack's")
        let walk = try #require(table.loop(.walk))
        for pack in table.cyclePacks {
            let cycle = try #require(table.cycle(pack))
            let period: Int = cycle.seconds
            #expect(cycle.fps == 10 && DrawnFigureCycle.periods.contains(period) && cycle.frames == 10 * period, "\(pack)")
            #expect(cycle.windowSeconds == period / 2, "\(pack)")
            #expect(cycle.scale == walk.scale && abs(cycle.pxPerUnit - walk.pxPerUnit) < 1e-9, "\(pack): not at the child's scale")
            #expect(cycle.widthPx <= cycle.heightPx, "\(pack): the shutters' square would not cover it")
            // The shutters of its period (tools/widget-bake/drawn_bake.py's `pulse_family` and `window_family`).
            let window: String = period == 60 ? "LRDrawnWindow30-Regular" : "LRDrawnWindow\(period / 2)Of\(period)-Regular"
            #expect(cycle.pulseFont == "LRDrawnPulse\(period)-Regular" && cycle.windowFont == window, "\(pack)")
            for file in cycle.files + [cycle.pulseFile, cycle.windowFile] {
                #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(file).path), "\(file)")
            }
            #expect(table.availability(cycle: pack) { _ in true } == .ready)
        }
        // The tired seated child's cycle: since the night of 2 to 3 December 2026 composed from the moves table (his
        // composition `child.seatedTired`), no longer a placeholder; every move it plays drawn and in that composition, and the
        // move played more than once stored once (fewer values than relay lanes). No fine cycle (a yawn says tired).
        let idle = try #require(table.cycle(DrawnFigurePack(.child, .idleTiredSeat)))
        #expect(table.cycle(DrawnFigurePack(.child, .idleSeat)) == nil)
        #expect(idle.placeholder == nil)
        let raw = try JSONSerialization.jsonObject(with: Data(contentsOf: folder.appendingPathComponent("drawn-loops.json")))
        let entry = try #require((((raw as? [String: Any])?["cycles"] as? [String: Any])?["child"] as? [String: Any])?["idleTiredSeat"] as? [String: Any])
        #expect(entry["moves"] as? String == "child.seatedTired")
        let plays = try #require(entry["plays"] as? [[String: Any]])
        let movesURL: URL = Self.root.appendingPathComponent("tools/drawn-moves/moves.json")
        let moves = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: movesURL)) as? [String: Any])
        let composed = (((moves["idles"] as? [String: Any])?["child.seatedTired"] as? [String: Any])?["moves"] as? [String: Any]) ?? [:]
        let drawn = (moves["moves"] as? [String: Any]) ?? [:]
        #expect(!plays.isEmpty)
        for play in plays {
            let name: String = (play["move"] as? String) ?? ""
            #expect(composed[name] != nil && drawn[name] != nil, "\(name) is not a drawn move of child.seatedTired")
        }
        if plays.count > 1 {
            #expect(Set(idle.relays.map { [$0.font, $0.value] }).count < idle.relays.count, "a move played twice is stored twice")
        }
    }

    // MARK: - Helpers

    private static let root: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// The bundled test cycle (`child.idleTiredSeat`).
    private static func bundled() throws -> DrawnFigureCycle {
        let url: URL = root.appendingPathComponent("Widget/DrawnFigure/drawn-loops.json")
        let table = try DrawnFigureLoops.decode(Data(contentsOf: url))
        return try #require(table.cycle(DrawnFigurePack(.child, .idleTiredSeat)))
    }

    /// The test cycle as tools/widget-bake/lanes.py's `cycle_plan` lays it out (its tests' `test_the_test_cycles_lanes` and
    /// `test_half_a_minute`), of `seconds` (60 or 30): ten pictures twice from frame 0, then picture 10 held from frame 20 to the
    /// period's end. Its relay lanes 0 to 20 each read the frame before and its own: lanes 0 to 10 on values 2f and 2f + 1 of
    /// one chain font, lanes 11 to 19 (the ten pictures again) on lanes 1 to 9's values, so the action played twice is stored
    /// once, and lane 20 (out of the action into the hold) on 23 and 24 after a gap; the font's 30 values repeat over the minute
    /// in half a minute. The hold's two layers: over a minute A over [20, 599) and B over [21, 600), cut at 31 s and at 16.6 s
    /// and 45.5 s; over half a minute A over [20, 299) and B over [21, 300), cut at 16 s and at 9.1 s and 23 s.
    static func minute(
        seconds: Int = 60, relays: [DrawnFigureCycle.Relay]? = nil, holds: [DrawnFigureCycle.Hold]? = nil,
        values: [[Int?]]? = nil, score: [[Int]]? = nil, windowSeconds: Int? = nil
    ) -> DrawnFigureCycle {
        var pattern: [Int?] = Array(repeating: nil, count: seconds)
        pattern[0] = 10
        for picture in 0..<10 {
            pattern[2 * picture + 1] = picture
            pattern[2 * picture + 2] = picture
        }
        pattern[21] = 0
        pattern[22] = 0
        pattern[23] = 9
        pattern[24] = 10
        pattern[25] = 10
        let chain: [Int?] = (0..<60).map { pattern[$0 % seconds] }
        let lanes: [DrawnFigureCycle.Relay] = (0...20).map { frame in
            let value: Int = frame == 20 ? 24 : frame == 10 ? 21 : 2 * (frame % 10) + 1
            return DrawnFigureCycle.Relay(frame: frame, font: 0, value: value)
        }
        let windows: [(opens: Int, closes: Int)] = seconds == 60
            ? [(20, 310), (310, 599), (21, 166), (166, 455), (455, 600)]
            : [(20, 160), (160, 299), (21, 91), (91, 230), (230, 300)]
        let font = "LRDrawnCycleChildIdleTiredSeat0-Regular"
        let pulse = "LRDrawnPulse\(seconds)-Regular"
        let window: String = seconds == 60 ? "LRDrawnWindow30-Regular" : "LRDrawnWindow\(seconds / 2)Of\(seconds)-Regular"
        return DrawnFigureCycle(
            fps: 10, seconds: seconds, frames: 10 * seconds, widthPx: 162, heightPx: 162, pxPerUnit: 0.157192,
            originPx: [96.4, 146.7], fonts: [font], files: [font + ".ttf"], values: values ?? [chain], pictures: 11,
            score: score ?? (0..<20).map { [1, $0 % 10] } + [[10 * seconds - 20, 10]],
            relays: relays ?? lanes,
            holds: holds ?? windows.map { DrawnFigureCycle.Hold(opens: $0.opens, closes: $0.closes, font: 0, value: 24) },
            pulseFont: pulse, pulseFile: pulse + ".ttf", windowFont: window, windowFile: window + ".ttf",
            windowSeconds: windowSeconds ?? seconds / 2
        )
    }

    /// `cycle` as the table's JSON writes it.
    private static func json(_ cycle: DrawnFigureCycle) throws -> String {
        let values: [[Any]] = cycle.values.map { font in font.map { $0.map { $0 as Any } ?? NSNull() } }
        let object: [String: Any] = [
            "fps": cycle.fps, "seconds": cycle.seconds, "frames": cycle.frames, "scale": cycle.scale, "widthPx": cycle.widthPx,
            "heightPx": cycle.heightPx, "pxPerUnit": cycle.pxPerUnit, "originPx": cycle.originPx, "fonts": cycle.fonts,
            "files": cycle.files, "values": values, "pictures": cycle.pictures, "score": cycle.score,
            "relays": cycle.relays.map { ["frame": $0.frame, "font": $0.font, "value": $0.value] },
            "holds": cycle.holds.map { ["opens": $0.opens, "closes": $0.closes, "font": $0.font, "value": $0.value] },
            "pulseFont": cycle.pulseFont, "pulseFile": cycle.pulseFile, "windowFont": cycle.windowFont,
            "windowFile": cycle.windowFile, "windowSeconds": cycle.windowSeconds,
        ]
        let data: Data = try JSONSerialization.data(withJSONObject: object)
        return String(decoding: data, as: UTF8.self)
    }

    /// Every picture the cycle's open lanes draw at `now` with every timer change late by `lateness`.
    private static func drawn(_ cycle: DrawnFigureCycle, at now: Date, reference: Date, lateness: Lateness) -> [Int] {
        var drawn: [Int] = []
        for (index, relay) in cycle.relays.enumerated() {
            let dates = Lanes.dates(relay, fps: cycle.fps, reference: reference)
            let opens: Int = lateness.value(at: now, countingFrom: dates.opens, lane: index, role: 1)
            let closes: Int = lateness.value(at: now, countingFrom: dates.closes, lane: index, role: 2)
            guard opens % cycle.seconds == 0, closes % cycle.seconds == 0 else { continue }
            let value: Int = lateness.value(at: now, countingFrom: dates.picture, lane: index, role: 0)
            if let picture = cycle.picture(font: relay.font, value: value) { drawn.append(picture) }
        }
        for (index, hold) in cycle.holds.enumerated() {
            let dates = Lanes.dates(hold, fps: cycle.fps, windowSeconds: cycle.windowSeconds, reference: reference)
            let lane: Int = cycle.relays.count + index
            let opens: Int = lateness.value(at: now, countingFrom: dates.opens, lane: lane, role: 1)
            let closes: Int = lateness.value(at: now, countingFrom: dates.closes, lane: lane, role: 2)
            guard opens % cycle.seconds < cycle.windowSeconds, closes % cycle.seconds < cycle.windowSeconds else { continue }
            if let picture = cycle.picture(font: hold.font, value: hold.value) { drawn.append(picture) }
        }
        return drawn
    }

    /// How late a timer's every change of value comes (as DrawnFigureLoopsTests' lateness): `mixed`, each change of each timer
    /// none, half the bound or nearly all of it, mixed by a hash; `opensLate` and `closesLate`, every shutter that opens (or
    /// closes) a lane late by the amount and every other timer on time.
    private enum Lateness {
        case mixed(Double)
        case opensLate(Double)
        case closesLate(Double)

        /// The lateness (seconds) of the change to value `k` of timer `role` (0 the picture, 1 the opening shutter, 2 the closing
        /// one) of lane `lane`.
        func of(lane: Int, role: Int, k: Int) -> Double {
            switch self {
            case .mixed(let bound):
                let key: Int = lane &* 7_919 &+ role &* 104_729 &+ k &* 1_299_709
                var h: UInt64 = UInt64(truncatingIfNeeded: key) &* 0x9E37_79B9_7F4A_7C15
                h ^= h >> 31
                let shares: [Double] = [0, 0.5, 0.99]
                return shares[Int(h % 3)] * bound
            case .opensLate(let lateness):
                return role == 1 ? lateness : 0
            case .closesLate(let lateness):
                return role == 2 ? lateness : 0
            }
        }

        /// The seconds value a timer of lane `lane` counting from `date` shows at `now`, each change to a value k coming late.
        func value(at now: Date, countingFrom date: Date, lane: Int, role: Int) -> Int {
            let elapsed: Double = now.timeIntervalSince(date)
            let k = Int(elapsed.rounded(.down))
            let shown: Int = elapsed - Double(k) < of(lane: lane, role: role, k: k) ? k - 1 : k
            return ((shown % 60) + 60) % 60
        }
    }
}
