import FigureRig
import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import SceneRendering

/// The packs in the pose source (the action pruning, 14 November 2026, `docs/research/2026-11-14-action-pruning.md` section 10):
/// the request's cell (the body drawn and the day's age, the energy band, `SceneParameters.recovering`), the check-in's tell
/// (`energyReported`), a new cell's table taken in place, and the walk's stops (a temporary posture: a stand or the ground seat,
/// seeded, never while a focus session's walk moves the figure). tools/figure-rig/app-probe (`checkWalkStops`) runs the stops off
/// the Mac.
@Suite("Rig pose source: the packs")
struct RigPoseSourcePacksTests {
    private static let t0 = 3_000.0

    /// The sample parameters with a reading of `band` (`source`: reported at `observedAt`, else predicted), the day's age and
    /// whether the body is recovering.
    static func parameters(
        posture: Posture = .standing, band: SpiritBand? = .steady, source: SpiritReading.Source = .predicted, observedAt: Date? = nil,
        level: FigureAgeLevel? = nil, last: FigureAgeLevel? = nil, recovering: Bool = false
    ) -> SceneParameters {
        let base: SceneParameters = SceneSamples.parameters(slope: .steady, bodyTier: 0, posture: posture)
        let reading = SpiritReading(source: band == nil ? .unknown : source, band: band, value: source == .reported ? 2 : nil, observedAt: observedAt)
        return SceneParameters(
            slopeTier: base.slopeTier, position: base.position, projectedPosition: base.projectedPosition, weather: base.weather,
            body: base.body, spirit: reading.spirit, posture: base.posture, keyframePhase: 0, sketch: base.sketch,
            figureOpacity: base.figureOpacity, subtitle: "", ageLine: "", sceneVersion: base.sceneVersion, spiritReading: reading,
            figureAge: level, lastFigureAge: last, recovering: recovering
        )
    }

    static func request(_ parameters: SceneParameters, time: TimeInterval?, travels: Bool = false) -> FigurePoseRequest {
        FigurePoseRequest(parameters: parameters, slopeDegrees: SlopeTier.steady.degrees, time: time, travels: travels)
    }

    /// The table the source's stage of `parameters` plays (the posture's), or nil.
    static func table(_ source: RigPoseSource, _ parameters: SceneParameters) -> FigureActionTriggers? {
        guard case .posture(_, let actions) = source.source(for: Self.request(parameters, time: Self.t0)),
              case .posture(_, let table) = actions.program else { return nil }
        return table
    }

    @Test("the cell: the reading's band (unknown draws steady), else the spirit's nearest; the day's age on the body drawn; recovering")
    func cells() throws {
        let source = RigPoseSource(packs: .product)
        for band in SpiritBand.allCases {
            let cell = source.cell(Self.request(Self.parameters(band: band), time: Self.t0))
            #expect(cell.energy.rawValue == band.rawValue && cell.age == .young && !cell.recovering, "\(band)")
        }
        #expect(source.cell(Self.request(Self.parameters(band: nil), time: Self.t0)).energy == .steady, "unknown draws steady")
        // No reading (a `.morningTier` snapshot, an illustration): the band whose vector the spirit is.
        for (slope, energy) in [(SlopeTier.go, FigureEnergy.high), (.steady, .steady), (.care, .low), (.recover, .drained)] {
            let legacy = SceneSamples.parameters(slope: slope, posture: .standing)
            #expect(RigPoseSource.energy(legacy) == energy, "\(slope)")
        }
        // The day's age: the reference is the child on a child day, the young otherwise; another body its own.
        #expect(source.cell(Self.request(Self.parameters(level: .child), time: Self.t0)).age == .child)
        #expect(source.cell(Self.request(Self.parameters(level: .old), time: Self.t0)).age == .young)
        let old = try #require(SceneFigureBody.bundled("old"))
        let oldSource = try #require(FigurePoseSources.source(for: old.body) as? RigPoseSource)
        #expect(oldSource.cell(Self.request(Self.parameters(level: .old), time: Self.t0)).age == .old)
        #expect(source.cell(Self.request(Self.parameters(recovering: true), time: Self.t0)).recovering)
    }

    @Test("recovering picks the recovering table: standing after a workout bends over, hands on the knees, and wipes the brow, drawn by weight; seated, the seat's table")
    func recoveringTable() {
        let source = RigPoseSource(packs: .product)
        let recovering = Self.table(source, Self.parameters(recovering: true))
        #expect(recovering == FigurePacks.product.triggers(for: FigurePackCell(age: .young, energy: .steady, recovering: true))?.table(for: "standing"))
        #expect(recovering?.idle.map(\.clip) == ["hands_on_knees_once", "wipe_sweat", "deep_breath"])
        #expect(recovering?.firstPick == nil)
        #expect(Self.table(source, Self.parameters()) != recovering)
        #expect(Self.table(source, Self.parameters(posture: .resting, recovering: true)) == Self.table(source, Self.parameters(posture: .resting)))
        // On the stage: within two minutes of standing after a workout (some 15 picks, never the same twice running) both play.
        var seen: Set<String> = []
        for k in 0..<(120 * 30) {
            _ = source.pose(for: Self.request(Self.parameters(recovering: true), time: Self.t0 + Double(k) / 30))
            source.caches.withLock { c in for p in c.stages.last?.stage.engine.playing ?? [] { seen.insert(p.clip) } }
        }
        #expect(seen.contains("wipe_sweat") && seen.contains("hands_on_knees_once"), "\(seen.sorted())")
    }

    @Test("the check-in's tell: a new tired report yawns once soon after it; an old report never; steady nothing")
    func energyReported() {
        func yawns(_ observed: TimeInterval, band: SpiritBand = .low, from start: TimeInterval, seconds: Double = 12) -> Int {
            let source = RigPoseSource(packs: .product)
            var starts = 0, last = false
            let parameters = Self.parameters(band: band, source: .reported, observedAt: Date(timeIntervalSinceReferenceDate: observed))
            for k in 0..<Int(seconds * 30) {
                _ = source.pose(for: Self.request(parameters, time: start + Double(k) / 30))
                let now: Bool = source.caches.withLock { c in c.stages.last?.stage.engine.playing.contains { $0.clip == "yawn" } ?? false }
                if now && !last { starts += 1 }
                last = now
            }
            return starts
        }
        // Seen 5 s after the check-in: the yawn plays at once (before the table's first pick, 1–3 s), once in the first 6 s.
        #expect(yawns(Self.t0 - 5, from: Self.t0, seconds: 6) == 1)
        // An hour old: no tell (the table's own yawns wait for the first pick, after a second at least).
        #expect(yawns(Self.t0 - 3_600, from: Self.t0, seconds: 0.9) == 0)
        #expect(yawns(Self.t0 - 5, from: Self.t0, seconds: 0.9) == 1)
        // Steady has none: nothing at once.
        #expect(yawns(Self.t0 - 5, band: .steady, from: Self.t0, seconds: 0.9) == 0)
        #expect(RigPoseSource.energyReport(Self.parameters(band: .low, source: .reported, observedAt: Date(timeIntervalSinceReferenceDate: 7))) == 7)
        #expect(RigPoseSource.energyReport(Self.parameters(band: .low, observedAt: Date(timeIntervalSinceReferenceDate: 7))) == nil, "a prediction is not a report")
    }

    @Test("a new cell's table on the same stand plays on in place: no posture change, the same stage, the new table")
    func tableChangesInPlace() {
        let source = RigPoseSource(packs: .product)
        for k in 0..<90 { _ = source.pose(for: Self.request(Self.parameters(band: .steady), time: Self.t0 + Double(k) / 30)) }
        let before: Int = source.caches.withLock { $0.stages.count }
        _ = source.pose(for: Self.request(Self.parameters(band: .low), time: Self.t0 + 3))
        let (transition, stages, table): (Bool, Int, FigureActionTriggers?) = source.caches.withLock { c in
            let table: FigureActionTriggers?
            if case .posture(_, let t) = c.stages.last?.stage.program { table = t } else { table = nil }
            return (c.transition != nil, c.stages.count, table)
        }
        #expect(!transition && stages == before, "no posture change: the stage drawn plays on")
        #expect(table == FigurePacks.product.triggers(for: FigurePackCell(age: .young, energy: .low))?.table(for: "standing"))
    }

    @Test("lane A's pieces: the tired column blinks heavily on the stage drawn, the fine column normally; the reference walks the child day's walk on a child day, C otherwise")
    func blinksAndTheChildDaysWalk() throws {
        let source = RigPoseSource(packs: .product)
        func profile() -> FigureActionPlayer.BlinkProfile? { source.caches.withLock { $0.stages.last?.stage.blinkProfile } }
        for k in 0..<60 { _ = source.pose(for: Self.request(Self.parameters(band: .steady), time: Self.t0 + Double(k) / 30)) }
        #expect(profile() == .normal)
        let stages: Int = source.caches.withLock { $0.stages.count }
        for k in 60..<120 { _ = source.pose(for: Self.request(Self.parameters(band: .drained), time: Self.t0 + Double(k) / 30)) }
        #expect(profile() == .heavy)
        #expect(source.caches.withLock { $0.stages.count } == stages, "the same stage")
        for k in 120..<180 { _ = source.pose(for: Self.request(Self.parameters(band: .high), time: Self.t0 + Double(k) / 30)) }
        #expect(profile() == .normal)
        #expect(RigPoseSource().blinkProfile(Self.request(Self.parameters(band: .drained), time: Self.t0)) == .normal, "no packs")
        let child = source.walkParameters(for: Self.request(Self.parameters(posture: .walking, level: .child), time: Self.t0))
        let none = source.walkParameters(for: Self.request(Self.parameters(posture: .walking), time: Self.t0))
        let old = source.walkParameters(for: Self.request(Self.parameters(posture: .walking, level: .old), time: Self.t0))
        #expect(child.gait == .childDay && none.gait == WalkParameters.defaultGait && old.gait == WalkParameters.defaultGait)
        // A day whose age is not known is walked as he walked last (SceneEngine 3.16.0).
        let stillChild = source.walkParameters(for: Self.request(Self.parameters(posture: .walking, last: .child), time: Self.t0))
        #expect(stillChild.gait == .childDay)
        let older = try #require(SceneFigureBody.bundled("old"))
        let oldSource = try #require(FigurePoseSources.source(for: older.body) as? RigPoseSource)
        #expect(oldSource.walkParameters(for: Self.request(Self.parameters(posture: .walking, level: .child), time: Self.t0)).gait == older.body.gait)
    }

    /// What the source drew at every frame for `seconds` of `parameters` walking: "walk", "stand" or "seat".
    static func walk(_ source: RigPoseSource, _ parameters: SceneParameters, seconds: Double, travels: Bool = false, freeze: Bool = false)
        -> [String] {
        var drawn: [String] = []
        for k in 0..<Int(seconds * 30) {
            var asked = Self.request(parameters, time: Self.t0 + Double(k) / 30, travels: travels)
            if freeze { asked.postureFreezeAt = 0 }
            _ = source.pose(for: asked)
            let kind: String = source.caches.withLock { c -> String in
                if case .posture(_, let actions)? = c.shown?.source, case .posture(let clips, _) = actions.program {
                    return clips.enter == nil ? "stand" : "seat"
                }
                return "walk"
            }
            drawn.append(kind)
        }
        return drawn
    }

    @Test("the walk's stops: the older man stops and sits on the ground, reproducibly; the fine reference walks on; none while a session's walk moves him or under a DEBUG freeze")
    func walkStops() throws {
        let old = try #require(SceneFigureBody.bundled("old"))
        let drained = Self.parameters(posture: .walking, band: .drained, level: .old)
        let a = Self.walk(RigPoseSource(packs: .product, body: old.body), drained, seconds: 120)
        #expect(a.contains("seat") && a.contains("walk"), "he sits down on the way")
        #expect(a == Self.walk(RigPoseSource(packs: .product, body: old.body), drained, seconds: 120), "the same seconds, the same stops")
        #expect(!Self.walk(RigPoseSource(packs: .product, body: old.body), drained, seconds: 60, travels: true).contains { $0 != "walk" })
        #expect(!Self.walk(RigPoseSource(packs: .product, body: old.body), drained, seconds: 60, freeze: true).contains { $0 != "walk" })
        #expect(!Self.walk(RigPoseSource(packs: nil, body: old.body), drained, seconds: 60).contains { $0 != "walk" }, "no packs, no stops")
        let fine = Self.walk(RigPoseSource(packs: .product), Self.parameters(posture: .walking, band: .steady), seconds: 90)
        #expect(fine.allSatisfy { $0 == "walk" })
        let tired = Self.walk(RigPoseSource(packs: .product), Self.parameters(posture: .walking, band: .drained), seconds: 90)
        #expect(tired.contains("stand") && !tired.contains("seat"), "the drained child stops for a breath, standing")
    }
}
