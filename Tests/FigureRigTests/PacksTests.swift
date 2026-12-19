import Foundation
import Testing
@testable import FigureRig

/// The product's packs of actions (`FigurePacks`, the action pruning of 14 November 2026, `docs/research/2026-11-14-action-pruning.md`
/// section 10): every cell by age, energy and recovery, its tables and its walk's stops (`FigureWalkBreaks`, `FigureBreakSchedule`),
/// and the clips measured with the older man's cane. Roger: only actions that show the body's state, a pack for each age, nothing
/// that reads as sad or unwell; and a figure that never looks stuck (9 November 2026).
@Suite("The packs of actions")
struct PacksTests {

    // MARK: - Shared with the stage's tests

    /// The product's table of `posture` in a cell (the reference with no level at steady energy, at rest, by default: every clip
    /// of it is in the bundle).
    static func table(
        _ posture: String, age: FigureAge = .young, energy: FigureEnergy = .steady, recovering: Bool = false
    ) -> FigureActionTriggers {
        FigurePacks.product.triggers(for: FigurePackCell(age: age, energy: energy, recovering: recovering))!.table(for: posture)!
    }

    /// The young cell's standing, resting and reading tables at steady energy.
    static let standing = table("standing")
    static let resting = table("resting")
    static let reading = table("reading")

    static var standingCells: [FigurePackCell] { FigurePackCell.all }

    // MARK: - The tables

    @Test("every standing cell has at least three body-state picks, each a clip section 10 names; never one pick twice in a cell")
    func standingCellsHaveThreePicks() {
        for cell in Self.standingCells {
            let table = FigurePacks.product.triggers(for: cell)!.table(for: "standing")!
            let picks = table.idle.map(\.clip)
            #expect(picks.count >= 3, "\(cell): \(picks)")
            #expect(Set(picks).count == picks.count, "\(cell): \(picks)")
            #expect(picks.allSatisfy(FigurePacks.bodyStateClips.contains), "\(cell): \(picks)")
            #expect(table.idle.allSatisfy { $0.weight > 0 && $0.weight.isFinite }, "\(cell)")
        }
    }

    @Test("every clip of every cell is a body-state clip, and no retired clip is in any table or stop")
    func onlyBodyStateClips() {
        let clips = Set(FigurePacks.product.clips)
        #expect(clips.isSubset(of: FigurePacks.bodyStateClips), "\(clips.subtracting(FigurePacks.bodyStateClips).sorted())")
        #expect(clips.isDisjoint(with: FigurePacks.retired), "\(clips.intersection(FigurePacks.retired).sorted())")
        #expect(FigurePacks.retired.isDisjoint(with: FigurePacks.bodyStateClips))
        for cell in FigurePackCell.all {
            let named = Set(FigurePacks.product.triggers(for: cell)!.clips + (FigurePacks.product.walkBreaks(for: cell)?.clips ?? []))
            #expect(named.isDisjoint(with: FigurePacks.retired), "\(cell): \(named.intersection(FigurePacks.retired).sorted())")
        }
        // The retired clips stay in the bundle: FigureRig's goldens and the DEBUG previews play them.
        for name in FigurePacks.retired.sorted() { #expect(FigureClipLibrary.bundled[name] != nil, "\(name) is still bundled") }
        // The original audit's eighteen, and the two reworked out of the tables.
        #expect(FigurePacks.retired.count == 20)
    }

    /// A pick, a cue's clip or a walk's stop gesture plays over the hold and must end, so the hold takes over again (20 November
    /// 2026, the outside review's F-30: the looped `hands_on_knees` was in `bodyStateClips`, so the tests above would have let it back
    /// into a table, and the figure would have stayed bent over).
    @Test("no table's pick or cue and no walk's stop gesture is a looped clip")
    func noLoopedPicks() {
        let library = FigureClipLibrary.bundled
        for cell in FigurePackCell.all {
            let tables = FigurePacks.product.triggers(for: cell)!
            for posture in ["standing", "resting", "reading"] {
                for clip in tables.table(for: posture)?.clips ?? [] {
                    #expect(library[clip] != nil && library[clip]?.loop == nil, "\(cell) \(posture): \(clip) loops")
                }
            }
            if let stops = FigurePacks.product.walkBreaks(for: cell) {
                for clip in stops.gestures + (stops.seatTable?.clips ?? []) {
                    #expect(library[clip] != nil && library[clip]?.loop == nil, "\(cell) a stop: \(clip) loops")
                }
            }
        }
        #expect(FigurePacks.bodyStateClips.allSatisfy { library[$0]?.loop == nil || ["sit_ground_idle"].contains($0) },
                "\(FigurePacks.bodyStateClips.filter { library[$0]?.loop != nil }.sorted())")
    }

    @Test("every clip the packs name is in the bundle (lane A's six new clips: hand_on_back, shoulder_roll, cane_rest, bounce_toes, seat_yawn, seat_doze)")
    func everyClipIsBundled() {
        for cell in FigurePackCell.all {
            let tables = FigurePacks.product.triggers(for: cell)!
            for (posture, table) in tables.tables.sorted(by: { $0.key < $1.key }) {
                #expect(table.missingClips(in: .bundled).isEmpty, "\(cell) \(posture): \(table.missingClips(in: .bundled))")
            }
            for name in FigurePacks.product.walkBreaks(for: cell)?.clips ?? [] {
                #expect(FigureClipLibrary.bundled[name] != nil, "\(cell) walking: \(name)")
            }
        }
    }

    @Test("the cells: the child day alone has bounce_toes, the no-level reference plays the child's without it; hands on knees only while recovering; a doze only on the tired resting seat")
    func cellsByAgeAndState() {
        for energy in FigureEnergy.allCases {
            let child = Self.table("standing", age: .child, energy: energy).idle.map(\.clip)
            let young = Self.table("standing", age: .young, energy: energy).idle.map(\.clip)
            #expect(young.allSatisfy(child.contains), "\(energy): the young cell is the child's (\(young), \(child))")
            #expect(Set(child).subtracting(young) == (energy.isTired ? [] : ["bounce_toes"]), "\(energy)")
        }
        for cell in FigurePackCell.all {
            let tables = FigurePacks.product.triggers(for: cell)!
            let standing = tables.table(for: "standing")!.idle.map(\.clip)
            // Section 10's hands on the knees: the one-shot (15 November 2026), a recovering stand's pick but the older man's (his
            // near hand holds the cane), drawn by weight, no table's first pick (Roger: "随机"); never the library's looped clip,
            // which would hold the figure bent over.
            let knees: Bool = cell.recovering && cell.age != .old
            #expect(standing.contains("hands_on_knees_once") == knees && !standing.contains("hands_on_knees"), "\(cell): \(standing)")
            #expect(tables.table(for: "standing")!.firstPick == nil, "\(cell): no first pick")
            #expect(standing.contains("wipe_sweat") == cell.recovering, "\(cell): the brow wipe only after a workout")
            #expect(!standing.contains("bounce_toes") || cell.age == .child, "\(cell)")
            #expect(tables.table(for: "resting")!.idle.contains { $0.clip == "seat_doze" } == cell.energy.isTired, "\(cell)")
            #expect(!tables.table(for: "reading")!.clips.contains("seat_doze"), "\(cell): no doze over the person's own reading")
            #expect(tables.table(for: "walking") == nil && tables.table(for: "running") == nil, "\(cell)")
            // The seated tables keep the seat: no standing clip in them (the stage would refuse it).
            for posture in ["resting", "reading"] {
                let seated = tables.table(for: posture)!
                #expect(!seated.clips.contains { ["shift_weight", "deep_breath", "stretch", "yawn", "hand_on_back"].contains($0) }, "\(cell) \(posture)")
            }
            // Recovering changes the standing table only.
            let rested = FigurePacks.product.triggers(for: FigurePackCell(age: cell.age, energy: cell.energy))!
            #expect(tables.table(for: "resting") == rested.table(for: "resting") && tables.table(for: "reading") == rested.table(for: "reading"))
        }
        // Section 10's matrix with its starting weights.
        func weights(_ table: FigureActionTriggers) -> [String: Double] {
            Dictionary(uniqueKeysWithValues: table.idle.map { ($0.clip, $0.weight) })
        }
        #expect(weights(Self.table("standing", age: .child)) == ["shift_weight": 2, "deep_breath": 1, "stretch": 0.5, "bounce_toes": 1])
        #expect(weights(Self.table("standing", age: .child, energy: .low)) == ["yawn": 1, "shift_weight": 1, "deep_breath": 1])
        #expect(weights(Self.table("standing", age: .middle)) == ["shift_weight": 2, "deep_breath": 1, "shoulder_roll": 1])
        #expect(weights(Self.table("standing", age: .middle, energy: .drained))
                == ["hand_on_back": 1, "yawn": 1, "deep_breath": 1, "shift_weight": 1])
        #expect(weights(Self.table("standing", age: .old, energy: .high)) == ["shift_weight": 2, "deep_breath": 1, "cane_rest": 1])
        #expect(weights(Self.table("standing", age: .old, energy: .low))
                == ["deep_breath": 1, "cane_rest": 1, "shift_weight": 1, "yawn": 1])
        #expect(weights(Self.table("standing", age: .middle, recovering: true)) == ["hands_on_knees_once": 1, "wipe_sweat": 1, "deep_breath": 1])
        #expect(weights(Self.table("standing", age: .old, energy: .drained, recovering: true))
                == ["deep_breath": 1, "cane_rest": 1, "wipe_sweat": 1])
        #expect(weights(Self.table("resting")) == ["seat_deep_breath": 1])
        // (Section 10's seated yawn waited over the resting seat from 14 to 15 November 2026: the bow tore the near arm's fold on 18°;
        // a folded arm no longer bows, `ClipKinematics.bowRoom`.)
        #expect(weights(Self.table("resting", energy: .drained)) == ["seat_deep_breath": 1, "seat_yawn": 1, "seat_doze": 1])
        #expect(weights(Self.table("reading")) == ["read_glance_up": 2, "seat_deep_breath": 1])
        #expect(weights(Self.table("reading", energy: .low)) == ["read_glance_up": 2, "seat_deep_breath": 1, "seat_yawn": 1])
    }

    @Test("recovering picks the recovering table: the hands on the knees, the brow wipe, a deep breath, drawn by weight (the older man: his cane instead of the hands on the knees)")
    func recoveringPicksTheRecoveringTable() {
        for age in FigureAge.allCases {
            for energy in FigureEnergy.allCases {
                let recovering = Self.table("standing", age: age, energy: energy, recovering: true)
                let rested = Self.table("standing", age: age, energy: energy)
                #expect(recovering != rested, "\(age) \(energy)")
                #expect(recovering.idle.contains { $0.clip == "wipe_sweat" } && recovering.idle.contains { $0.clip == "deep_breath" })
                #expect(recovering.idle.contains { $0.clip == (age == .old ? "cane_rest" : "hands_on_knees_once") }, "\(age) \(energy)")
                #expect(recovering.firstPick == nil && rested.firstPick == nil, "\(age) \(energy)")
                // The same in both columns; the cues still follow the band.
                #expect(recovering.idle == Self.table("standing", age: age, energy: .drained, recovering: true).idle)
                #expect(recovering.cues == rested.cues, "\(age) \(energy)")
            }
        }
    }

    @Test("the cues: a session's end stretches (the older man breathes deeply) on a stand only; the check-in's tell by band")
    func cuesByBand() {
        for age in FigureAge.allCases {
            for energy in FigureEnergy.allCases {
                let standing = Self.table("standing", age: age, energy: energy)
                #expect(standing.cues[.focusEnded] == (age == .old ? "deep_breath" : "stretch"), "\(age) \(energy)")
                let tell: String? = switch energy {
                case .low, .drained: "yawn"
                case .high: age == .old ? "cane_rest" : "stretch"
                case .steady: nil
                }
                #expect(standing.cues[.energyReported] == tell, "\(age) \(energy)")
                for posture in ["resting", "reading"] {
                    let seated = Self.table(posture, age: age, energy: energy)
                    #expect(seated.cues[.focusEnded] == nil, "\(age) \(energy) \(posture): a stretch starts from the stand")
                    let seatedTell: String? = energy.isTired ? "seat_yawn" : nil
                    #expect(seated.cues[.energyReported] == seatedTell, "\(age) \(energy) \(posture)")
                }
            }
        }
    }

    @Test("the waits keep the figure alive: a first pick within 1–3 s standing, then every 3–8 s, tired a second slower, the older man a second calmer; the seats calmer")
    func waits() {
        for cell in FigurePackCell.all {
            let tables = FigurePacks.product.triggers(for: cell)!
            let standing = tables.table(for: "standing")!
            #expect(standing.firstWait == 1...3, "\(cell)")
            let calm: Double = cell.age == .old ? 1 : 0
            let slower: Double = cell.energy.isTired && !cell.recovering ? 1 : 0
            #expect(standing.idleWait == (3 + calm + slower)...(8 + calm + slower), "\(cell): \(standing.idleWait)")
            #expect(standing.idleWait.upperBound <= 10, "a glance sees a pick")
            for posture in ["resting", "reading"] {
                let seated = tables.table(for: posture)!
                #expect(seated.firstWait == 2...5 && seated.idleWait.upperBound <= 12, "\(cell) \(posture)")
                #expect(seated.idleWait.lowerBound >= standing.idleWait.lowerBound, "\(cell) \(posture): calmer seated")
            }
        }
    }

    @Test("the pack follows the body drawn: the grown-up and the older man their own; the reference the child's on a child day, else the young")
    func ageOfTheBody() throws {
        let middle = try CharacterFixture.body("middle"), old = try CharacterFixture.body("old")
        let levels: [FigureAge?] = [nil] + FigureAge.allCases.map { (age: FigureAge) -> FigureAge? in age }
        for level in levels {
            #expect(FigurePackCell.age(body: old, level: level) == .old)
            #expect(FigurePackCell.age(body: middle, level: level) == .middle)
            #expect(FigurePackCell.age(body: .reference, level: level) == (level == .child ? .child : .young))
        }
        #expect(FigurePackCell.all.count == 32 && Set(FigurePackCell.all).count == 32)
        #expect(FigureEnergy.allCases.filter(\.isTired) == [.low, .drained])
    }

    // MARK: - The walk's stops

    @Test("the walks: the child walks on when fine and stops for a deep breath when tired; the grown-up stops with a hand on his back; the older man pauses on his cane and sits on the ground")
    func walkingPacks() {
        for age in FigureAge.allCases {
            for energy in FigureEnergy.allCases {
                let breaks = FigurePacks.product.walkBreaks(for: FigurePackCell(age: age, energy: energy))
                // Recovering does not change the walk.
                #expect(breaks == FigurePacks.product.walkBreaks(for: FigurePackCell(age: age, energy: energy, recovering: true)))
                switch age {
                case .child, .young:
                    #expect((breaks == nil) == !energy.isTired, "\(age) \(energy)")
                    if let breaks { #expect(breaks.gestures == ["deep_breath"] && !breaks.sits) }
                case .middle:
                    #expect(breaks?.gestures == ["hand_on_back"] && breaks?.sits == false, "\(energy)")
                case .old:
                    #expect(breaks?.gestures == ["cane_rest"] && breaks?.sits == true, "\(energy)")
                    #expect(breaks?.seatTable?.clips.contains("seat_doze") == false, "no doze on a stop of a walk")
                    // A seated yawn on the walk's seat when tired (the deep breath alone when fine).
                    #expect(breaks?.seatTable?.clips.contains("seat_yawn") == energy.isTired, "\(energy): a seated yawn on the walk's seat")
                }
                #expect(breaks.map { $0.first == 3...8 } ?? true, "\(age) \(energy): the first stop 3–8 s after Home shows the walk")
            }
        }
        // The older man sits more of the time the more tired he is.
        let old = FigureEnergy.allCases.map { FigurePacks.product.walkBreaks(for: FigurePackCell(age: .old, energy: $0))! }
        func sitShare(_ b: FigureWalkBreaks) -> Double {
            let total = b.stops.reduce(0) { $0 + $1.weight }
            return b.stops.filter { $0.stop == .sit }.reduce(0) { $0 + $1.weight } / total
        }
        #expect(sitShare(old[0]) == sitShare(old[1]) && sitShare(old[1]) < sitShare(old[2]) && sitShare(old[2]) < sitShare(old[3]))
    }

    /// The lengths every product stop is measured with here: the lead the pose source uses, the clips at a nominal 4 s (lane A's new
    /// clips may not be bundled yet; the bundled ones by the library).
    static func lengths(_ breaks: FigureWalkBreaks, body: FigureBody = .reference) -> FigureBreakSchedule.Lengths {
        var lengths = FigureBreakSchedule.Lengths(lead: 0.85, breaks: breaks, library: .bundled, body: body)
        for name in breaks.gestures + [FigureActionStage.groundSitDown] where lengths.clips[name] == nil { lengths.clips[name] = 4 }
        return lengths
    }

    /// The stops of `breaks` over `seconds` from 0 (seed `seed`, not joining unless asked), each with its walk before it.
    static func stops(_ breaks: FigureWalkBreaks, seed: UInt32, seconds: Double, joining: Bool = false, step: Double = 1.0 / 30)
        -> [FigureBreakSchedule.Stop] {
        var schedule = FigureBreakSchedule(breaks: breaks, seed: seed, time: 0, joining: joining, lengths: lengths(breaks))
        var out: [FigureBreakSchedule.Stop] = []
        var t = 0.0
        while t < seconds {
            if let stop = schedule.stop(at: t), out.last != stop { out.append(stop) }
            t += step
        }
        return out
    }

    @Test("the stops are seeded and reproducible: the same seed and times give the same stops at any frame rate; another seed others")
    func scheduleIsSeeded() {
        let breaks = FigurePacks.product.walkBreaks(for: FigurePackCell(age: .old, energy: .low))!
        let a = Self.stops(breaks, seed: 41, seconds: 600)
        #expect(a.count > 10)
        #expect(a == Self.stops(breaks, seed: 41, seconds: 600), "the same seed, the same stops")
        #expect(a == Self.stops(breaks, seed: 41, seconds: 600, step: 0.25), "frames asked for more or less often")
        #expect(a != Self.stops(breaks, seed: 42, seconds: 600), "another seed, other stops")
        // The first 3–8 s after the start, then walks within `every` between stops, each stop's length from its clips and its draw.
        #expect(a[0].start >= 3 - 1e-9 && a[0].start <= 8 + 1.0 / 30, "\(a[0])")
        for (p, q) in zip(a, a.dropFirst()) {
            let walk = q.start - p.end
            #expect(walk >= breaks.every.lowerBound - 1e-9 && walk <= breaks.every.upperBound + 1.0 / 30, "\(walk) s of walking")
        }
        let lengths = Self.lengths(breaks)
        for stop in a {
            let length = stop.end - stop.start
            switch stop.stop {
            case .stand(let clip):
                let base = lengths.lead + lengths.clips[clip]!
                #expect(length >= base + breaks.rest.lowerBound - 1e-9 && length <= base + breaks.rest.upperBound + 1e-9, "\(stop)")
            case .sit:
                let base = lengths.lead + lengths.clips[FigureActionStage.groundSitDown]!
                #expect(length >= base + breaks.seat.lowerBound - 1e-9 && length <= base + breaks.seat.upperBound + 1e-9, "\(stop)")
            }
        }
        #expect(a.contains { $0.stop == .sit } && a.contains { $0.stop == .stand("cane_rest") })
    }

    @Test("a random phase: Home sometimes finds the walk in a stop at once (about the stopped share of the time), otherwise the first stop comes after 3–8 s")
    func joiningAtARandomPhase() {
        let breaks = FigurePacks.product.walkBreaks(for: FigurePackCell(age: .old, energy: .drained))!
        let share = FigureBreakSchedule.stoppedShare(breaks, lengths: Self.lengths(breaks))
        #expect(share > 0.3 && share < 0.7, "\(share)")
        var atOnce = 0, seatedAtOnce = 0
        let seeds = 1...400
        for seed in seeds {
            var schedule = FigureBreakSchedule(breaks: breaks, seed: UInt32(seed), time: 100, joining: true, lengths: Self.lengths(breaks))
            if let stop = schedule.stop(at: 100) {
                atOnce += 1
                if stop.stop == .sit { seatedAtOnce += 1 }
                #expect(stop.start == 100)
            } else {
                #expect(schedule.next.start >= 103 - 1e-9 && schedule.next.start <= 108 + 1e-9, "\(schedule.next)")
            }
            // Not joining: never at once.
            var walking = FigureBreakSchedule(breaks: breaks, seed: UInt32(seed), time: 100, joining: false, lengths: Self.lengths(breaks))
            #expect(walking.stop(at: 100) == nil)
        }
        let found = Double(atOnce) / Double(seeds.count)
        #expect(abs(found - share) < 0.08, "found in a stop \(found) of the time, the share \(share)")
        #expect(seatedAtOnce > 0, "a glance sometimes finds the older man sitting down")
    }

    @Test("fine and tired differ at a glance: tired stops about twice as often and twice as long, drained sooner and longer than low")
    func fineAndTiredDiffer() {
        func mean(_ r: ClosedRange<Double>) -> Double { (r.lowerBound + r.upperBound) / 2 }
        for age in [FigureAge.middle, .old] {
            let b = FigureEnergy.allCases.map { FigurePacks.product.walkBreaks(for: FigurePackCell(age: age, energy: $0))! }
            let share = b.map { FigureBreakSchedule.stoppedShare($0, lengths: Self.lengths($0)) }
            #expect(b[0] == b[1], "\(age): high and steady walk alike")
            #expect(mean(b[0].every) >= 1.6 * mean(b[2].every), "\(age): low stops sooner (\(b[0].every), \(b[2].every))")
            #expect(b[3].every.upperBound <= b[2].every.lowerBound + 1e-9 || mean(b[3].every) < mean(b[2].every), "\(age): drained sooner than low")
            #expect(mean(b[2].rest) > mean(b[0].rest) && mean(b[3].rest) > mean(b[2].rest), "\(age): longer on the stand")
            if age == .old { #expect(mean(b[2].seat) > mean(b[0].seat) && mean(b[3].seat) > mean(b[2].seat), "longer on the seat") }
            #expect(share[2] >= 1.8 * share[0] && share[3] > share[2], "\(age): the stopped share \(share)")
        }
        // The child: none when fine, stops when tired, drained sooner and longer.
        let low = FigurePacks.product.walkBreaks(for: FigurePackCell(age: .child, energy: .low))!
        let drained = FigurePacks.product.walkBreaks(for: FigurePackCell(age: .child, energy: .drained))!
        #expect(mean(drained.every) < mean(low.every) && mean(drained.rest) > mean(low.rest))
    }

    @Test("a new table while walking: a stop under way ends as drawn; between stops the next comes 3–8 s after the change")
    func changingTables() {
        let fine = FigurePacks.product.walkBreaks(for: FigurePackCell(age: .middle, energy: .steady))!
        let drained = FigurePacks.product.walkBreaks(for: FigurePackCell(age: .middle, energy: .drained))!
        var schedule = FigureBreakSchedule(breaks: fine, seed: 7, time: 0, joining: false, lengths: Self.lengths(fine))
        let first = schedule.next
        var inStop = schedule
        #expect(inStop.stop(at: first.start + 0.5) == first)
        inStop.change(to: drained, at: first.start + 0.5)
        let goesOn = inStop.stop(at: first.start + 0.6)
        #expect(goesOn == first && inStop.breaks == drained, "the stop under way goes on")
        // Between stops (before the first): the next comes 3–8 s from the change, from the new table.
        #expect(schedule.stop(at: 1) == nil)
        schedule.change(to: drained, at: 1)
        #expect(schedule.next.start >= 4 - 1e-9 && schedule.next.start <= 9 + 1e-9, "\(schedule.next)")
        // The same table changes nothing.
        let before = schedule
        schedule.change(to: drained, at: 2)
        #expect(schedule == before)
    }

    @Test("a stand stop's table: its gesture first, soon after the stand is reached, and nothing more; the cell's cues kept")
    func standTable() {
        let table = FigureWalkBreaks.standTable("deep_breath", cues: [.energyReported: "yawn"])
        #expect(table.firstPick == "deep_breath" && table.idle.isEmpty && table.firstWait == FigureWalkBreaks.standFirstWait)
        #expect(table.cues == [.energyReported: "yawn"] && table.clips == ["deep_breath", "yawn"])
        var schedule = FigureIdleSchedule(triggers: table, seed: 3, time: 0)
        let due = schedule.due!
        #expect(due >= 0.1 && due <= 0.3)
        #expect(schedule.pick(at: due) == "deep_breath")
        schedule.rearm(at: due + 6)
        #expect(schedule.pick(at: due + 200) == nil, "nothing after the stop's gesture")
        // On a stage over the stand: the gesture plays soon after the stage starts, once, then the breath alone.
        var stage = FigureActionStage(program: .posture(PostureManifestTests.breathing, triggers: table), time: 0)
        var starts: [Double] = [], last = false
        for frame in 1...(30 * 20) {
            stage.advance(to: Double(frame) / 30)
            let now = stage.engine.playing.contains { $0.clip == "deep_breath" }
            if now && !last { starts.append(Double(frame) / 30) }
            last = now
        }
        #expect(starts.count == 1 && starts[0] <= 0.4, "\(starts)")
    }

    // MARK: - The older man's cane

    /// While `clip` plays over the older man's standing breath on `slope`: the planted cane's tip off the ground at its worst
    /// (PSD px; the cane's plant holds it on the ground whatever the clip does) and the near hand's largest step in a frame (PSD
    /// px at 30 fps: the hand on the cane must not be dragged about).
    static func caneGap(_ clip: String, body: FigureBody, slope: Double) throws -> (tip: Double, nearHand: Double) {
        let hold = try #require(body.skeleton.hold)
        var stage = FigureActionStage(
            program: .posture(PostureManifestTests.breathing), parameters: WalkParameters(slopeDegrees: slope), time: 0, body: body
        )
        GroundSitTests.advance(&stage, to: 2)
        stage.player.play(clip: clip)
        var worst = 0.0, step = 0.0
        var last: FigureJoints.Point? = nil
        let seconds = (FigureClipLibrary.bundled[clip]?.duration ?? 0) * body.tempo + 1.5
        GroundSitTests.advance(&stage, to: 2 + seconds) { _, s in
            let j = s.engineNow().interpolated().joints
            let skin = FigureSkin(joints: j, flex: 0, skeleton: body.skeleton)
            let tip = skin.bones[BoneID.cane.rawValue].apply(hold.tip), ground = j.groundY + j.tangent * (tip.x - j.originX)
            worst = max(worst, abs(tip.y - ground) * 240)
            let hand = s.engineNow().joints().arms[0].hand
            if let last { step = max(step, hypot(hand.x - last.x, hand.y - last.y)) }
            last = hand
        }
        return (worst, step)
    }

    @Test("the older man's clips keep the cane's tip on the ground and his hand on it steady as the deep breath does, and reach with the far hand only: the yawn, the brow wipe, his cane rest")
    func caneBodyClips() throws {
        let old = try CharacterFixture.body("old")
        var clips: Set<String> = []
        for cell in FigurePackCell.all where cell.age == .old {
            clips.formUnion(FigurePacks.product.triggers(for: cell)!.table(for: "standing")!.clips)
        }
        #expect(clips == ["shift_weight", "deep_breath", "cane_rest", "yawn", "wipe_sweat"], "\(clips.sorted())")
        for slope in GroundSitTests.slopes {
            let reference = try Self.caneGap("deep_breath", body: old, slope: slope)
            for name in clips.sorted() {
                guard let clip = FigureClipLibrary.bundled[name] else {
                    Issue.record("\(name) is not bundled yet")
                    continue
                }
                #expect(clip.loop == nil, "\(name) ends by itself")
                #expect(clip.ik[.hand0] == nil, "\(name) reaches with the near hand, which holds the cane")
                let gap = try Self.caneGap(name, body: old, slope: slope)
                #expect(gap.tip <= reference.tip + 2, "\(name) on \(slope)°: the cane's tip \(gap.tip) px off the ground (the deep breath's \(reference.tip))")
                #expect(gap.nearHand <= max(1.5 * reference.nearHand, reference.nearHand + 2),
                        "\(name) on \(slope)°: the hand on the cane moves \(gap.nearHand) px in a frame (the deep breath's \(reference.nearHand))")
                print(String(format: "PACKS cane %@ on %.0f°: the tip at most %.2f px off the ground, the near hand %.2f px a frame (deep_breath %.2f, %.2f)",
                             name, slope, gap.tip, gap.nearHand, reference.tip, reference.nearHand))
            }
        }
    }
}
