import Foundation
import Testing
@testable import WidgetCore

/// The drawn-figure widget prototype's moving loops and sequences (18 November 2026, D-UI-21; the Internal and Beta builds only):
/// which drawing plays which clip, when the still is drawn instead, the relay lanes' timing (two lanes open at every moment, on
/// time and late; the loops on them too since 20 November 2026, the outside review's W-1), the lanes' reference, and the clips'
/// table in `Widget/DrawnFigure/` (read from the repository, as `DrawnFigurePrototypeTests` reads the drawings' table). Since 27
/// November 2026 it needs nothing but Foundation and WidgetCore's pure files, so it runs on Linux too
/// (tools/linux-check/Package.swift.linux); a scene's decision moved to `DrawnFigurePrototypeTests`.
@Suite("Drawn figure prototype: the loops, when they play, their lanes and their table")
struct DrawnFigureLoopsTests {

    @Test("every drawing has its own loop: walking the walk, standing the stand, the yawns, the seat and the knees theirs; each with its font family")
    func loopByDrawing() {
        let expected: [DrawnFigureDrawing: DrawnFigureLoopName] = [
            .walking: .walk, .standing: .stand, .standingYawn: .standYawn, .knees: .knees, .seated: .seated, .seatedYawn: .seatedYawn,
        ]
        for drawing in DrawnFigureDrawing.allCases {
            #expect(drawing.loop == expected[drawing], "\(drawing)")
        }
        #expect(Set(DrawnFigureDrawing.allCases.map(\.loop)) == Set(DrawnFigureLoopName.allCases), "a loop no drawing plays")
        let families: [DrawnFigureLoopName: String] = [
            .walk: "LRDrawnWalk", .stand: "LRDrawnStand", .standYawn: "LRDrawnStandYawn", .seated: "LRDrawnSeated",
            .seatedYawn: "LRDrawnSeatedYawn", .knees: "LRDrawnKnees",
        ]
        for name in DrawnFigureLoopName.allCases {
            #expect(Self.fontFamily(name) == families[name], "\(name)")
        }
    }

    /// The font family tools/widget-bake/drawn_bake.py gives a loop's frames: `LRDrawn` and the loop's name with its first letter
    /// in capitals (`LRDrawnWalk`, `LRDrawnStandYawn`); frame `n` is `<family><n>-Regular`. Here, not in WidgetCore: the prefix is
    /// a Release harness needle, and WidgetCore is built into Release.
    static func fontFamily(_ name: DrawnFigureLoopName) -> String {
        "LRDrawn" + name.rawValue.prefix(1).uppercased() + name.rawValue.dropFirst()
    }

    @Test("the clip plays in every Home Screen style (full colour, tinted and clear), small or medium, in StandBy, under Low Power and over a sketch (Roger, 20 November 2026: keep it moving); only the kill switch, Reduce Motion, Always-On and another family keep the still, asked before the drawing, the kill switch first")
    func stillOnlyWhereItMustBe() {
        typealias Environment = DrawnFigureMotion.Environment
        let playing: [Environment] = [
            .homeScreen, Environment(family: .systemMedium), Environment(rendering: .accented), Environment(rendering: .vibrant),
            Environment(family: .systemMedium, rendering: .accented), Environment(showsContainerBackground: false),
            Environment(lowPower: true), Environment(showsContainerBackground: false, lowPower: true),
        ]
        for environment in playing {
            for drawing in DrawnFigureDrawing.allCases {
                #expect(DrawnFigureMotion.decide(drawing: drawing, environment: environment) == .play(drawing.loop), "\(drawing) in \(environment)")
            }
        }
        let cases: [(Environment, DrawnFigureMotion.Still)] = [
            (Environment(switchedOff: true), .switchedOff),
            (Environment(reduceMotion: true, switchedOff: true), .switchedOff),
            (Environment(family: .other, luminanceReduced: true, switchedOff: true), .switchedOff),
            (Environment(reduceMotion: true), .reduceMotion),
            (Environment(luminanceReduced: true), .luminanceReduced),
            (Environment(family: .other), .family),
            (Environment(family: .other, rendering: .accented, reduceMotion: true), .reduceMotion),
            (Environment(family: .other, luminanceReduced: true), .luminanceReduced),
        ]
        for (environment, reason) in cases {
            for drawing in DrawnFigureDrawing.allCases {
                #expect(DrawnFigureMotion.decide(drawing: drawing, environment: environment) == .still(reason), "\(drawing) in \(environment)")
            }
        }
    }

    @Test("what the bundle holds decides last: a missing table, a clip not in it or fonts not registered keep the still and say why; a still stays a still; the widget asks about a sample of the fonts")
    func resolvedByTheBundle() {
        typealias Motion = DrawnFigureMotion
        for name in DrawnFigureLoopName.allCases {
            #expect(Motion.resolve(.play(name), availability: .ready) == .play(name))
            #expect(Motion.resolve(.play(name), availability: .noTable) == .still(.noTable))
            #expect(Motion.resolve(.play(name), availability: .notInTable) == .still(.noLoop(name)))
            #expect(Motion.resolve(.play(name), availability: .fontsMissing(3)) == .still(.fontsMissing(name, count: 3)))
        }
        for availability in [Motion.Availability.ready, .noTable, .notInTable, .fontsMissing(1)] {
            #expect(Motion.resolve(.still(.reduceMotion), availability: availability) == .still(.reduceMotion))
        }
        let walk = Self.loop()
        let table = DrawnFigureLoops(loops: ["walk": walk])
        #expect(table.availability(.walk) { _ in true } == .ready)
        #expect(table.availability(.walk) { $0 != "LRDrawnPulse2-Regular" && $0 != "LRDrawnWalk7-Regular" } == .fontsMissing(2))
        #expect(table.availability(.seated) { _ in true } == .notInTable)
        // The widget's sample (the review's W-5): the first, middle and last lane's font and the shutter, not all 21 names.
        #expect(walk.sampledFontNames == ["LRDrawnWalk0-Regular", "LRDrawnWalk10-Regular", "LRDrawnWalk19-Regular", "LRDrawnPulse2-Regular"])
        #expect(table.availability(.walk, sampled: true) { $0 != "LRDrawnWalk7-Regular" } == .ready)
        #expect(table.availability(.walk, sampled: true) { $0 != "LRDrawnWalk19-Regular" } == .fontsMissing(1))
        #expect(table.availability(.walk, sampled: true) { _ in false } == .fontsMissing(4))
        let unreadable = DrawnFigureLoops(version: 1, loops: ["walk": walk])
        #expect(unreadable.availability(.walk) { _ in true } == .noTable)
    }

    @Test("every lane counts from the start of the entry's day (UTC) less a minute: every date past, every entry of the day the same timers, across the hour (the review's W-20 and W-22)")
    func reference() {
        typealias Lanes = DrawnFigureSequenceLanes
        let entry = Date(timeIntervalSince1970: 1_795_000_000.4)
        let reference = Lanes.reference(for: entry)
        #expect(reference.timeIntervalSince1970.truncatingRemainder(dividingBy: 60) == 0)
        #expect((reference.timeIntervalSince1970 + 60).truncatingRemainder(dividingBy: 86_400) == 0)
        #expect(entry.timeIntervalSince(reference) >= 60 && entry.timeIntervalSince(reference) < 86_460)
        // Two minutes either side of an hour's start in the same day: the same reference, so the frame due runs on unbroken.
        let hour: Double = (entry.timeIntervalSince1970 / 3_600).rounded(.down) * 3_600 + 3_600
        let before = Date(timeIntervalSince1970: hour - 120)
        let after = Date(timeIntervalSince1970: hour + 120)
        if (before.timeIntervalSince1970 / 86_400).rounded(.down) == (after.timeIntervalSince1970 / 86_400).rounded(.down) {
            #expect(Lanes.reference(for: before) == Lanes.reference(for: after), "an hour's start moved the timers")
            let fps: Int = Lanes.framesPerSecond
            let seconds: Int = 10
            var last: Int?
            for step in 0..<(5 * fps) {
                let now = Date(timeIntervalSince1970: hour - 2.5 + (Double(step) + 0.5) / Double(fps))
                let due: Int = Lanes.frameDue(fps: fps, seconds: seconds, at: now, reference: Lanes.reference(for: before))
                if let last { #expect(due == (last + 1) % (fps * seconds), "step \(step): \(last) then \(due)") }
                last = due
            }
        }
        // The next day's first entry has the next day's reference: a whole number of days later, the same phase.
        let tomorrow = Lanes.reference(for: entry.addingTimeInterval(86_400))
        #expect(tomorrow.timeIntervalSince(reference) == 86_400)
    }

    @Test("the bundled table: version 2, a usable relay loop for every drawing (the walk first of all): its drawn second twice at 10 fps on 20 lanes of fonts named after it and the pulse of period two, each file beside it, the origin inside a tile no wider than high; no entry left unread")
    func bundledTable() throws {
        let folder: URL = Self.root.appendingPathComponent("Widget/DrawnFigure")
        let data = try Data(contentsOf: folder.appendingPathComponent("drawn-loops.json"))
        let table = try DrawnFigureLoops.decode(data)
        #expect(table.isReadable && table.version == 2)
        #expect(table.unreadable.isEmpty, "\(table.unreadable)")
        // The exclusive lanes' fields are gone with them (20 November 2026).
        let raw = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(raw["blinkFont"] == nil && raw["blinkFile"] == nil && raw["fps"] == nil && raw["lanes"] == nil)
        _ = try #require(table.loop(.walk), "no usable walk loop")
        #expect(Set(table.loops.keys) == Set(DrawnFigureLoopName.allCases.map(\.rawValue)), "\(table.loops.keys.sorted())")
        for name in DrawnFigureLoopName.allCases {
            let loop = try #require(table.loop(name), "no usable \(name) loop")
            let lanes: Int = DrawnFigureSequenceLanes.framesPerSecond * DrawnFigureSequenceLanes.loopSeconds
            #expect(loop.fps == DrawnFigureSequenceLanes.framesPerSecond && loop.seconds == DrawnFigureSequenceLanes.loopSeconds, "\(name)")
            #expect(loop.lanes == lanes && loop.frames == lanes, "\(name)")
            #expect(loop.fonts == (0..<lanes).map { "\(Self.fontFamily(name))\($0)-Regular" }, "\(name)")
            #expect(loop.files == loop.fonts.map { $0 + ".ttf" }, "\(name)")
            #expect(loop.pulseFont == "LRDrawnPulse2-Regular" && loop.pulseFile == "LRDrawnPulse2-Regular.ttf", "\(name)")
            #expect(loop.standIn == nil, "\(name) is a stand-in")
            #expect(loop.widthPx <= loop.heightPx, "\(name): \(loop.widthPx) x \(loop.heightPx): the pulse's square would not cover it")
            let origin = try #require(loop.origin)
            #expect(origin.x > 0 && origin.x < Double(loop.widthPx) && origin.y > 0 && origin.y < Double(loop.heightPx), "\(name): \(origin)")
            // Baked at 3x (Roger, 18 November 2026: the 2x loops were blurry on his 3x phone): the still's scale in the widget, 170 x
            // 0.30 x 1.2 pt over 1168 figure units, three times.
            #expect(loop.scale == DrawnFigureTile.bakedScale, "\(name): \(loop.scale)x")
            #expect(abs(loop.pxPerUnit - 3 * 170 * 0.30 * 1.2 / 1168) < 1e-5, "\(name): \(loop.pxPerUnit)")
            // At the still's scale on the 170 pt reference the tile is its natural size: one tile pixel on one device pixel at 3x.
            let placedHeight: Double = Double(loop.heightPx) / loop.pxPerUnit * Self.referencePointsPerUnit
            #expect(abs(placedHeight - loop.naturalSize.height) < 1e-3, "\(name)")
            let placedWidth: Double = Double(loop.widthPx) / loop.pxPerUnit * Self.referencePointsPerUnit
            #expect(abs(DrawnFigureTile.devicePixelsPerTilePixel(points: placedWidth, pixels: loop.widthPx, displayScale: 3) - 1) < 1e-4, "\(name)")
            for file in loop.files + [loop.pulseFile ?? ""] {
                #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(file).path), "\(file)")
            }
            #expect(table.fontNames(name) == loop.fonts + [loop.shutterFont])
            #expect(table.availability(name) { _ in true } == .ready)
        }
    }

    @Test("the bundled table: every loop, sequence, probe, pack and cycle carries a usable landing (3 December 2026: the ground levelled under the figure on a slope), the flat part as wide as the figure's contacts and the blend 100 px of the frames")
    func bundledLandings() throws {
        let folder: URL = Self.root.appendingPathComponent("Widget/DrawnFigure")
        let table = try DrawnFigureLoops.decode(Data(contentsOf: folder.appendingPathComponent("drawn-loops.json")))
        var clips: [(String, DrawnFigureLanding?)] = []
        clips += table.loops.map { ("loops.\($0.key)", $0.value.landing) }
        clips += (table.sequences ?? [:]).map { ("sequences.\($0.key)", $0.value.landing) }
        clips += (table.probes ?? [:]).map { ("probes.\($0.key)", $0.value.landing) }
        for (age, actions) in table.ages ?? [:] {
            clips += actions.map { ("ages.\(age.rawValue).\($0.key.rawValue)", $0.value.landing) }
        }
        for (age, actions) in table.cycles ?? [:] {
            clips += actions.map { ("cycles.\(age.rawValue).\($0.key.rawValue)", $0.value.landing) }
        }
        #expect(clips.count >= 18, "\(clips.count) clips")
        for (name, landing) in clips {
            let found = try #require(landing, "\(name) has no landing")
            #expect(found.isUsable, "\(name): \(found)")
            #expect(abs(found.blend - 100 / 0.48) < 0.01, "\(name): blend \(found.blend)")
            #expect(found.behind + found.ahead > 100 && found.behind + found.ahead < 1200, "\(name): \(found)")
        }
        // The cycle covers every source it plays: the tired seated child's minute, his seat and his seated yawn.
        let cycle = try #require(table.cycles?[.child]?[DrawnFigureAction(rawValue: "idleTiredSeat")]?.landing)
        let seat = try #require(table.loops["seated"]?.landing)
        let yawn = try #require(table.loops["seatedYawn"]?.landing)
        #expect(cycle.behind >= max(seat.behind, yawn.behind) - 1 && cycle.ahead >= max(seat.ahead, yawn.ahead) - 1, "\(cycle)")
        #expect(DrawnFigureLanding(behind: 1, ahead: 1, blend: 0).isUsable == false)
        #expect(DrawnFigureLanding(behind: -1, ahead: 1, blend: 200).isUsable == false)
    }

    @Test("a tile's device pixels per tile pixel (one is pixel for pixel), and its corner on the pixel grid")
    func tileOnScreen() {
        typealias Tile = DrawnFigureTile
        #expect(Tile.bakedScale == 3)
        // The 3x walk loop (116 px wide): 38.7 pt, pixel for pixel on a 3x screen, scaled down on a 2x one.
        #expect(abs(Tile.devicePixelsPerTilePixel(points: 116.0 / 3, pixels: 116, displayScale: 3) - 1) < 1e-12)
        #expect(Tile.devicePixelsPerTilePixel(points: 116.0 / 3, pixels: 116, displayScale: 2) < 1)
        // What Roger saw (TestFlight 1962.2): the motion test stretched the 2x walk (134 px) to 0.7 of a 170 pt widget, 2.7 device
        // pixels a tile pixel.
        let stretched: Double = Tile.devicePixelsPerTilePixel(points: 0.7 * 170, pixels: 134, displayScale: 3)
        #expect(stretched > 2.6 && stretched < 2.7, "\(stretched)")
        #expect(Tile.devicePixelsPerTilePixel(points: 66, pixels: 0, displayScale: 3) == 0)
        // On the pixel grid: the nearest whole device pixel.
        #expect(abs(Tile.snapped(51.5, displayScale: 3) * 3 - 155) < 1e-9)
        #expect(Tile.snapped(52, displayScale: 3) == 52)
        #expect(Tile.snapped(10.2, displayScale: 2) == 10)
        #expect(Tile.snapped(10.3, displayScale: 2) == 10.5)
        #expect(Tile.snapped(10.3, displayScale: 0) == 10.3)
        let loop = Self.loop()
        #expect(loop.scale == 3)
        #expect(loop.naturalSize.width == Double(loop.widthPx) / 3 && loop.naturalSize.height == Double(loop.heightPx) / 3)
        let roomy = loop.size(fittingWidth: 500, height: 500)
        #expect(roomy.width == loop.naturalSize.width && roomy.height == loop.naturalSize.height)
    }

    @Test("a table that cannot be played is refused (another format, a later version, version 1's exclusive lanes); an entry that cannot be read is left out and named, and the others play (the review's W-18)")
    func unusable() throws {
        let good = Self.loop()
        #expect(good.isUsable)
        let tables: [DrawnFigureLoops] = [
            DrawnFigureLoops(format: "other", loops: ["walk": good]),
            DrawnFigureLoops(version: DrawnFigureLoops.version + 1, loops: ["walk": good]),
            DrawnFigureLoops(version: 1, loops: ["walk": good]),
        ]
        for table in tables {
            #expect(!table.isReadable)
            #expect(table.loop(.walk) == nil)
            #expect(table.fontNames(.walk).isEmpty)
        }
        // A file with a good walk, a stand that is not a clip and a seat missing its fonts, and a sequence that is a number.
        let walk: String = try Self.json(good)
        let json: String = """
            {"format": "longroad-drawn-loops", "version": 2, "loops": {"walk": \(walk), "stand": {"edgePx": 198},
            "seated": {"fps": 10, "seconds": 2}}, "sequences": {"tiredYawn": 3}}
            """
        let table = try DrawnFigureLoops.decode(Data(json.utf8))
        #expect(table.isReadable)
        #expect(table.loop(.walk) == good)
        #expect(table.loop(.stand) == nil && table.loop(.seated) == nil)
        #expect(table.unreadable == ["loops.seated", "loops.stand", "sequences.tiredYawn"])
        #expect(table.sequences?.isEmpty == true)
        // A file that is not a table at all still fails.
        #expect(throws: (any Error).self) { try DrawnFigureLoops.decode(Data("{\"loops\": {}}".utf8)) }
        // Version 1's table (the exclusive lanes' loops): every loop unreadable, and the table refused.
        let old: String = """
            {"format": "longroad-drawn-loops", "version": 1, "fps": 30, "lanes": 60, "blinkFont": "LRDrawnBlink-Regular",
            "blinkFile": "LRDrawnBlink-Regular.ttf", "loops": {"walk": {"edgePx": 198, "frames": 30, "fonts": [], "files": []}}}
            """
        let oldTable = try DrawnFigureLoops.decode(Data(old.utf8))
        #expect(!oldTable.isReadable && oldTable.unreadable == ["loops.walk"])
    }

    // MARK: - Sequences (19 November 2026)

    @Test("the fine walk and stand play sequence A, the tired yawns sequence B, the seat and the knees their loops; a sequence the bundle cannot play leaves the loop; the motion test plays A, else the walk")
    func sequenceByDrawing() {
        typealias Motion = DrawnFigureMotion
        let expected: [DrawnFigureDrawing: DrawnFigureSequenceName?] = [
            .walking: .walkStopStretch, .standing: .walkStopStretch, .standingYawn: .tiredYawn, .seatedYawn: .tiredYawn,
            .seated: nil, .knees: nil,
        ]
        for drawing in DrawnFigureDrawing.allCases {
            #expect(drawing.sequence == expected[drawing] ?? nil, "\(drawing)")
            let wanted = Motion.decide(drawing: drawing, environment: .homeScreen)
            let ready = Motion.resolve(wanted, drawing: drawing, sequence: .ready, loop: .ready)
            if let sequence = drawing.sequence {
                #expect(ready == .playSequence(sequence), "\(drawing)")
            } else {
                #expect(ready == .play(drawing.loop), "\(drawing)")
            }
            // A sequence that cannot play: the loop, or the loop's own reason.
            for missing in [Motion.Availability.noTable, .notInTable, .fontsMissing(2)] {
                #expect(Motion.resolve(wanted, drawing: drawing, sequence: missing, loop: .ready) == .play(drawing.loop))
                #expect(Motion.resolve(wanted, drawing: drawing, sequence: missing, loop: .fontsMissing(1))
                    == .still(.fontsMissing(drawing.loop, count: 1)))
            }
            // The environment still decides first.
            let still = Motion.decide(drawing: drawing, environment: Motion.Environment(reduceMotion: true))
            #expect(Motion.resolve(still, drawing: drawing, sequence: .ready, loop: .ready) == .still(.reduceMotion))
        }
        // The motion test: A, else the walk, through StandBy, Always-On and every rendering mode; Reduce Motion and the kill switch
        // stop it (the review's W-12).
        let home = Motion.Environment.homeScreen
        #expect(Motion.motionTest(environment: home, sequence: .ready, loop: .ready) == .playSequence(.walkStopStretch))
        #expect(Motion.motionTest(environment: home, sequence: .notInTable, loop: .ready) == .play(.walk))
        #expect(Motion.motionTest(environment: home, sequence: .fontsMissing(3), loop: .noTable) == .still(.noTable))
        let through = Motion.Environment(rendering: .vibrant, luminanceReduced: true, showsContainerBackground: false, lowPower: true)
        #expect(Motion.motionTest(environment: through, sequence: .ready, loop: .ready) == .playSequence(.walkStopStretch))
        #expect(Motion.motionTest(environment: Motion.Environment(reduceMotion: true), sequence: .ready, loop: .ready) == .still(.reduceMotion))
        #expect(Motion.motionTest(environment: Motion.Environment(switchedOff: true), sequence: .ready, loop: .ready) == .still(.switchedOff))
    }

    @Test("the motion test's first seconds (26 November 2026): an entry that starts still draws the still wherever the test would move, StandBy, Always-On and every rendering mode included, and the kill switch and Reduce Motion keep their own reason; its tile comes from the table alone, A's, else the walk's, else none")
    func motionTestFirstSeconds() throws {
        typealias Motion = DrawnFigureMotion
        let through = Motion.Environment(rendering: .vibrant, luminanceReduced: true, showsContainerBackground: false, lowPower: true)
        for environment in [Motion.Environment.homeScreen, through, Motion.Environment(family: .systemMedium)] {
            #expect(Motion.motionTestStartsStill(true, environment: environment), "\(environment)")
            #expect(!Motion.motionTestStartsStill(false, environment: environment), "\(environment)")
        }
        #expect(!Motion.motionTestStartsStill(true, environment: Motion.Environment(reduceMotion: true)))
        #expect(!Motion.motionTestStartsStill(true, environment: Motion.Environment(switchedOff: true)))

        // The tile: sequence A where the table has it, the walk loop otherwise, nothing from a table that cannot be played.
        let sequence: DrawnFigureLoops.Clip = Self.sequence()
        let walk: DrawnFigureLoops.Clip = Self.loop()
        #expect(DrawnFigureLoops(loops: ["walk": walk], sequences: ["walkStopStretch": sequence]).motionTestTile == sequence)
        #expect(DrawnFigureLoops(loops: ["walk": walk], sequences: [:]).motionTestTile == walk)
        #expect(DrawnFigureLoops(loops: ["walk": walk]).motionTestTile == walk)
        #expect(DrawnFigureLoops(loops: [:]).motionTestTile == nil)
        #expect(DrawnFigureLoops(version: 1, loops: ["walk": walk], sequences: ["walkStopStretch": sequence]).motionTestTile == nil)
        // The bundled table gives sequence A's tile, placed (an origin inside it) as the moving clip will be.
        let url: URL = Self.root.appendingPathComponent("Widget/DrawnFigure/drawn-loops.json")
        let bundled: DrawnFigureLoops = try DrawnFigureLoops.decode(Data(contentsOf: url))
        let tile: DrawnFigureLoops.Clip = try #require(bundled.motionTestTile)
        #expect(tile == bundled.sequence(.walkStopStretch))
        let origin = try #require(tile.origin)
        #expect(origin.x >= 0 && origin.x <= Double(tile.widthPx) && origin.y >= 0 && origin.y <= Double(tile.heightPx))
    }

    @Test("a clip's relay lanes (the sequences' 10 and 6 s, a loop's 2): one a frame, exactly two open at every moment, both drawing the frame due (F t mod F L), over two whole clips and across the seconds field's wrap at 60; every date is past")
    func sequenceLanes() {
        typealias Lanes = DrawnFigureSequenceLanes
        let entry = Date(timeIntervalSince1970: 1_795_000_000.4)
        let reference = Lanes.reference(for: entry)
        let fps = Lanes.framesPerSecond
        #expect(fps == 10)
        #expect(abs(Lanes.lagTolerance(fps: fps) - 0.1) < 1e-12)
        #expect(Lanes.loopSeconds == 2)
        for seconds in [10, 6, Lanes.loopSeconds] {
            let lanes: Int = fps * seconds
            #expect(Lanes.isPlayable(fps: fps, seconds: seconds))
            for lane in 0..<lanes {
                let dates = Lanes.dates(lane: lane, fps: fps, reference: reference)
                for date in [dates.picture, dates.opens, dates.closes] {
                    #expect(date < entry, "lane \(lane): a timer counting down")
                }
            }
            // A quarter and three quarters into every frame over two whole sequences from 55 s after a whole minute past R, so
            // the 60 s wrap is crossed.
            let start: Double = 60 * 7 + 55
            var shown: [Int] = []
            for step in 0..<(2 * seconds * fps) {
                for quarter in [0.25, 0.75] {
                    let now = reference.addingTimeInterval(start + (Double(step) + quarter) / Double(fps))
                    let due: Int = Lanes.frameDue(fps: fps, seconds: seconds, at: now, reference: reference)
                    let open: [Int] = (0..<lanes).filter { Lanes.isOpen(lane: $0, fps: fps, seconds: seconds, at: now, reference: reference) }
                    #expect(open.count == 2, "\(seconds) s, step \(step): lanes \(open)")
                    let drawn: [Int] = open.compactMap {
                        Lanes.frameDrawn(lane: $0, fps: fps, seconds: seconds, at: now, reference: reference)
                    }
                    #expect(drawn == [due, due], "\(seconds) s, step \(step): \(drawn) for \(due)")
                    if quarter == 0.25, let first = drawn.first { shown.append(first) }
                }
            }
            // Every frame, in order, each once a sequence.
            let first = shown[0]
            #expect(shown == (0..<shown.count).map { (first + $0) % lanes }, "\(seconds) s")
        }
        // At most 100 lanes since 20 November 2026 (sequence A's, the most a phone has drawn; the review's W-7).
        #expect(Lanes.maxLanes == 100)
        for (fps, seconds) in [(10, 7), (10, 1), (2, 10), (12, 12), (0, 10), (10, 0), (12, 10), (10, 12)] {
            #expect(!Lanes.isPlayable(fps: fps, seconds: seconds), "\(fps) fps, \(seconds) s")
        }
        #expect(Lanes.isPlayable(fps: 12, seconds: 6) && Lanes.isPlayable(fps: 10, seconds: 2) && Lanes.isPlayable(fps: 10, seconds: 10))
        #expect([59, 0, 1, 9, 10, 29, 30, 5].map { Lanes.picture(forSecondsValue: $0, seconds: 10) } == [0, 1, nil, 0, 1, 0, 1, nil])
        #expect(Lanes.frames(lane: 0, fps: 10, seconds: 10) == [99, 0])
        #expect(Lanes.frames(lane: 5, fps: 10, seconds: 6) == [4, 5])
    }

    @Test("a clip's relay lanes with every timer late, each change on its own: up to a frame late there is always a lane, at most three, and only the frame due or the one before it shows; at one and a half frames there is not")
    func sequenceLanesLate() {
        typealias Lanes = DrawnFigureSequenceLanes
        let reference = Lanes.reference(for: Date(timeIntervalSince1970: 1_795_000_000.4))
        let fps = Lanes.framesPerSecond
        let tolerance: Double = Lanes.lagTolerance(fps: fps)
        let cases: [(name: String, lateness: Lateness, holds: Bool)] = [
            ("mixed, up to a frame", .mixed(tolerance), true),
            ("opening shutters a frame late", .opensLate(0.99 * tolerance), true),
            ("opening shutters one and a half frames late", .opensLate(1.5 * tolerance), false),
        ]
        for seconds in [10, 6, Lanes.loopSeconds] {
            let lanes: Int = fps * seconds
            for (name, lateness, holds) in cases {
                var faults = 0
                var most = 0
                // From a second before a sequence's start to past a minute's wrap, every 7 ms (off the frames' edges).
                let start: Double = 60 * 8 - Double(seconds) - 1 + 0.0003
                for step in 0..<Int((Double(seconds) + 2) / 0.007) {
                    let now: Date = reference.addingTimeInterval(start + Double(step) * 0.007)
                    let due: Int = Lanes.frameDue(fps: fps, seconds: seconds, at: now, reference: reference)
                    var drawn: [Int] = []
                    for lane in 0..<lanes {
                        let dates = Lanes.dates(lane: lane, fps: fps, reference: reference)
                        let opens: Int = lateness.value(at: now, countingFrom: dates.opens, lane: lane, role: 1)
                        let closes: Int = lateness.value(at: now, countingFrom: dates.closes, lane: lane, role: 2)
                        guard opens % seconds == 0, closes % seconds == 0 else { continue }
                        let value: Int = lateness.value(at: now, countingFrom: dates.picture, lane: lane, role: 0)
                        if let picture = Lanes.picture(forSecondsValue: value, seconds: seconds) {
                            drawn.append(Lanes.frames(lane: lane, fps: fps, seconds: seconds)[picture])
                        }
                    }
                    let allowed: Set<Int> = [due, (due + lanes - 1) % lanes]
                    if drawn.isEmpty || !Set(drawn).isSubset(of: allowed) { faults += 1 }
                    most = max(most, drawn.count)
                }
                #expect((faults == 0) == holds, "\(seconds) s, \(name): \(faults) faults")
                if holds { #expect(most <= 3, "\(seconds) s, \(name): \(most) lanes drawing at once") }
            }
        }
    }

    /// How late a timer's every change of value comes (the late lanes test): `mixed`, each change of each timer none, half the
    /// bound or nearly all of it, mixed by a hash; `opensLate`, every shutter that opens a lane late by the amount and every other
    /// timer on time (the most a moment can go without a lane).
    private enum Lateness {
        case mixed(Double)
        case opensLate(Double)

        /// The lateness (seconds) of the change to value `k` of timer `role` (0 the picture, 1 the opening shutter, 2 the
        /// closing one) of lane `lane`.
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

    @Test("the bundled sequences: A (walk, stop, stretch: 10 s) and B (tired yawn: 6 s), both drawn, at 10 fps on one relay lane a frame, one font a lane named after the sequence and a pulse shutter of the sequence's period, each file beside them, a tall tile at 3x placed pixel for pixel on the 170 pt reference")
    func bundledSequences() throws {
        let folder: URL = Self.root.appendingPathComponent("Widget/DrawnFigure")
        let table = try DrawnFigureLoops.decode(Data(contentsOf: folder.appendingPathComponent("drawn-loops.json")))
        let shape: [DrawnFigureSequenceName: Int] = [.walkStopStretch: 10, .tiredYawn: 6]
        for name in DrawnFigureSequenceName.allCases {
            let sequence = try #require(table.sequence(name), "no usable \(name) sequence")
            let seconds: Int = try #require(shape[name])
            #expect(sequence.seconds == seconds && sequence.fps == DrawnFigureSequenceLanes.framesPerSecond, "\(name)")
            #expect(sequence.lanes == sequence.fps * seconds && sequence.frames == sequence.lanes, "\(name)")
            let family: String = "LRDrawn" + name.rawValue.prefix(1).uppercased() + name.rawValue.dropFirst()
            #expect(sequence.fonts == (0..<sequence.lanes).map { "\(family)\($0)-Regular" }, "\(name)")
            #expect(sequence.files == sequence.fonts.map { $0 + ".ttf" }, "\(name)")
            #expect(sequence.pulseFont == "LRDrawnPulse\(seconds)-Regular" && sequence.pulseFile == "LRDrawnPulse\(seconds)-Regular.ttf")
            #expect(sequence.standIn == nil, "\(name) is a stand-in")
            #expect(sequence.heightPx > sequence.widthPx, "\(name): a tall figure, a tall tile")
            #expect(sequence.scale == DrawnFigureTile.bakedScale)
            #expect(abs(sequence.pxPerUnit - 3 * 170 * 0.30 * 1.2 / 1168) < 1e-5, "\(name)")
            let origin = try #require(sequence.origin)
            #expect(origin.x > 0 && origin.x < Double(sequence.widthPx) && origin.y > 0 && origin.y < Double(sequence.heightPx))
            // At the still's scale on the 170 pt reference the tile is its natural size: one tile pixel on one device pixel at 3x.
            let placedHeight: Double = Double(sequence.heightPx) / sequence.pxPerUnit * Self.referencePointsPerUnit
            #expect(abs(placedHeight - sequence.naturalSize.height) < 1e-3, "\(name)")
            for file in sequence.files + [sequence.pulseFile ?? ""] {
                #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(file).path), "\(file)")
            }
            #expect(table.fontNames(name) == sequence.fonts + [sequence.shutterFont])
            #expect(table.availability(name) { _ in true } == .ready)
            #expect(table.availability(name) { $0 != sequence.shutterFont } == .fontsMissing(1))
            #expect(table.availability(name) { $0 != "LRDrawnPulse2-Regular" } == .ready, "a sequence does not draw the loops' pulse")
        }
        // Both drawn (tools/widget-bake/drawn-sequences), neither cut together from the loops.
        #expect(table.sequence(.walkStopStretch)?.assembledFromLoops == nil)
        #expect(table.sequence(.tiredYawn)?.assembledFromLoops == nil)
    }

    @Test("a sequence is drawn at most at its natural size, smaller by one factor both ways where less is free; one that cannot be played, or one baked before the relay lanes, is refused")
    func sequenceSizeAndUsable() {
        let good = Self.sequence()
        #expect(good.isUsable)
        #expect(good.naturalSize.width == 44 && abs(good.naturalSize.height - 244.0 / 3) < 1e-9)
        let roomy = good.size(fittingWidth: 400, height: 400)
        #expect(roomy.width == good.naturalSize.width && roomy.height == good.naturalSize.height)
        let tight = good.size(fittingWidth: 400, height: good.naturalSize.height / 2)
        #expect(abs(tight.width - 22) < 1e-9 && abs(tight.height - good.naturalSize.height / 2) < 1e-9)
        let none = good.size(fittingWidth: 0, height: 100)
        #expect(none.width == 0 && none.height == 0)
        let fonts: [String] = good.fonts
        let files: [String] = good.files
        let twoSeconds: [String] = Array(fonts.prefix(24))
        let pulse: String = "LRDrawnPulse10-Regular"
        let bad: [DrawnFigureLoops.Clip] = [
            .init(fps: 10, seconds: 7, lanes: 70, frames: 70, widthPx: 132, heightPx: 244, pxPerUnit: 0.157, originPx: [50, 230], fonts: Array(fonts.prefix(70)), files: Array(files.prefix(70)), pulseFont: pulse, pulseFile: pulse + ".ttf"),
            .init(fps: 10, seconds: 10, lanes: 100, frames: 99, widthPx: 132, heightPx: 244, pxPerUnit: 0.157, originPx: [50, 230], fonts: fonts, files: files, pulseFont: pulse, pulseFile: pulse + ".ttf"),
            // The plan before the relay lanes: 2F lanes for F L frames, the blink for a shutter.
            .init(fps: 12, seconds: 10, lanes: 24, frames: 120, widthPx: 132, heightPx: 244, pxPerUnit: 0.157, originPx: [50, 230], fonts: twoSeconds, files: twoSeconds.map { $0 + ".ttf" }, pulseFont: nil, pulseFile: nil),
            .init(fps: 10, seconds: 10, lanes: 100, frames: 100, widthPx: 132, heightPx: 244, pxPerUnit: 0.157, originPx: [50, 230], fonts: fonts, files: files, pulseFont: nil, pulseFile: nil),
            .init(fps: 10, seconds: 10, lanes: 100, frames: 100, widthPx: 132, heightPx: 244, pxPerUnit: 0.157, originPx: [50, 230], fonts: fonts, files: files, pulseFont: "", pulseFile: pulse + ".ttf"),
            .init(fps: 10, seconds: 10, lanes: 100, frames: 100, widthPx: 0, heightPx: 244, pxPerUnit: 0.157, originPx: [50, 230], fonts: fonts, files: files, pulseFont: pulse, pulseFile: pulse + ".ttf"),
            .init(fps: 10, seconds: 10, lanes: 100, frames: 100, widthPx: 132, heightPx: 244, pxPerUnit: .nan, originPx: [50, 230], fonts: fonts, files: files, pulseFont: pulse, pulseFile: pulse + ".ttf"),
            .init(fps: 10, seconds: 10, lanes: 100, frames: 100, widthPx: 132, heightPx: 244, pxPerUnit: 0.157, originPx: [50], fonts: fonts, files: files, pulseFont: pulse, pulseFile: pulse + ".ttf"),
        ]
        for sequence in bad {
            #expect(!sequence.isUsable, "\(sequence)")
            let table = DrawnFigureLoops(loops: [:], sequences: ["walkStopStretch": sequence, "tiredYawn": good])
            #expect(table.sequence(.walkStopStretch) == nil)
            #expect(table.sequence(.tiredYawn) == good)
            #expect(table.availability(.walkStopStretch) { _ in true } == .notInTable)
        }
        // A table baked before the sequences has none: every drawing plays its loop.
        let old = DrawnFigureLoops(loops: ["walk": Self.loop()])
        #expect(old.sequence(.walkStopStretch) == nil)
        #expect(old.availability(.walkStopStretch) { _ in true } == .notInTable)
        let unreadable = DrawnFigureLoops(version: 1, loops: [:], sequences: ["walkStopStretch": good])
        #expect(unreadable.availability(.walkStopStretch) { _ in true } == .noTable)
    }

    // MARK: - Helpers

    private static func sequence() -> DrawnFigureLoops.Clip {
        let fonts: [String] = (0..<100).map { "LRDrawnWalkStopStretch\($0)-Regular" }
        return DrawnFigureLoops.Clip(
            fps: 10, seconds: 10, lanes: 100, frames: 100, widthPx: 132, heightPx: 244, pxPerUnit: 0.157192, originPx: [52.4, 232.6],
            fonts: fonts, files: fonts.map { $0 + ".ttf" }, pulseFont: "LRDrawnPulse10-Regular", pulseFile: "LRDrawnPulse10-Regular.ttf"
        )
    }

    private static let root: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Points per figure unit on the 170 pt reference, where the drawn still stands: the layout's figure 170 x 0.30 x 1.2 pt tall
    /// over FigurePartArt's 1168 units (SceneRendering's `FigurePlacement.scene`).
    private static let referencePointsPerUnit: Double = 170 * 0.30 * 1.2 / 1168

    /// A relay loop as the bake writes one (20 November 2026): the walk's second twice at 10 fps, 20 lanes, the pulse of period 2.
    private static func loop() -> DrawnFigureLoops.Clip {
        let fonts: [String] = (0..<20).map { "LRDrawnWalk\($0)-Regular" }
        return DrawnFigureLoops.Clip(
            fps: 10, seconds: 2, lanes: 20, frames: 20, widthPx: 116, heightPx: 198, pxPerUnit: 0.157192, originPx: [57.6, 193.9],
            fonts: fonts, files: fonts.map { $0 + ".ttf" }, pulseFont: "LRDrawnPulse2-Regular", pulseFile: "LRDrawnPulse2-Regular.ttf"
        )
    }

    /// `clip` as the table's JSON writes it.
    private static func json(_ clip: DrawnFigureLoops.Clip) throws -> String {
        let object: [String: Any] = [
            "fps": clip.fps, "seconds": clip.seconds, "lanes": clip.lanes, "frames": clip.frames, "scale": clip.scale,
            "widthPx": clip.widthPx, "heightPx": clip.heightPx, "pxPerUnit": clip.pxPerUnit, "originPx": clip.originPx,
            "fonts": clip.fonts, "files": clip.files, "pulseFont": clip.shutterFont, "pulseFile": clip.pulseFile ?? "",
        ]
        let data: Data = try JSONSerialization.data(withJSONObject: object)
        return String(decoding: data, as: UTF8.self)
    }
}
