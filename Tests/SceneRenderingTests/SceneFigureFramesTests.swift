import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The drawn figure's frames as the Mac decodes and keeps them (which drawing shows when is `SceneFrameReelsTests`' and
/// `SceneRoadTests`').
@Suite("The drawn figure's decoded frames")
struct SceneFigureFramesTests {

    private static let table: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("App/DrawnHome/drawn-home.json")

    @Test("in the background and when memory is short the drawing on screen stays and the others go, and he walks on (26 December 2026)")
    func keepOnlyLast() throws {
        let frames: SceneFigureFrames = try #require(SceneFigureFrames.load(table: Self.table))
        let player = SceneFigurePlayer()
        let walking = SceneFrameState(posture: .walking, band: .steady, recovering: false)
        let start: TimeInterval = 800_000_000
        let walks: (Int) -> Bool = { tick in
            frames.shot(walking, age: .child, player: player, time: start + Double(tick) / 30) != nil
        }
        #expect((0..<20).allSatisfy(walks))
        #expect(frames.kept >= 20)
        frames.keepOnlyLast()
        // The next two may have been in the queue's hands.
        #expect(frames.kept >= 1 && frames.kept <= 1 + SceneFigureFrames.ahead)
        #expect((20..<40).allSatisfy(walks))
    }
}
