import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import WidgetCore

/// The drawn figure's packs (28 November 2026; docs/handoffs/drawn-ages.md): an age's action as a clip of the table's optional
/// `ages`, read leniently with open action names; the one table of which pack each state plays (`DrawnFigurePlays`; the mapping
/// to confirm with Roger on the phone) and its fallback chains; that a pack missing from the table leaves today's choice exactly as
/// it was; a play as a list of steps; the 3 s period of the older man's walk on the relay lanes; a pack's cold start on its own
/// first frame (27 November 2026's start rule, `DrawnFigureStartFrame`), for every day the clip its moving copy plays. Pure: they
/// run on Linux too (`pureWidgetCore`); what a scene asks for, the child unchanged and the clip preview are in
/// `DrawnFigureAgesSceneTests` (they need SceneRendering).
/// Against a fixture that follows the table contract of the hand-over (`fixturePacks`: the eight packs planned, not what is
/// installed); the real table is checked by `bundledPacks` against the bake's manifest (tools/widget-bake/drawn-ages/ages.json),
/// whatever packs it lists.
@Suite("Drawn figure prototype: the packs, their table, which state plays which, and their period")
struct DrawnFigureAgesTests {

    typealias Clip = DrawnFigureLoops.Clip
    typealias Motion = DrawnFigureMotion

    // MARK: - The model

    @Test("a pack is an age and an open action: <age>.<action> reads back for any action name, an unknown age or a malformed string reads as none; the fixture's packs; the order youngest first, known actions first")
    func packs() {
        #expect(Self.fixturePacks.map(\.rawValue) == Self.fixturePackNames)
        for pack in Self.fixturePacks + [DrawnFigurePack(.old, .tell), DrawnFigurePack(.middle, DrawnFigureAction(rawValue: "wave"))] {
            #expect(DrawnFigurePack(rawValue: pack.rawValue) == pack)
        }
        #expect(DrawnFigurePack(rawValue: "old.tell")?.action == .tell)
        #expect(DrawnFigurePack(rawValue: "middle.hand.on.back")?.action.rawValue == "hand.on.back")
        for raw in ["", "middle", "middle.", ".walk", "teen.walk", "Middle.walk", "middle walk"] {
            #expect(DrawnFigurePack(rawValue: raw) == nil, "\(raw)")
        }
        #expect(DrawnFigureAction.known.map(\.rawValue) == [
            "walk", "stand", "seat", "run", "tell", "tiredSeat", "recover", "idleSeat", "idleStand", "idleTiredSeat", "idleTiredStand",
        ])
        let mixed: [DrawnFigurePack] = [
            DrawnFigurePack(.old, DrawnFigureAction(rawValue: "zzz")), DrawnFigurePack(.old, DrawnFigureAction(rawValue: "aaa")),
            DrawnFigurePack(.old, .seat), DrawnFigurePack(.child, .run), DrawnFigurePack(.middle, .tell), DrawnFigurePack(.middle, .walk),
        ]
        #expect(mixed.sorted().map(\.rawValue) == ["child.run", "middle.walk", "middle.tell", "old.seat", "old.aaa", "old.zzz"])
    }

    /// A fixture, not what is installed: the eight packs planned for the hand-over (the child's run, the grown-up's walk, stand,
    /// seat and run, the older man's walk, stand and seat), in the preview's order. All eight are installed since the evening of
    /// 28 November 2026 (the older man's walk last), but what the bundle holds is read from the bake's manifest
    /// (`bundledPacks`), so the fixture stays a fixture.
    static let fixturePacks: [DrawnFigurePack] = [
        DrawnFigurePack(.child, .run),
        DrawnFigurePack(.middle, .walk), DrawnFigurePack(.middle, .stand), DrawnFigurePack(.middle, .seat),
        DrawnFigurePack(.middle, .run),
        DrawnFigurePack(.old, .walk), DrawnFigurePack(.old, .stand), DrawnFigurePack(.old, .seat),
    ]

    /// `fixturePacks`' raw values.
    static let fixturePackNames: [String] = [
        "child.run", "middle.walk", "middle.stand", "middle.seat", "middle.run", "old.walk", "old.stand", "old.seat",
    ]

    @Test("the states: seated (resting or reading, recovering or not), standing, walking, running, each fine or tired, and recovering on foot")
    func states() {
        for band in SpiritBand.allCases {
            let tired: Bool = band == .low || band == .drained
            for recovering in [false, true] {
                for posture in Posture.allCases {
                    let state = DrawnFigurePlayState(posture: posture, band: band, recovering: recovering)
                    let expected: DrawnFigurePlayState
                    switch posture {
                    case .resting, .reading: expected = tired ? .seatedTired : .seated
                    case .standing: expected = recovering ? .recovering : (tired ? .standingTired : .standing)
                    case .walking: expected = recovering ? .recovering : (tired ? .walkingTired : .walking)
                    case .running: expected = recovering ? .recovering : (tired ? .runningTired : .running)
                    }
                    #expect(state == expected, "\(posture) \(band) \(recovering)")
                }
            }
        }
    }

    @Test("the plays table: every state has a list; the chains name the packs not drawn yet so they play by themselves when drawn (running: run, walk; tired standing: tell, stand; recovering: recover, tell, stand; tired seated: tiredSeat, seat), the idle states their cycles first (2 December 2026); the tired running child keeps his yawn")
    func playsTable() {
        #expect(Set(DrawnFigurePlays.table.keys) == Set(DrawnFigurePlayState.allCases))
        #expect(DrawnFigurePlays.table[.running] == [.run, .walk])
        #expect(DrawnFigurePlays.table[.standingTired] == [.idleTiredStand, .tell, .idleStand, .stand])
        #expect(DrawnFigurePlays.table[.recovering] == [.recover, .tell, .stand])
        #expect(DrawnFigurePlays.table[.seatedTired] == [.idleTiredSeat, .tiredSeat, .idleSeat, .seat])
        #expect(DrawnFigurePlays.actions(.runningTired, age: .child).isEmpty)
        #expect(DrawnFigurePlays.actions(.runningTired, age: .middle) == [.run, .walk])
        // A pack drawn later plays by itself where a chain lists it: the older man's tell, tired standing and recovering.
        var ages = Self.ages(without: [])
        ages[.old]?[.tell] = Self.loop(family: "LRDrawnOldTell")
        let later = DrawnFigureLoops(loops: [:], ages: ages)
        #expect(DrawnFigurePlays.play(.standingTired, age: .old, table: later)?.pack == DrawnFigurePack(.old, .tell))
        #expect(DrawnFigurePlays.play(.recovering, age: .old, table: later)?.pack == DrawnFigurePack(.old, .tell))
        #expect(DrawnFigurePlays.play(.standing, age: .old, table: later)?.pack == DrawnFigurePack(.old, .stand))
    }

    @Test("with the fixture's eight packs, the agreed mapping for every posture, band, recovery and age (to confirm with Roger on the phone): seated the seat; standing the stand; walking the walk; running the grown-up's run and the older man's walk; recovering on foot the stand; tired as fine; the child only his run, fine and not recovering")
    func mapping() {
        let table = DrawnFigureLoops(loops: [:], ages: Self.ages(without: []))
        for band in SpiritBand.allCases {
            let tired: Bool = band == .low || band == .drained
            for recovering in [false, true] {
                for posture in Posture.allCases {
                    let seen = "\(posture) \(band) recovering \(recovering)"
                    let state = DrawnFigurePlayState(posture: posture, band: band, recovering: recovering)
                    for age in [FigureAgeLevel.middle, .old] {
                        let expected: DrawnFigureAction
                        switch posture {
                        case .resting, .reading: expected = .seat
                        case .standing: expected = .stand
                        case .walking: expected = recovering ? .stand : .walk
                        case .running: expected = recovering ? .stand : (age == .old ? .walk : .run)
                        }
                        let play = DrawnFigurePlays.play(state, age: age, table: table)
                        #expect(play == DrawnFigurePlay(DrawnFigurePack(age, expected)), "\(age) \(seen)")
                    }
                    let child = DrawnFigurePlays.play(state, age: .child, table: table)
                    let runs: Bool = posture == .running && !recovering && !tired
                    #expect(child == (runs ? DrawnFigurePlay(DrawnFigurePack(.child, .run)) : nil), "child \(seen)")
                }
            }
        }
    }

    @Test("a play is a list of steps, in order, each a pack and how long it runs (nil: the whole entry); today every play has one step and the widget plays the first")
    func playSteps() throws {
        let one = DrawnFigurePlay(DrawnFigurePack(.middle, .walk))
        #expect(one.steps == [DrawnFigurePlay.Step(DrawnFigurePack(.middle, .walk))])
        #expect(one.steps[0].seconds == nil && one.pack == DrawnFigurePack(.middle, .walk))
        let mix = try #require(DrawnFigurePlay(steps: [
            DrawnFigurePlay.Step(DrawnFigurePack(.middle, .walk), seconds: 6), DrawnFigurePlay.Step(DrawnFigurePack(.middle, .tell), seconds: 4),
        ]))
        #expect(mix.steps.map(\.pack.action) == [.walk, .tell] && mix.steps.map(\.seconds) == [6, 4])
        #expect(mix.pack == DrawnFigurePack(.middle, .walk))
        #expect(DrawnFigurePlay(steps: []) == nil)
    }

    // MARK: - The table

    @Test("a table without ages reads as before (none); with them, each clip by age and action; an action name never seen before is kept and plays; an unknown age is left out; a malformed clip or an age that is not an object is left out and named; an ages that is not an object reads as none; nothing fails the table")
    func decoding() throws {
        let walk: String = try Self.json(Self.loop(family: "LRDrawnWalk"))
        let before = try DrawnFigureLoops.decode(Data(Self.table(loops: walk, ages: nil).utf8))
        #expect(before.ages == nil && before.unreadable.isEmpty && before.packs.isEmpty)
        #expect(before.loop(.walk) != nil)
        for pack in Self.fixturePacks {
            #expect(before.clip(pack) == nil)
            #expect(before.availability(pack) { _ in true } == .notInTable)
        }

        let middleWalk = Self.loop(family: "LRDrawnMiddleWalk")
        let oldWalk = Self.oldWalk()
        let childRun = Self.loop(family: "LRDrawnChildRun")
        let oldTell = Self.loop(family: "LRDrawnOldTell")
        let ages: String = """
            {"child": {"run": \(try Self.json(childRun))},
             "middle": {"walk": \(try Self.json(middleWalk)), "stand": {"fps": 10}, "seat": 7},
             "old": {"walk": \(try Self.json(oldWalk)), "tell": \(try Self.json(oldTell))},
             "teen": {"walk": \(try Self.json(middleWalk))},
             "baby": 3}
            """
        let table = try DrawnFigureLoops.decode(Data(Self.table(loops: walk, ages: ages).utf8))
        #expect(table.isReadable)
        #expect(table.loop(.walk) != nil, "the loops play as before")
        #expect(table.clip(DrawnFigurePack(.child, .run)) == childRun)
        #expect(table.clip(DrawnFigurePack(.middle, .walk)) == middleWalk)
        #expect(table.clip(DrawnFigurePack(.old, .walk)) == oldWalk)
        #expect(table.clip(DrawnFigurePack(.old, .tell)) == oldTell, "a pack drawn later decodes with no model change")
        #expect(table.clip(DrawnFigurePack(.middle, .stand)) == nil && table.clip(DrawnFigurePack(.middle, .seat)) == nil)
        #expect(Set(table.ages?.keys.map(\.rawValue) ?? []) == ["child", "middle", "old"], "an unknown age is left out")
        #expect(table.unreadable == ["ages.middle.seat", "ages.middle.stand"], "\(table.unreadable)")
        #expect(table.packs.map(\.rawValue) == ["child.run", "middle.walk", "old.walk", "old.tell"])
        // A name no constant knows is kept too, and listed after the known ones.
        let odd: String = "{\"middle\": {\"wave\": \(try Self.json(middleWalk)), \"walk\": \(try Self.json(middleWalk))}}"
        let open = try DrawnFigureLoops.decode(Data(Self.table(loops: walk, ages: odd).utf8))
        #expect(open.packs.map(\.rawValue) == ["middle.walk", "middle.wave"])

        // An age that is not an object of clips: named, the other ages kept.
        let notAnObject: String = "{\"middle\": 3, \"old\": {\"walk\": \(try Self.json(oldWalk))}}"
        let partial = try DrawnFigureLoops.decode(Data(Self.table(loops: walk, ages: notAnObject).utf8))
        #expect(partial.unreadable == ["ages.middle"] && partial.clip(DrawnFigurePack(.old, .walk)) == oldWalk)
        // An `ages` that is not an object at all: none, and the table plays as before.
        for value in ["3", "[]", "\"middle\"", "null"] {
            let read = try DrawnFigureLoops.decode(Data(Self.table(loops: walk, ages: value).utf8))
            #expect(read.loop(.walk) != nil && (read.ages ?? [:]).isEmpty, "\(value)")
        }
        // A clip that is not usable is read but never played, nor offered.
        let unusable = DrawnFigureLoops(loops: [:], ages: [.old: [.walk: Self.unusable()]])
        #expect(unusable.clip(DrawnFigurePack(.old, .walk)) == nil && unusable.packs.isEmpty)
        // A table that cannot be played gives no pack either.
        let old = DrawnFigureLoops(version: 1, loops: [:], ages: [.old: [.walk: oldWalk]])
        #expect(old.clip(DrawnFigurePack(.old, .walk)) == nil && old.packs.isEmpty)
        #expect(old.availability(DrawnFigurePack(.old, .walk)) { _ in true } == .noTable)
    }

    @Test("a pack's availability asks about its own fonts and its own shutter (the 3 s walk its pulse of period three)")
    func availability() {
        let oldWalk = Self.oldWalk()
        let pack = DrawnFigurePack(.old, .walk)
        let table = DrawnFigureLoops(loops: [:], ages: [.old: [.walk: oldWalk]])
        #expect(table.availability(pack) { _ in true } == .ready)
        #expect(table.fontNames(pack) == oldWalk.fonts + ["LRDrawnPulse3-Regular"])
        #expect(oldWalk.sampledFontNames == ["LRDrawnOldWalk0-Regular", "LRDrawnOldWalk15-Regular", "LRDrawnOldWalk29-Regular", "LRDrawnPulse3-Regular"])
        #expect(table.availability(pack) { $0 != "LRDrawnPulse3-Regular" } == .fontsMissing(1))
        #expect(table.availability(pack) { $0 != "LRDrawnPulse2-Regular" } == .ready, "the 3 s walk does not draw the loops' pulse")
        #expect(table.availability(pack, sampled: true) { $0 != "LRDrawnOldWalk7-Regular" } == .ready)
        #expect(table.availability(DrawnFigurePack(.old, .seat)) { _ in true } == .notInTable)
    }

    // MARK: - The choice and its fallbacks

    @Test("an older day plays its pack where the table holds it, the next in its chain where not (the older man's run his walk), and today's choice where none is held; a pack held unusable is missing too")
    func olderFallback() {
        let walk = Self.loop(family: "LRDrawnWalk")
        let full = DrawnFigureLoops(loops: ["walk": walk], ages: Self.ages(without: []))
        for state in DrawnFigurePlayState.allCases {
            for age in [FigureAgeLevel.middle, .old] {
                let play = DrawnFigurePlays.play(state, age: age, table: full)
                let wanted = try? #require(play?.pack, "\(age) \(state)")
                guard let wanted else { continue }
                // Take the chain's held packs out one by one: each time the next one held plays, and at the end today's choice.
                var ages = Self.ages(without: [])
                var held: [DrawnFigurePack] = DrawnFigurePlays.actions(state, age: age).map { DrawnFigurePack(age, $0) }
                    .filter { full.clip($0) != nil }
                #expect(held.first == wanted)
                while let first = held.first {
                    #expect(DrawnFigurePlays.play(state, age: age, table: DrawnFigureLoops(loops: ["walk": walk], ages: ages))?.pack == first)
                    ages[age]?[first.action] = Self.unusable()
                    held.removeFirst()
                }
                #expect(DrawnFigurePlays.play(state, age: age, table: DrawnFigureLoops(loops: ["walk": walk], ages: ages)) == nil, "\(age) \(state)")
                #expect(DrawnFigurePlays.play(state, age: age, table: nil) == nil)
                #expect(DrawnFigurePlays.play(state, age: age, table: DrawnFigureLoops(loops: ["walk": walk])) == nil)
            }
        }
        let noRun = DrawnFigureLoops(loops: [:], ages: Self.ages(without: [DrawnFigurePack(.middle, .run)]))
        #expect(DrawnFigurePlays.play(.running, age: .middle, table: noRun)?.pack == DrawnFigurePack(.middle, .walk))
    }

    @Test("the decision for a pack: the environment's still first, in the same order as a drawing's; then the bundle: ready plays, the rest the still and why; a still stays a still")
    func decision() {
        for pack in Self.fixturePacks {
            for environment in [Motion.Environment.homeScreen, Motion.Environment(family: .systemMedium),
                                Motion.Environment(rendering: .accented), Motion.Environment(showsContainerBackground: false, lowPower: true)] {
                #expect(Motion.decide(pack: pack, environment: environment) == .playPack(pack))
            }
            let cases: [(Motion.Environment, Motion.Still)] = [
                (Motion.Environment(reduceMotion: true, switchedOff: true), .switchedOff),
                (Motion.Environment(reduceMotion: true), .reduceMotion),
                (Motion.Environment(luminanceReduced: true), .luminanceReduced),
                (Motion.Environment(family: .other), .family),
            ]
            for (environment, reason) in cases {
                #expect(Motion.decide(pack: pack, environment: environment) == .still(reason))
                #expect(Motion.decide(drawing: .walking, environment: environment) == .still(reason), "the same order as a drawing's")
            }
            let wanted: Motion.Decision = .playPack(pack)
            #expect(Motion.resolve(wanted, packAvailability: .ready) == wanted)
            #expect(Motion.resolve(wanted, packAvailability: .noTable) == .still(.noTable))
            #expect(Motion.resolve(wanted, packAvailability: .notInTable) == .still(.noPack(pack)))
            #expect(Motion.resolve(wanted, packAvailability: .fontsMissing(2)) == .still(.packFontsMissing(pack, count: 2)))
            #expect(Motion.resolve(.still(.reduceMotion), packAvailability: .ready) == .still(.reduceMotion))
            // The drawing's resolutions leave a pack as it is.
            #expect(Motion.resolve(wanted, availability: .noTable) == wanted)
            #expect(Motion.resolve(wanted, drawing: .walking, sequence: .ready, loop: .ready) == wanted)
        }
    }

    // MARK: - The preview (Internal and Beta)

    // MARK: - The period

    @Test("the 3 s walk on relay lanes: playable, 30 lanes, exactly two open at every moment, both drawing the frame due, over two whole clips and across the seconds field's wrap and a day's turn; each lane's shutter opens once every 3 s")
    func threeSecondLanes() {
        typealias Lanes = DrawnFigureSequenceLanes
        let fps: Int = Lanes.framesPerSecond
        let seconds = 3
        let lanes: Int = fps * seconds
        #expect(Lanes.isPlayable(fps: fps, seconds: seconds) && lanes == 30)
        #expect(Self.oldWalk().isUsable && Self.oldWalk().lanes == 30)
        let entry = Date(timeIntervalSince1970: 1_795_000_000.4)
        let reference = Lanes.reference(for: entry)
        for start in [60.0 * 7 + 55, 86_400 - 2.5] {
            var shown: [Int] = []
            for step in 0..<(2 * seconds * fps) {
                for quarter in [0.25, 0.75] {
                    let now = reference.addingTimeInterval(start + (Double(step) + quarter) / Double(fps))
                    let due: Int = Lanes.frameDue(fps: fps, seconds: seconds, at: now, reference: reference)
                    let open: [Int] = (0..<lanes).filter { Lanes.isOpen(lane: $0, fps: fps, seconds: seconds, at: now, reference: reference) }
                    #expect(open.count == 2, "\(start) step \(step): lanes \(open)")
                    let drawn: [Int] = open.compactMap { Lanes.frameDrawn(lane: $0, fps: fps, seconds: seconds, at: now, reference: reference) }
                    #expect(drawn == [due, due], "\(start) step \(step): \(drawn) for \(due)")
                    if quarter == 0.25, let first = drawn.first { shown.append(first) }
                }
            }
            let first = shown[0]
            #expect(shown == (0..<shown.count).map { (first + $0) % lanes }, "every frame in order, once a clip")
        }
        // The next day's entries count from the next day's reference: whole days, so the 3 s phase runs on (3 divides a day).
        let tomorrow = Lanes.reference(for: entry.addingTimeInterval(86_400))
        let at = tomorrow.addingTimeInterval(61.25)
        #expect(Lanes.frameDue(fps: fps, seconds: seconds, at: at, reference: tomorrow) == Lanes.frameDue(fps: fps, seconds: seconds, at: at, reference: reference))
        // A shutter of period 3 shows its square once every 3 s.
        let shutter: Date = Lanes.dates(lane: 4, fps: fps, reference: reference).opens
        let squares: [Bool] = (0..<9).map { Lanes.pulseOpen(at: shutter.addingTimeInterval(Double($0) + 0.5), countingFrom: shutter, seconds: seconds) }
        #expect(squares == [true, false, false, true, false, false, true, false, false])
        #expect([2, 0, 1, 5, 3].map { Lanes.picture(forSecondsValue: $0, seconds: seconds) } == [0, 1, nil, 0, 1])
        #expect(Lanes.frames(lane: 0, fps: fps, seconds: seconds) == [29, 0])
    }

    // MARK: - The start (27 November 2026's rule, for the packs)

    @Test("a pack's cold start draws the first frame of its own clip, from the table alone: the pack's clip where the table holds it usable, none where not; a drawing's first frame is the same with packs in the table or without")
    func packStartClip() {
        let walk = Self.loop(family: "LRDrawnWalk")
        let full = DrawnFigureLoops(loops: ["walk": walk], ages: Self.ages(without: []))
        for pack in Self.fixturePacks {
            #expect(full.startClip(for: pack) == full.clip(pack), "\(pack)")
            #expect(full.startClip(for: pack) != nil, "\(pack)")
        }
        #expect(full.startClip(for: DrawnFigurePack(.old, .tell)) == nil, "not in the table")
        let unusable = DrawnFigureLoops(loops: [:], ages: [.old: [.walk: Self.unusable()]])
        #expect(unusable.startClip(for: DrawnFigurePack(.old, .walk)) == nil)
        #expect(DrawnFigureLoops(version: 1, loops: [:], ages: [.old: [.walk: Self.oldWalk()]]).startClip(for: DrawnFigurePack(.old, .walk)) == nil)
        // The drawings' first frames do not read `ages`: a table with packs gives each drawing exactly the clip it gave without.
        let bare = DrawnFigureLoops(loops: ["walk": walk])
        for drawing in DrawnFigureDrawing.allCases {
            #expect(full.startClip(for: drawing) == bare.startClip(for: drawing), "\(drawing)")
        }
    }

    @Test("a pack's first frame for every period a pack has, the 3 s one included: the frame due at the moving entry's date, in the font of the lane whose own frame it is; the two lanes open then are that lane and the next, and both draw it; the text's seconds pair is 0 mod 3 as it is 0 mod 2")
    func packFirstFrame() throws {
        typealias Lanes = DrawnFigureSequenceLanes
        let start0 = Date(timeIntervalSince1970: 1_795_534_201)
        for clip in [Self.oldWalk(), Self.loop(family: "LRDrawnMiddleWalk")] {
            let inside: [Double] = [0.023, 0.047, 0.071]
            for step in 0..<(clip.lanes * 3 + 7) {
                let moving = Date(timeIntervalSince1970: start0.timeIntervalSince1970 + Double(step) / Double(clip.fps) + inside[step % 3])
                let reference: Date = Lanes.reference(for: moving)
                let start = try #require(clip.startFrame(at: moving))
                let due: Int = Lanes.frameDue(fps: clip.fps, seconds: clip.seconds, at: moving, reference: reference)
                #expect(start.frame == due && start.font == clip.fonts[due], "\(clip.seconds) s, step \(step)")
                let open: [Int] = (0..<clip.lanes).filter {
                    Lanes.isOpen(lane: $0, fps: clip.fps, seconds: clip.seconds, at: moving, reference: reference)
                }
                #expect(open == [due, (due + 1) % clip.lanes].sorted(), "\(clip.seconds) s, step \(step): \(open)")
                for lane in open {
                    #expect(Lanes.frameDrawn(lane: lane, fps: clip.fps, seconds: clip.seconds, at: moving, reference: reference) == due)
                }
                let dates = Lanes.dates(lane: due, fps: clip.fps, reference: reference)
                let shown: Int = Lanes.secondsShown(at: moving, countingFrom: dates.picture)
                #expect(shown % clip.seconds == 0 && Lanes.picture(forSecondsValue: shown, seconds: clip.seconds) == 1)
            }
            let pair: Int = try #require(Int(String(DrawnFigureStartFrame.text.suffix(2))))
            #expect(Lanes.picture(forSecondsValue: pair, seconds: clip.seconds) == 1, "\(clip.seconds) s: its own frame")
        }
    }

    /// The widget's entry view chooses its body from the table alone (`DrawnFigureEntryView.body`: a play `DrawnFigurePlays`
    /// chose, the beta pick or the day's age and state, draws the pack's body, else the drawing's), and each body's cold start
    /// draws the first frame of its own clip (`startClip(for:)` of the pack, or of the drawing). This holds that choice to the
    /// clip the moving copy then plays with every font registered, for every state, age and pick (28 November 2026, the packs
    /// meeting the start rule). `packStartClip` above holds the lookup for each pack; this holds the choice around it.
    @Test("every day's entry starts on the clip its moving copy plays: the pack's where the beta pick or the day's age and state play one the table holds (never the child's drawing's then, its first frame in the pack's own fonts), else the drawing's sequence or loop; with every planned pack, without the older man's walk, and with no packs; from the table alone")
    func entryStartClip() throws {
        var loops: [String: Clip] = [:]
        for name in DrawnFigureLoopName.allCases {
            loops[name.rawValue] = Self.loop(family: "LRDrawnTest" + name.rawValue)
        }
        let a = Self.loop(family: "LRDrawnTestSequenceA")
        let sequences: [String: Clip] = ["walkStopStretch": a, "tiredYawn": Self.loop(family: "LRDrawnTestSequenceB")]
        let oldWalk = DrawnFigurePack(.old, .walk)
        let tables: [DrawnFigureLoops] = [
            DrawnFigureLoops(loops: loops, sequences: sequences, ages: Self.ages(without: [])),
            DrawnFigureLoops(loops: loops, sequences: sequences, ages: Self.ages(without: [oldWalk])),
            DrawnFigureLoops(loops: loops, sequences: sequences),
        ]
        let picks: [DrawnFigurePack?] = [nil, DrawnFigurePack(.old, .seat), DrawnFigurePack(.child, .run), DrawnFigurePack(.old, .tell)]
        let moving = Date(timeIntervalSince1970: 1_795_534_201)
        for table in tables {
            for posture in Posture.allCases {
                for band in SpiritBand.allCases {
                    for recovering in [false, true] {
                        let state = DrawnFigurePlayState(posture: posture, band: band, recovering: recovering)
                        let drawing = DrawnFigureDrawing.drawing(posture: posture, band: band, recovering: recovering)
                        for age in [nil, FigureAgeLevel.child, .middle, .old] {
                            for chosen in picks {
                                let seen = "\(posture) \(band) \(recovering) \(String(describing: age)) \(String(describing: chosen))"
                                let play = DrawnFigurePlays.play(state, age: age, chosen: chosen, table: table)
                                let start: Clip?
                                let played: Clip?
                                if let play {
                                    start = table.startClip(for: play.pack)
                                    let decision = Motion.resolve(
                                        Motion.decide(pack: play.pack, environment: .homeScreen),
                                        packAvailability: table.availability(play.pack) { _ in true }
                                    )
                                    #expect(decision == .playPack(play.pack), "\(seen)")
                                    played = table.clip(play.pack)
                                    #expect(start != table.startClip(for: drawing), "\(seen): the child's drawing")
                                    let first = try #require(start?.startFrame(at: moving), "\(seen)")
                                    #expect(Self.family(of: first.font) == Self.fontFamily(play.pack), "\(seen): \(first.font)")
                                } else {
                                    start = table.startClip(for: drawing)
                                    let decision = Motion.resolve(
                                        .play(drawing.loop), drawing: drawing,
                                        sequence: table.availability(drawing.sequence ?? .walkStopStretch) { _ in true }, loop: .ready
                                    )
                                    played = switch decision {
                                    case .playSequence(let name): table.sequence(name)
                                    case .play(let name): table.loop(name)
                                    case .playPack, .playCycle, .still: nil
                                    }
                                }
                                #expect(start != nil && start == played, "\(seen)")
                                if let chosen, table.clip(chosen) != nil { #expect(play?.pack == chosen, "\(seen)") }
                            }
                        }
                    }
                }
            }
        }
        // An older man's walking day with his walk held plays it, and starts on its first frame, of a 3 s clip.
        let walking = DrawnFigurePlayState(posture: .walking, band: .steady, recovering: false)
        let walks = try #require(DrawnFigurePlays.play(walking, age: .old, chosen: nil, table: tables[0]))
        #expect(walks.pack == oldWalk)
        let clip = try #require(tables[0].startClip(for: walks.pack))
        #expect(clip.seconds == 3 && clip.lanes == 30)
        // Without it (the seven installed on 28 November 2026) that day plays the child's drawings, and starts on their frame.
        #expect(DrawnFigurePlays.play(walking, age: .old, chosen: nil, table: tables[1]) == nil)
        #expect(tables[1].startClip(for: .walking) == loops["walk"])
    }

    // MARK: - The bundled table

    /// The bundled table's packs against the bake's manifest (tools/widget-bake/drawn-ages/ages.json, its `ages`: one entry a
    /// pack, keyed `<age>.<action>`): the table holds exactly the packs the manifest lists, no more and no fewer, whatever they
    /// are (Roger, 28 November 2026: no set is final; a pack is added with one manifest entry and a bake). Each is a usable loop
    /// of 2 or 3 s (20 or 30 lanes, `LRDrawnPulse2` or `LRDrawnPulse3`), playing its drawn length (a one-second loop twice over
    /// 2 s), on fonts named `LRDrawn<Age><Action><n>-Regular`, each file beside it, at the child's scale (one scale, one ground
    /// line: no re-scaling), with its origin on the tile. The older man's walk, when present, is 3 s. A manifest with no entry
    /// and a table with no `ages` agree.
    @Test("the bundled table holds exactly the packs of the bake's manifest, each a usable loop of 2 or 3 s on its own fonts and shutter, every file beside it, at the child's scale; no entry left unread")
    func bundledPacks() throws {
        let folder: URL = Self.root.appendingPathComponent("Widget/DrawnFigure")
        let table = try DrawnFigureLoops.decode(Data(contentsOf: folder.appendingPathComponent("drawn-loops.json")))
        #expect(table.unreadable.isEmpty, "\(table.unreadable)")
        let manifest: [String: [String: Any]] = try Self.manifest()
        for name in manifest.keys.sorted() {
            #expect(DrawnFigurePack(rawValue: name) != nil, "the manifest's \(name) is not <age>.<action> with a known age")
        }
        let held: Set<String> = Set((table.ages ?? [:]).flatMap { age, actions in actions.keys.map { age.rawValue + "." + $0.rawValue } })
        #expect(held == Set(manifest.keys), "the table holds \(held.sorted()); the manifest lists \(manifest.keys.sorted())")
        #expect(Set(table.packs.map(\.rawValue)) == held, "a pack the table holds is not usable")
        guard !held.isEmpty else { return }
        let walk = try #require(table.loop(.walk))
        for pack in table.packs {
            let found = try #require(table.clip(pack), "no usable \(pack)")
            if pack == DrawnFigurePack(.old, .walk) { #expect(found.seconds == 3, "\(pack)") }
            #expect(found.seconds == 2 || found.seconds == 3, "\(pack)")
            let drawn = try #require(manifest[pack.rawValue]?["seconds"] as? Int, "the manifest gives \(pack) no seconds")
            #expect(found.seconds == max(drawn, 2), "\(pack): plays \(found.seconds) s, drawn \(drawn) s")
            #expect(found.fps == DrawnFigureSequenceLanes.framesPerSecond, "\(pack)")
            #expect(found.lanes == found.fps * found.seconds && found.frames == found.lanes, "\(pack)")
            let family: String = Self.fontFamily(pack)
            #expect(found.fonts == (0..<found.lanes).map { "\(family)\($0)-Regular" }, "\(pack)")
            #expect(found.files == found.fonts.map { $0 + ".ttf" }, "\(pack)")
            let pulse: String = "LRDrawnPulse\(found.seconds)-Regular"
            #expect(found.pulseFont == pulse && found.pulseFile == pulse + ".ttf", "\(pack)")
            #expect(found.standIn == nil, "\(pack) is a stand-in")
            #expect(found.widthPx <= found.heightPx, "\(pack): the pulse's square would not cover it")
            #expect(found.scale == walk.scale && abs(found.pxPerUnit - walk.pxPerUnit) < 1e-9, "\(pack): not at the child's scale")
            let origin = try #require(found.origin)
            #expect(origin.x > 0 && origin.x < Double(found.widthPx) && origin.y > 0 && origin.y < Double(found.heightPx), "\(pack)")
            for file in found.files + [found.pulseFile ?? ""] {
                #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(file).path), "\(file)")
            }
            #expect(table.availability(pack) { _ in true } == .ready)
            // Its cold start (27 November 2026's rule): the frame due a second on names one of its own fonts, bundled beside it.
            let moving = Date(timeIntervalSince1970: 1_795_534_201)
            let start = try #require(table.startClip(for: pack)?.startFrame(at: moving), "\(pack) has no first frame")
            #expect(found.files[start.frame] == start.font + ".ttf", "\(pack)")
        }
    }

    /// The bake's manifest's `ages` (tools/widget-bake/drawn-ages/ages.json): each pack's entry by its `<age>.<action>` key.
    private static func manifest() throws -> [String: [String: Any]] {
        let url: URL = root.appendingPathComponent("tools/widget-bake/drawn-ages/ages.json")
        let object: Any = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
        let ages = try #require((object as? [String: Any])?["ages"] as? [String: Any], "ages.json has no ages object")
        var entries: [String: [String: Any]] = [:]
        for (name, value) in ages {
            entries[name] = try #require(value as? [String: Any], "ages.json's \(name) is not an object")
        }
        return entries
    }

    // MARK: - Helpers

    /// The font family the hand-over's contract gives a pack: `LRDrawn<Age><Action>` (`LRDrawnMiddleWalk`).
    static func fontFamily(_ pack: DrawnFigurePack) -> String {
        func capital(_ word: String) -> String { word.prefix(1).uppercased() + word.dropFirst() }
        return "LRDrawn" + capital(pack.age.rawValue) + capital(pack.action.rawValue)
    }

    private static let root: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A font's family: its PostScript name less "-Regular" and the lane's number (`LRDrawnMiddleWalk7-Regular`:
    /// `LRDrawnMiddleWalk`).
    private static func family(of font: String) -> String {
        let stem: Substring = font.hasSuffix("-Regular") ? font.dropLast("-Regular".count) : Substring(font)
        return String(stem.reversed().drop(while: \.isNumber).reversed())
    }

    /// A 2 s loop as the bake writes one (the present table's walk, with the family's fonts): 20 lanes, the pulse of period 2.
    static func loop(family: String) -> Clip {
        let fonts: [String] = (0..<20).map { "\(family)\($0)-Regular" }
        return Clip(
            fps: 10, seconds: 2, lanes: 20, frames: 20, widthPx: 116, heightPx: 198, pxPerUnit: 0.157192, originPx: [52.5965, 193.97],
            fonts: fonts, files: fonts.map { $0 + ".ttf" }, pulseFont: "LRDrawnPulse2-Regular", pulseFile: "LRDrawnPulse2-Regular.ttf"
        )
    }

    /// The older man's 3 s walk as the contract gives it: 30 lanes, the pulse of period 3.
    static func oldWalk() -> Clip {
        let fonts: [String] = (0..<30).map { "LRDrawnOldWalk\($0)-Regular" }
        return Clip(
            fps: 10, seconds: 3, lanes: 30, frames: 30, widthPx: 120, heightPx: 198, pxPerUnit: 0.157192, originPx: [55.0, 193.97],
            fonts: fonts, files: fonts.map { $0 + ".ttf" }, pulseFont: "LRDrawnPulse3-Regular", pulseFile: "LRDrawnPulse3-Regular.ttf"
        )
    }

    /// A clip the table holds that cannot be played (no shutter).
    static func unusable() -> Clip {
        let fonts: [String] = (0..<20).map { "LRDrawnBroken\($0)-Regular" }
        return Clip(
            fps: 10, seconds: 2, lanes: 20, frames: 20, widthPx: 116, heightPx: 198, pxPerUnit: 0.157192, originPx: [52.5965, 193.97],
            fonts: fonts, files: fonts.map { $0 + ".ttf" }, pulseFont: nil, pulseFile: nil
        )
    }

    /// Every pack of the fixture (`fixturePacks`) but `missing`, as the contract lays them out.
    static func ages(without missing: [DrawnFigurePack]) -> [FigureAgeLevel: [DrawnFigureAction: Clip]] {
        var ages: [FigureAgeLevel: [DrawnFigureAction: Clip]] = [:]
        for pack in fixturePacks where !missing.contains(pack) {
            let found: Clip = pack == DrawnFigurePack(.old, .walk) ? oldWalk() : loop(family: fontFamily(pack))
            ages[pack.age, default: [:]][pack.action] = found
        }
        return ages
    }

    /// A table's JSON with `loops` holding the walk (`walk`, a clip's JSON) and `ages` (JSON) when given.
    private static func table(loops walk: String, ages: String?) -> String {
        let tail: String = ages.map { ", \"ages\": \($0)" } ?? ""
        return "{\"format\": \"longroad-drawn-loops\", \"version\": 2, \"loops\": {\"walk\": \(walk)}\(tail)}"
    }

    /// `clip` as the table's JSON writes it.
    private static func json(_ clip: Clip) throws -> String {
        let object: [String: Any] = [
            "fps": clip.fps, "seconds": clip.seconds, "lanes": clip.lanes, "frames": clip.frames, "scale": clip.scale,
            "widthPx": clip.widthPx, "heightPx": clip.heightPx, "pxPerUnit": clip.pxPerUnit, "originPx": clip.originPx,
            "fonts": clip.fonts, "files": clip.files, "pulseFont": clip.shutterFont, "pulseFile": clip.pulseFile ?? "",
        ]
        let data: Data = try JSONSerialization.data(withJSONObject: object)
        return String(decoding: data, as: UTF8.self)
    }
}
