import Foundation
import Testing
@testable import FigureRig

/// Figure space's origin (`FigureOrigin`): one rule for the walk and the pose drawn as in the PSD, the ground point under the hip,
/// so a posture change (walking to standing, reading or resting) does not move the figure along the ground. SceneRendering's
/// `RestPoseProvider` draws the drawn pose with `drawnMap`; tools/figure-rig/app-probe and SceneRenderingTests check the drawn
/// pose itself against the walk.
@Suite("Figure origin")
struct FigureOriginTests {

    /// A point of the line the drawn soles stand on (PSD px): midway between their lowest ink, as
    /// tools/watercolor-art/build_figure_parts.py measures it for SceneRendering (`FigurePartArt.groundX`/`groundY`).
    static func drawnSoles() throws -> FigureJoints.Point {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tools/watercolor-art/figure-parts.json"))
        let table = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let ground = try #require(table["ground"] as? [Double])
        try #require(ground.count == 2)
        return FigureJoints.Point(x: ground[0], y: ground[1])
    }

    @Test("the drawn hip is the skeleton's root at rest")
    func drawnHip() {
        #expect(FigureOrigin.drawnHip.x == RigSkeleton.reference.restHip.x * RigSkeleton.unit)
        #expect(FigureOrigin.drawnHip.y == -RigSkeleton.reference.restHip.y * RigSkeleton.unit)
    }

    /// Before 30 October 2026 the drawn pose's origin was the soles' midpoint, which put its hip 43.25 px behind the walk's.
    @Test("walking to the drawn pose: the hip stays over the ground point, the soles' line runs through it", arguments: [-6.0, 0, 11, 18])
    func postureChange(slope: Double) throws {
        let soles = try Self.drawnSoles()
        let map = FigureOrigin.drawnMap(ground: soles, slopeDegrees: slope)
        #expect(map.a == 1 && map.b == 0 && map.c == 0 && map.d == 1, "a move: the drawn pose keeps its paint as drawn")
        let hip = map.apply(x: FigureOrigin.drawnHip.x, y: FigureOrigin.drawnHip.y)
        let ground = map.apply(x: soles.x, y: soles.y)
        #expect(abs(ground.y + ground.x * tan(slope * .pi / 180)) < 1e-9, "the soles' line is the ground through the origin")

        // The walk's still: the settled contact pose (phase 0), as widgets and Reduce Motion draw it.
        let walk = WalkParameters(slopeDegrees: slope)
        var rig = FigureRig(parameters: walk)
        rig.advance(to: Double(FigureRig.warmUpCycles) * walk.cycleDuration)
        let walkHip = rig.joints().hip
        #expect(abs(hip.x - walkHip.x) <= 1, "slope \(slope): the drawn hip at x \(hip.x), the walk's at \(walkHip.x)")
        // The height is the art's: the drawn legs spread wider than the walk's contact pose, so the drawn hip stands lower
        // (about 16–27 px for this body; 48 px at most over the app's bodies and slopes, 54 on Go's downhill, RestPoseProvider).
        let drop = hip.y - walkHip.y
        #expect(drop >= 0 && drop <= 50, "slope \(slope): the drawn hip \(drop) px below the walk's")
    }

    @Test("a slope that is not finite counts as level")
    func notFinite() throws {
        let soles = try Self.drawnSoles()
        let level = FigureOrigin.drawnMap(ground: soles, slopeDegrees: 0)
        #expect(FigureOrigin.drawnMap(ground: soles, slopeDegrees: .nan) == level)
        #expect(FigureOrigin.drawnMap(ground: soles, slopeDegrees: .infinity) == level)
        #expect(level.tx == -FigureOrigin.drawnHip.x && level.ty == -soles.y)
    }
}
