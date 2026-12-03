import FigureRig
import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The walk's pose source (`RigPoseSource`): the mapping from the picture's parameters to the rig's walk, the postures it leaves
/// to the drawn pose, the still and moving caches. Pure logic; tools/figure-rig/app-probe runs the same checks off the Mac.
@Suite("Rig pose source")
struct RigPoseSourceTests {

    private static func request(
        slope: SlopeTier = .steady, bodyTier: Int = 0, posture: Posture = .walking, time: TimeInterval? = nil
    ) -> FigurePoseRequest {
        FigurePoseRequest(
            parameters: SceneSamples.parameters(slope: slope, bodyTier: bodyTier, posture: posture), slopeDegrees: slope.degrees,
            time: time
        )
    }

    @Test("Body and spirit go to the rig by the spec's own quantities; the slope is the layout's; walk set C")
    func mapping() throws {
        for tier in 0..<5 {
            for slope in SlopeTier.allCases {
                let request = Self.request(slope: slope, bodyTier: tier)
                let walk = try #require(RigPoseSource.walk(for: request))
                let parameters = request.parameters
                #expect(walk.spineCurvature == parameters.body.spineCurvature)
                #expect(walk.strideScale == parameters.body.strideScale)
                // (The drained walk's floor since 20 November 2026, `tiredFloor` below: the steep tier's Recover vector walks with
                // its head at -4 degrees and its feet at 0.55; every other tier's vector is above it.)
                #expect(walk.headPitchDegrees == max(parameters.spirit.headPitchDegrees, RigPoseSource.tiredFloor.headPitchDegrees))
                #expect(walk.footLift == max(parameters.spirit.footLift, RigPoseSource.tiredFloor.footLift))
                #expect(walk.cadenceScale == parameters.spirit.cadenceScale)
                #expect(walk.slopeDegrees == slope.degrees)
                #expect(walk.gait == .c && walk.loopSeconds == nil && walk.secondary)
            }
        }
        // The lab's rows are the spec's tables: the young body on a Steady day is the rig's own normal walk, on Steady's slope
        // (flat since SceneEngine 3.14.0; the rig's default is the lab's 5 degrees).
        #expect(RigPoseSource.walk(for: Self.request()) == WalkParameters(slopeDegrees: SlopeTier.steady.degrees))
    }

    /// Roger's decision 2 of the action pruning (approved 20 November 2026; `docs/research/2026-11-14-action-pruning.md`): the
    /// drained walk reads tired, not sad. The head no lower than -4 degrees and the feet no lower than 0.55 of their lift, on the
    /// walk and the stand (both read `parameters(for:)`); SceneEngine's vectors are unchanged, so Recover's -8 degrees and 0.4 are
    /// drawn at the floor and Care's -3 degrees and 0.6 as they are.
    @Test("The drained walk keeps the floor: the head no lower than -4 degrees, the foot lift no lower than 0.55")
    func tiredFloor() throws {
        #expect(RigPoseSource.tiredFloor.headPitchDegrees == -4 && RigPoseSource.tiredFloor.footLift == 0.55)
        func walk(_ spirit: Spirit, posture: Posture = .walking) -> WalkParameters {
            let parameters = SceneParameters(
                slopeTier: .recover, position: 0.5, projectedPosition: nil, weather: nil, body: .level, spirit: spirit, posture: posture,
                keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: ""
            )
            return RigPoseSource.parameters(for: FigurePoseRequest(parameters: parameters, slopeDegrees: 18, time: nil))
        }
        let tiers = SceneConstants.Scene.SpiritByTier.self
        for posture in [Posture.walking, .standing] {
            let recover = walk(tiers.recover, posture: posture)
            #expect(recover.headPitchDegrees == -4 && recover.footLift == 0.55, "\(posture)")
            #expect(recover.cadenceScale == tiers.recover.cadenceScale, "\(posture): only the head and the feet")
        }
        let care = walk(tiers.care), steady = walk(tiers.steady)
        #expect(care.headPitchDegrees == tiers.care.headPitchDegrees && care.footLift == tiers.care.footLift)
        #expect(steady.headPitchDegrees == tiers.steady.headPitchDegrees && steady.footLift == tiers.steady.footLift)
        // Below the floor and not finite: the floor, and Steady's.
        let low = walk(Spirit(eyeBrightness: 0.4, headPitchDegrees: -15, footLift: 0, cadenceScale: 0.8))
        #expect(low.headPitchDegrees == -4 && low.footLift == 0.55)
    }

    @Test("Values out of range are clamped; values that are not finite take the level body's or Steady's")
    func clamping() throws {
        let parameters = SceneParameters(
            slopeTier: .steady, position: 0.5, projectedPosition: nil, weather: nil,
            body: BodyShape(spineCurvature: -1, strideScale: .infinity, backpackWeight: 0, usesCane: false),
            spirit: Spirit(eyeBrightness: 1, headPitchDegrees: 90, footLift: .nan, cadenceScale: 7),
            posture: .walking, keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: ""
        )
        let walk = try #require(RigPoseSource.walk(for: FigurePoseRequest(parameters: parameters, slopeDegrees: .nan, time: nil)))
        #expect(walk.spineCurvature == 0)
        #expect(walk.strideScale == BodyShape.level.strideScale)
        #expect(walk.headPitchDegrees == 15)
        #expect(walk.footLift == SceneConstants.Scene.SpiritByTier.steady.footLift)
        #expect(walk.cadenceScale == 1.5)
        #expect(walk.slopeDegrees == 0)
    }

    @Test("Running runs; standing breathes, its still the stand; resting and reading sit on the ground, their stills seated; a drawn posture draws the drawn pose")
    func otherPostures() {
        let source = RigPoseSource()
        let drawn: FigurePose = RestPoseProvider.pose(slopeDegrees: SlopeTier.steady.degrees)
        for posture in [Posture.standing, .reading, .resting] {
            #expect(RigPoseSource.walk(for: Self.request(posture: posture)) == nil, "\(posture)")
        }
        // 9 November 2026: running runs (the run's gait on the walk's rigs), its still the settled run mid-flight.
        #expect(RigPoseSource.walk(for: Self.request(posture: .running)) == nil, "running is not the walk")
        #expect(source.pose(for: Self.request(posture: .running, time: 12)) != drawn, "running runs")
        #expect(source.pose(for: Self.request(posture: .running)) != drawn, "running: its still is the run's")
        #expect(source.pose(for: Self.request(posture: .running)) != source.pose(for: Self.request()), "not the walk's contact pose")
        for (k, posture) in [Posture.standing, .resting, .reading].enumerated() {
            #expect(source.pose(for: Self.request(posture: posture, time: 20 + 10 * Double(k))) != drawn, "\(posture) moves")
            #expect(source.pose(for: Self.request(posture: posture)) != drawn, "\(posture): its still is its clip's")
        }
        // Widgets and Reduce Motion: standing's still is the breath's first frame, the stand; resting's the ground seat's first
        // frame; reading's the book up at 2 s.
        for (posture, clip, at) in [(Posture.standing, "idle_breathe", 0.0), (.resting, "sit_ground_idle", 0.0), (.reading, "read_ground_idle", 2.0)] {
            let still = Self.request(posture: posture)
            let want = FigureActionPlayer.still(of: FigureClipLibrary.bundled[clip]!, at: at, parameters: RigPoseSource.parameters(for: still),
                                                stripTolerance: RigPoseSource.stripTolerance).pose
            #expect(source.pose(for: still) == want, "\(posture)")
        }
        #expect(source.pose(for: Self.request(posture: .standing)) != source.pose(for: Self.request(posture: .resting)), "resting sits")
        #expect(source.pose(for: Self.request(posture: .reading)) != source.pose(for: Self.request(posture: .resting)), "reading holds the book up")
        // A manifest that draws a posture (reading, as until 9 November 2026) draws the drawn pose, moving and still.
        let drawing = RigPoseSource(postures: Self.drawnReading)
        #expect(drawing.pose(for: Self.request(posture: .reading, time: 12)) == drawn)
        #expect(drawing.pose(for: Self.request(posture: .reading)) == drawn)
    }

    /// Until 30 October 2026 the drawn pose's origin was midway between its soles, its hip 43.25 PSD px behind the walk's: about
    /// 4 pt on Home at every posture change (the figure-animation handoff). tools/figure-rig/app-probe runs the same check on Linux.
    @Test("A posture change keeps the hip over the ground point and the drawn soles on the ground through it")
    func postureChangeKeepsTheHip() throws {
        // No bundled posture draws the drawn pose since 9 November 2026 (running runs, reading sits): a manifest that names it.
        let soles = FigureJoints.Point(x: FigurePartArt.groundX, y: FigurePartArt.groundY)
        var drops: [Double] = []
        for slope in SlopeTier.allCases {
            let tangent: Double = tan(slope.degrees * .pi / 180)
            for tier in 0..<5 {
                let walk = try #require(RigPoseSource.walk(for: Self.request(slope: slope, bodyTier: tier)))
                var rig = FigureRig(parameters: walk, stripTolerance: RigPoseSource.stripTolerance)
                rig.advance(to: (Double(FigureRig.warmUpCycles) + RigPoseSource.stillPhase) * walk.cycleDuration)
                let walkHip: FigureJoints.Point = rig.joints().hip
                let drawn = RigPoseSource(postures: Self.drawnReading).pose(for: Self.request(slope: slope, bodyTier: tier, posture: .reading))
                let hip = try Self.placed(FigureOrigin.drawnHip, by: drawn, part: .torso)
                let ground = try Self.placed(soles, by: drawn, part: .shoeNear)
                #expect(abs(walkHip.x) < 1e-9, "\(slope) tier \(tier): the walk's hip over its origin")
                #expect(abs(hip.x - walkHip.x) <= 1, "\(slope) tier \(tier): the drawn hip at x \(hip.x), the walk's at \(walkHip.x)")
                #expect(abs(ground.y + ground.x * tangent) < 1e-9, "\(slope) tier \(tier): the soles' line through the origin")
                drops.append(hip.y - walkHip.y)
            }
        }
        // The height is the art's (RestPoseProvider): the drawn hip stands 16–48 px below the walk's still on level ground and
        // uphill, and up to 54 px on Go's downhill (since 2 December 2026, D-UI-24), where the walk's steps are shorter and its
        // still's hip higher (the shortest stride's build, tier 4); tools/figure-rig/app-probe holds the same bound.
        #expect(drops.allSatisfy { $0 >= 0 && $0 <= 55 }, "\(drops)")
    }

    /// The bundled manifest with reading drawing the PSD's pose, as before 9 November 2026.
    static let drawnReading: FigurePostures = {
        var manifest = FigurePostures.bundled
        manifest.figures["young"]?.postures["reading"] = .drawn
        return manifest
    }()

    /// A point of the PSD's canvas where `pose` puts it, through `part`'s strip (one strip, a move, in the drawn pose).
    private static func placed(_ point: FigureJoints.Point, by pose: FigurePose, part: FigurePart) throws -> (x: Double, y: Double) {
        let strip: StripPose = try #require(pose.parts.first { $0.part == part }?.strips.first)
        let box: RigRect = part.artBox
        return strip.transform.apply(x: point.x - box.x, y: point.y - box.y)
    }

    @Test("A still is the settled walk at the still phase, computed once")
    func still() {
        let source = RigPoseSource()
        let still = source.pose(for: Self.request())
        let settled = FigureRig.settledPose(
            phase: RigPoseSource.stillPhase, parameters: WalkParameters(slopeDegrees: SlopeTier.steady.degrees),
            stripTolerance: RigPoseSource.stripTolerance
        )
        #expect(still == settled)
        #expect(source.pose(for: Self.request()) == still)
        #expect(Set(still.parts.map(\.part)) == Set(FigurePart.allCases))
    }

    @Test("Moving: already walking at the first frame, never backwards, the same frame shared")
    func moving() {
        let source = RigPoseSource()
        let t0 = 800_000_000.0
        let first = source.pose(for: Self.request(time: t0))
        let fromRest = FigureRig(
            parameters: WalkParameters(slopeDegrees: SlopeTier.steady.degrees), stripTolerance: RigPoseSource.stripTolerance, time: t0
        ).pose()
        #expect(first != fromRest, "a new walk starts mid-walk")
        let later = source.pose(for: Self.request(time: t0 + 0.5))
        #expect(later != first)
        #expect(source.pose(for: Self.request(time: t0 + 0.25)) == later, "an earlier time gives the latest pose")
        #expect(source.pose(for: Self.request(time: t0 + 0.5)) == later)
    }

    /// The distance between two gait phases around the cycle.
    private static func apart(_ a: Double, _ b: Double) -> Double {
        let d = abs(a - b).truncatingRemainder(dividingBy: 1)
        return min(d, 1 - d)
    }

    @Test("A new body, spirit or slope walks on at the phase the walk shown last had reached, not from the contact pose")
    func replacingWalkKeepsItsStep() throws {
        var caches = RigPoseSource.Caches()
        let t0 = 800_000_000.0
        let steady = WalkParameters()
        let care = try #require(RigPoseSource.walk(for: Self.request(slope: .care, bodyTier: 2)))
        _ = caches.walkingPose(steady, at: t0)
        _ = caches.walkingPose(steady, at: t0 + 0.4)
        let shown: Double = try #require(caches.walks.last).phase(at: t0 + 0.4 + 1.0 / 30)
        #expect(Self.apart(shown, 0) > 0.2, "the test needs a phase away from the contact pose: \(shown)")
        let next = caches.walkingPose(care, at: t0 + 0.4 + 1.0 / 30)
        let replacing = try #require(caches.walks.last)
        #expect(replacing.parameters == care)
        #expect(Self.apart(replacing.phase(at: t0 + 0.4 + 1.0 / 30), shown) < 0.01)
        var fresh = RigPoseSource.Walk(parameters: care, firstTime: t0 + 0.4 + 1.0 / 30)
        #expect(next != fresh.pose(at: t0 + 0.4 + 1.0 / 30), "not the contact pose a fresh walk starts at")
    }

    @Test("A clock set back by more than a second walks on from where the figure was, instead of holding it still")
    func clockSetBack() throws {
        var caches = RigPoseSource.Caches()
        let t0 = 800_000_000.0
        let walk = WalkParameters()
        _ = caches.walkingPose(walk, at: t0 + 60)
        _ = caches.walkingPose(walk, at: t0 + 60.5)
        let before: Double = try #require(caches.walks.last).phase(at: t0 + 60.5)
        #expect(Self.apart(before, 0) > 0.2, "the test needs a phase away from the contact pose: \(before)")
        let back = caches.walkingPose(walk, at: t0)
        let restarted = try #require(caches.walks.last)
        #expect(Self.apart(restarted.phase(at: t0), before) < 0.01, "the same point of the step")
        #expect(caches.walkingPose(walk, at: t0 + 1.0 / 30) != back, "moving again at once")
        // Within a second back, the latest pose (frames a little out of order).
        let latest = caches.walkingPose(walk, at: t0 + 2.0 / 30)
        #expect(caches.walkingPose(walk, at: t0 + 1.5 / 30) == latest)
    }

    /// The joints shown around a change from `from` to `to` (the smooth-player research, item 4): `from` started at gait `phase`
    /// 0.2 s before `t0` and drawn a frame before it, the new walk asked for at `t0` (`Caches.walkingPose`), the skeleton shown from 0.1 s before to 0.9 s
    /// after, every `dt` seconds (the frames each pose was drawn from, `Walk.frame(at:)`).
    private static func change(from: WalkParameters, to: WalkParameters, phase: Double, dt: Double) -> [FigureJoints] {
        let t0 = 800_000_000.0
        // The walk starts 0.2 s before the change (its first frame fast-forwards the warm-up; from then on any times give the
        // same frames), is drawn, and is drawn again a frame before the change.
        var caches = RigPoseSource.Caches()
        caches.walks = [RigPoseSource.Walk(parameters: from, firstTime: t0 - 0.2, phase: phase)]
        _ = caches.walkingPose(from, at: t0 - 0.2)
        var same: RigPoseSource.Walk = caches.walks[0]
        var frames: [FigureJoints] = []
        for k in stride(from: Int((0.1 / dt).rounded()), to: 0, by: -1) {
            frames.append(same.frame(at: t0 - Double(k) * dt).figureJoints)
        }
        _ = caches.walkingPose(from, at: t0 - 1.0 / 30)
        _ = caches.walkingPose(to, at: t0)
        var shown: RigPoseSource.Walk = caches.walks[caches.walks.count - 1]
        for k in 0...Int((0.9 / dt).rounded()) {
            frames.append(shown.frame(at: t0 + Double(k) * dt).figureJoints)
        }
        return frames
    }

    /// Over frames `dt` apart: the largest move of the head, hip, a knee, ankle, elbow, wrist or hand from one frame to the next
    /// (PSD px), and the largest change of such a joint's velocity between two consecutive moves (PSD px/s).
    private static func peaks(_ frames: [FigureJoints], dt: Double) -> (step: Double, velocityJump: Double) {
        let points: [[FigureJoints.Point]] = frames.map { j in
            let legs: [FigureJoints.Point] = j.legs.flatMap { [$0.knee, $0.ankle] }
            let arms: [FigureJoints.Point] = j.arms.flatMap { [$0.elbow, $0.wrist, $0.hand] }
            return [j.head, j.hip] + legs + arms
        }
        var step = 0.0
        var jump = 0.0
        for k in 1..<points.count {
            for i in points[k].indices {
                let vx: Double = (points[k][i].x - points[k - 1][i].x) / dt
                let vy: Double = (points[k][i].y - points[k - 1][i].y) / dt
                step = max(step, (vx * vx + vy * vy).squareRoot() * dt)
                guard k >= 2 else { continue }
                let ux: Double = (points[k - 1][i].x - points[k - 2][i].x) / dt
                let uy: Double = (points[k - 1][i].y - points[k - 2][i].y) / dt
                jump = max(jump, ((vx - ux) * (vx - ux) + (vy - uy) * (vy - uy)).squareRoot())
            }
        }
        return (step, jump)
    }

    /// Until 1 November 2026 a new body or spirit replaced the walk in one frame: 13–25 PSD px at the largest joint, a velocity
    /// jump of 4,500–6,200 px/s. tools/figure-rig/app-probe runs the same check on Linux, with the slope too.
    @Test("A new body or spirit blends in over half a second: at 20 moments of the cycle no joint moves more in a frame than the walks' own fastest point, no velocity jumps by more than 600 px/s")
    func newWalkBlendsIn() throws {
        let steady = try #require(RigPoseSource.walk(for: Self.request()))
        let older = try #require(RigPoseSource.walk(for: Self.request(bodyTier: 1)))
        let care = FigurePoseRequest(
            parameters: SceneSamples.parameters(slope: .steady, bodyTier: 0, spirit: SceneConstants.Scene.SpiritByTier.care),
            slopeDegrees: SlopeTier.steady.degrees, time: nil
        )
        let tired = try #require(RigPoseSource.walk(for: care))
        #expect(older != steady && tired != steady && tired.slopeDegrees == steady.slopeDegrees)
        for (from, to) in [(steady, older), (steady, tired)] {
            var own = 0.0
            var moved = 0.0
            var jump = 0.0
            for moment in 0..<20 {
                let phase = Double(moment) / 20
                for walk in [from, to] {
                    own = max(own, Self.peaks(Self.change(from: walk, to: walk, phase: phase, dt: 1.0 / 30), dt: 1.0 / 30).step)
                }
                moved = max(moved, Self.peaks(Self.change(from: from, to: to, phase: phase, dt: 1.0 / 30), dt: 1.0 / 30).step)
                jump = max(jump, Self.peaks(Self.change(from: from, to: to, phase: phase, dt: 1.0 / 240), dt: 1.0 / 240).velocityJump)
            }
            #expect(moved <= own + 0.05, "a joint moves \(moved) px in a frame; the walks' own fastest: \(own) px")
            #expect(jump <= 600, "a velocity jump of \(jump) px/s")
        }
    }

    @Test("The blend starts from the walk shown and ends in the new walk's own pose; a walk not on screen is not blended")
    func blendEnds() throws {
        let t0 = 800_000_000.0
        let older = try #require(RigPoseSource.walk(for: Self.request(bodyTier: 1)))
        var caches = RigPoseSource.Caches()
        caches.walks = [RigPoseSource.Walk(parameters: WalkParameters(), firstTime: t0 - 1.0 / 30, phase: 0.3)]
        _ = caches.walkingPose(WalkParameters(), at: t0 - 1.0 / 30)
        var outgoing: RigPoseSource.Walk = caches.walks[0]
        let carried: Double = outgoing.phase(at: t0)
        let first = caches.walkingPose(older, at: t0)
        let blending: RigPoseSource.Walk = caches.walks[caches.walks.count - 1]
        #expect(blending.blendStart == t0 && blending.blendWeight(at: t0) == 0)
        // At the start, the walk shown (drawn with the new walk's strips: the same layout).
        let shownFrame: FigureRigFrame = outgoing.frame(at: t0)
        #expect(first == blending.rig.pose(shownFrame))
        // After half a second, the new walk's own pose: the walk a fresh source starts at the same phase.
        let later = caches.walkingPose(older, at: t0 + 0.6)
        // (asked at the same times: a rig's first advance fast-forwards its warm-up, so its frames follow from when it started)
        var alone = RigPoseSource.Walk(parameters: older, firstTime: t0, phase: carried)
        _ = alone.pose(at: t0)
        #expect(later == alone.pose(at: t0 + 0.6))
        // A walk last drawn more than `Walk.showing` before: the new walk at once, as before.
        var away = RigPoseSource.Caches()
        _ = away.walkingPose(WalkParameters(), at: t0 - 1)
        let cut = away.walkingPose(older, at: t0)
        var fresh = RigPoseSource.Walk(parameters: older, firstTime: t0, phase: try #require(away.walks.first).phase(at: t0))
        #expect(cut == fresh.pose(at: t0))
    }

    @Test("The caches keep the most recently used walks and stills, no more")
    func bounded() {
        var caches = RigPoseSource.Caches()
        for (index, slope) in [0.0, 5, 11, 18, 3, 7].enumerated() {
            _ = caches.walkingPose(WalkParameters(slopeDegrees: slope), at: 800_000_000 + Double(index))
        }
        #expect(caches.walks.count == RigPoseSource.rigCapacity)
        #expect(caches.walks.last?.parameters.slopeDegrees == 7)
        for phase in 0..<20 {
            _ = caches.stillPose(WalkParameters(), phase: Double(phase) / 20)
        }
        #expect(caches.stills.count == RigPoseSource.stillCapacity)
    }

    @Test("The renderer's table and the rig's boxes are the same PSD")
    func sameBoxes() {
        for part in FigurePart.allCases {
            #expect(FigurePartArt.entry(part).box == part.artBox, "\(part)")
        }
    }

    @Test("A part layer's bounds hold its strips' slices, grown by the reach")
    func layerBounds() throws {
        let placement = FigurePlacement(ground: CGPoint(x: 120, y: 300), heightPoints: 116.8, heightUnits: 1168)
        let strips: [StripPose] = RestPoseProvider.pose.parts.flatMap(\.strips)
        let bounds = try #require(FigurePlacement.bounds(of: strips, under: placement, reachPoints: 0))
        let expected = placement.rect(FigurePartArt.restBounds)
        #expect(isApproximatelyEqual(bounds.minX, expected.minX, tolerance: 1e-9))
        #expect(isApproximatelyEqual(bounds.maxY, expected.maxY, tolerance: 1e-9))
        #expect(isApproximatelyEqual(bounds.width, expected.width, tolerance: 1e-9))
        let grown = try #require(FigurePlacement.bounds(of: strips, under: placement, reachPoints: 0.5))
        #expect(isApproximatelyEqual(grown.minX, bounds.minX - 0.5, tolerance: 1e-9))
        #expect(isApproximatelyEqual(grown.height, bounds.height + 1, tolerance: 1e-9))
        #expect(FigurePlacement.bounds(of: [], under: placement, reachPoints: 0.5) == nil)
    }
}
