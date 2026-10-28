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
        for posture in [Posture.standing, .running, .reading, .resting] {
            #expect(RigPoseSource.walk(for: Self.request(posture: posture)) == nil, "\(posture)")
            #expect(source.pose(for: Self.request(posture: posture, time: 12)) == RestPoseProvider.pose, "\(posture)")
            #expect(source.pose(for: Self.request(posture: posture)) == RestPoseProvider.pose, "\(posture)")
        }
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
