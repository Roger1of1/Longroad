import CoreGraphics
import FigureRig
import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The drawn figure (D-UI-21's prototype, 16 November 2026): the child's bank in the package's resources, read and decoded as the
/// app reads it (`DrawnFrameBank`), and the pose source's drawn frames (`RigPoseSource.drawnFrame(for:schedule:)`) through a walk
/// that sits down to rest. FigureRigTests' `DrawnFramesTests` hold the format, the schedule and the playhead on Linux.
@Suite("Drawn frames: the bank and the pose source")
struct DrawnFrameBankTests {
    private static let t0 = 3_000.0

    private static func request(posture: Posture, time: TimeInterval) -> FigurePoseRequest {
        FigurePoseRequest(parameters: SceneSamples.parameters(slope: .flat, bodyTier: 0, posture: posture), slopeDegrees: 0, time: time)
    }

    @Test("the bundled bank reads, every drawing decodes at its manifest's size, and sits in its canvas about the anchor")
    func bundled() throws {
        let bank: DrawnFrameBank = try DrawnFrameBank.read().get()
        #expect(DrawnFrameBank.reference != nil, "the bank the figure layer draws from")
        let clips: [FigureFrameBank.Clip] = bank.schedule.bank.clips
        #expect(clips.map(\.rigClip) == ["sit_ground_down", "sit_ground_idle", "sit_ground_up"])
        for (c, clip) in clips.enumerated() {
            for (k, drawing) in clip.drawings.enumerated() {
                let frame: DrawnFigureFrame = try #require(bank.frame(FigureFrameSchedule.Drawing(clip: c, index: k)), "\(drawing.file)")
                #expect(frame.image.width == drawing.width && frame.image.height == drawing.height, "\(drawing.file)")
                #expect(frame.rect.minX == Double(drawing.x) - clip.anchorX && frame.rect.minY == Double(drawing.y) - clip.anchorY)
                #expect(frame.rect.maxY <= Double(clip.canvasHeight) - clip.anchorY, "\(drawing.file) inside its canvas")
                #expect(frame.pixelsPerUnit == clip.pixelsPerUnit)
            }
        }
        #expect(bank.frame(FigureFrameSchedule.Drawing(clip: 9, index: 0)) == nil, "no such clip")
    }

    @Test("decoded ahead: on in a clip, round a loop, into the next clip")
    func ahead() {
        func clip(_ name: String, _ rig: String, count: Int, loops: Bool) -> FigureFrameBank.Clip {
            let drawings: [FigureFrameBank.Drawing] = (0..<count).map { FigureFrameBank.Drawing(file: "\(name)\($0).webp", x: 0, y: 0, width: 1, height: 1) }
            return FigureFrameBank.Clip(
                name: name, rigClip: rig, from: 0, to: Double(count) / 15, loops: loops, rate: 15, canvasWidth: 2, canvasHeight: 2,
                anchorX: 1, anchorY: 2, pixelsPerUnit: 0.3, drawings: drawings
            )
        }
        let bank = FigureFrameBank(body: "reference", clips: [
            clip("down", "sit_ground_down", count: 4, loops: false), clip("rest", "sit_ground_idle", count: 2, loops: true),
        ])
        typealias D = FigureFrameSchedule.Drawing
        #expect(DrawnFrameBank.ahead(of: D(clip: 0, index: 0), in: bank, count: 3) == [D(clip: 0, index: 1), D(clip: 0, index: 2), D(clip: 0, index: 3)])
        #expect(DrawnFrameBank.ahead(of: D(clip: 0, index: 3), in: bank, count: 3) == [D(clip: 1, index: 0), D(clip: 1, index: 1)])
        #expect(DrawnFrameBank.ahead(of: D(clip: 1, index: 1), in: bank, count: 3) == [D(clip: 1, index: 0)], "round the loop, once")
    }

    @Test("the pose source: no drawn frame while the figure walks, the seat's drawings once the stage sits down alone, the rig after")
    func poseSource() throws {
        let bank: DrawnFrameBank = try DrawnFrameBank.read().get()
        let source = RigPoseSource(triggers: FigurePoseSources.triggers)
        var seen: [FigureFrameSchedule.Drawing?] = []
        // Walking 2 s, resting 30 s, walking 8 s, at 30 frames a second.
        let script: [(Posture, Int)] = [(.walking, 60), (.resting, 900), (.walking, 240)]
        var k = 0
        for (posture, frames) in script {
            for _ in 0..<frames {
                let asked: FigurePoseRequest = Self.request(posture: posture, time: Self.t0 + Double(k) / 30)
                _ = source.pose(for: asked)
                seen.append(source.drawnFrame(for: asked, schedule: bank.schedule))
                k += 1
            }
        }
        #expect(seen.prefix(60).allSatisfy { $0 == nil }, "the walk is the rig's")
        let clips: [Int] = seen.compactMap { $0?.clip }
        var order: [Int] = []
        for c in clips where order.last != c { order.append(c) }
        #expect(order == [0, 1, 2], "the lowering, the rest, the rise: \(order)")
        #expect(seen.suffix(60).allSatisfy { $0 == nil }, "walking on is the rig's")
        // A request not drawn now (a still, another time) has none.
        #expect(source.drawnFrame(for: Self.request(posture: .resting, time: Self.t0 + 1), schedule: bank.schedule) == nil)
        #expect(source.drawnFrame(for: FigurePoseRequest(parameters: SceneSamples.parameters(posture: .resting), slopeDegrees: 0, time: nil),
                                  schedule: bank.schedule) == nil)
    }
}
