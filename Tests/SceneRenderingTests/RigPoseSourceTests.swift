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
        slope: SlopeTier = .gentle, bodyTier: Int = 0, posture: Posture = .walking, time: TimeInterval? = nil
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
                #expect(walk.headPitchDegrees == parameters.spirit.headPitchDegrees)
                #expect(walk.footLift == parameters.spirit.footLift)
                #expect(walk.cadenceScale == parameters.spirit.cadenceScale)
                #expect(walk.slopeDegrees == slope.degrees)
                #expect(walk.gait == .c && walk.loopSeconds == nil && walk.secondary)
            }
        }
        // The lab's rows are the spec's tables: the young body on a gentle Steady day is the rig's own normal walk.
        #expect(RigPoseSource.walk(for: Self.request()) == WalkParameters())
    }

    @Test("Values out of range are clamped; values that are not finite take the level body's or Steady's")
    func clamping() throws {
        let parameters = SceneParameters(
            slopeTier: .gentle, position: 0.5, projectedPosition: nil, weather: nil,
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

    @Test("Standing, running, reading and resting keep the drawn pose (the reading book included)")
    func otherPostures() {
        let source = RigPoseSource()
        let drawn: FigurePose = RestPoseProvider.pose(slopeDegrees: SlopeTier.gentle.degrees)
        for posture in [Posture.standing, .running, .reading, .resting] {
            #expect(RigPoseSource.walk(for: Self.request(posture: posture)) == nil, "\(posture)")
            #expect(source.pose(for: Self.request(posture: posture, time: 12)) == drawn, "\(posture)")
            #expect(source.pose(for: Self.request(posture: posture)) == drawn, "\(posture)")
        }
    }

    /// Until 30 October 2026 the drawn pose's origin was midway between its soles, its hip 43.25 PSD px behind the walk's: about
    /// 4 pt on Home at every posture change (the figure-animation handoff). tools/figure-rig/app-probe runs the same check on Linux.
    @Test("A posture change keeps the hip over the ground point and the drawn soles on the ground through it")
    func postureChangeKeepsTheHip() throws {
        let soles = FigureJoints.Point(x: FigurePartArt.groundX, y: FigurePartArt.groundY)
        var drops: [Double] = []
        for slope in SlopeTier.allCases {
            let tangent: Double = tan(slope.degrees * .pi / 180)
            for tier in 0..<5 {
                let walk = try #require(RigPoseSource.walk(for: Self.request(slope: slope, bodyTier: tier)))
                var rig = FigureRig(parameters: walk, stripTolerance: RigPoseSource.stripTolerance)
                rig.advance(to: (Double(FigureRig.warmUpCycles) + RigPoseSource.stillPhase) * walk.cycleDuration)
                let walkHip: FigureJoints.Point = rig.joints().hip
                let drawn = RigPoseSource().pose(for: Self.request(slope: slope, bodyTier: tier, posture: .standing))
                let hip = try Self.placed(FigureOrigin.drawnHip, by: drawn, part: .torso)
                let ground = try Self.placed(soles, by: drawn, part: .shoeNear)
                #expect(abs(walkHip.x) < 1e-9, "\(slope) tier \(tier): the walk's hip over its origin")
                #expect(abs(hip.x - walkHip.x) <= 1, "\(slope) tier \(tier): the drawn hip at x \(hip.x), the walk's at \(walkHip.x)")
                #expect(abs(ground.y + ground.x * tangent) < 1e-9, "\(slope) tier \(tier): the soles' line through the origin")
                drops.append(hip.y - walkHip.y)
            }
        }
        // The height is the art's (RestPoseProvider): the drawn hip stands 16–48 px below the walk's still.
        #expect(drops.allSatisfy { $0 >= 0 && $0 <= 50 }, "\(drops)")
    }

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
            phase: RigPoseSource.stillPhase, parameters: WalkParameters(), stripTolerance: RigPoseSource.stripTolerance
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
        let fromRest = FigureRig(parameters: WalkParameters(), stripTolerance: RigPoseSource.stripTolerance, time: t0).pose()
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
        let care = try #require(RigPoseSource.walk(for: Self.request(slope: .uphill, bodyTier: 2)))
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
