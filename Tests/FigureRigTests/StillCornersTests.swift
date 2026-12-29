import Foundation
import Testing
@testable import FigureRig

/// What a still costs in memory (28 December 2026, `StripLayout.Corners`). The widget draws stills alone, and the system ends a widget at
/// some 30 MB; the corners of two bodies' lattices, all of them worked out and kept, had cost it 29.
struct StillCornersTests {

    /// Every lattice of `body`, by its image.
    private static func lattices(_ body: FigureBody) throws -> [StripLayout.Corners] {
        let slots = try #require(body.slots)
        return (slots.rigidHair + slots.bendingHair).flatMap { slot in slot.images.values.compactMap(\.lattice.corners) }
    }

    @Test("A still keeps no corners, and is the picture a figure that keeps them draws", arguments: ["middle", "old"])
    func aStillKeepsNone(id: String) throws {
        // A body of its own: another test's may have moved.
        let body = try #require(FigureBody.bundled(id))
        let corners = try Self.lattices(body)
        #expect(corners.count > 20)
        let walk = body.walking(WalkParameters(slopeDegrees: 8))

        let walking = FigureRig.settledPose(phase: 0, parameters: walk, stripTolerance: 3, body: body)
        let clip = try #require(FigureClipLibrary.bundled["sit_ground_idle"])
        let seated = FigureActionPlayer.still(of: clip, at: 0, parameters: walk, stripTolerance: 3, body: body)
        #expect(corners.allSatisfy { !$0.areKept })

        // The same two with every corner kept: a rig that walked as long, and the still's frame cut by a figure's layout that moves.
        var rig = FigureRig(parameters: walk, stripTolerance: 3, body: body)
        rig.advance(to: Double(FigureRig.warmUpCycles) * walk.cycleDuration)
        #expect(rig.pose() == walking)
        let (frame, player) = FigureActionPlayer.stillFrame(of: clip, at: 0, parameters: walk, seat: nil, front: 0, stripTolerance: 3, body: body)
        let moving = StripLayout(tolerance: 3, hairBends: true, body: body)
        #expect(FigureActionPlayer.pose(frame, flex: player.parameters.flex, layout: moving, skeleton: player.skeleton) == seated.pose)
        #expect(corners.contains { $0.areKept })
    }

    @Test("The hair bending or not, a body's other lattices are the same ones")
    func theTwoSetsShare() throws {
        let body = try #require(FigureBody.bundled("old"))
        let slots = try #require(body.slots)
        #expect(slots.rigidHair.map(\.slot) == slots.bendingHair.map(\.slot))
        for (rigid, bending) in zip(slots.rigidHair, slots.bendingHair) {
            #expect(rigid.images.keys == bending.images.keys)
            for (name, image) in rigid.images {
                let other = try #require(bending.images[name]).lattice.corners
                #expect((image.lattice.corners === other) == (rigid.slot != .hair), "\(rigid.slot.rawValue) \(name)")
            }
        }
    }
}
