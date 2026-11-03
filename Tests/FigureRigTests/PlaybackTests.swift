import Foundation
import Testing
@testable import FigureRig

/// The moving figure's playback on a display link (`FigurePlayback`, the GPU mesh plan's phase P2): the frame rate asked for, the
/// host clock mapped onto the scene clock, the pause rules and the redraw check. Pure; SceneRendering's `FigureMetalView` applies
/// them on the device.
@Suite("FigureRig playback")
struct PlaybackTests {

    @Test("Roger's cap asked of the system: exactly 30 frames a second")
    func frameRate() {
        let cap = FigurePlayback.FrameRate.exactly(30)
        #expect(cap.minimum == 30 && cap.maximum == 30 && cap.preferred == 30)
    }

    @Test("a frame is posed at its target time on the scene clock, which follows the host clock and never goes back")
    func clock() throws {
        var clock = FigurePlaybackClock()
        let early: Double? = clock.time(atTarget: 10)
        #expect(early == nil, "not anchored yet")
        clock.anchor(host: 100, wall: 800_000_000)
        let firstTime: Double? = clock.time(atTarget: 100 + 1.0 / 30)
        let first = try #require(firstTime)
        #expect(abs(first - (800_000_000 + 1.0 / 30)) < 1e-6)
        let secondTime: Double? = clock.time(atTarget: 100 + 2.0 / 30)
        let second = try #require(secondTime)
        #expect(abs(second - first - 1.0 / 30) < 1e-6, "the host clock's spacing, whatever the wall clock does")
        let earlier: Double? = clock.time(atTarget: 100)
        #expect(earlier == second, "an earlier target gives the last time again")
        let notFinite: Double? = clock.time(atTarget: .nan)
        #expect(notFinite == nil)
    }

    @Test("a resume keeps the mapping through a small correction of the wall clock and takes a large one")
    func resume() {
        var clock = FigurePlaybackClock()
        clock.anchor(host: 100, wall: 1_000)
        _ = clock.time(atTarget: 101)
        // Paused 20 s; meanwhile the network corrected the wall clock by −0.4 s.
        clock.anchor(host: 121, wall: 1_020.6)
        #expect(clock.offset == 900)
        let kept: Double? = clock.time(atTarget: 121.5)
        #expect(kept == 1_021.5)
        // The device slept for an hour (the host clock stood still meanwhile): the new reading is taken.
        clock.anchor(host: 122, wall: 4_622)
        #expect(clock.offset == 4_500)
        let slept: Double? = clock.time(atTarget: 122.5)
        #expect(slept == 4_622.5)
        // The clock was set back an hour: taken too, once, earlier than before (the pose source starts the walk again).
        clock.anchor(host: 123, wall: 1_023)
        let setBack: Double? = clock.time(atTarget: 123.5)
        #expect(setBack == 1_023.5)
        clock.anchor(host: .infinity, wall: 0)
        #expect(clock.offset == 900, "a reading that is not finite is ignored")
    }

    @Test("the link runs only while the app is active, the picture uncovered and in sight, the view in a window, the renderer ready and the frame not holding")
    func gate() {
        var gate = FigurePlaybackGate()
        #expect(!gate.runs)
        gate.isActive = true
        gate.isInWindow = true
        gate.isReady = true
        #expect(gate.runs)
        for change in [\FigurePlaybackGate.isCovered, \.holds] {
            var g = gate
            g[keyPath: change] = true
            #expect(!g.runs)
            #expect(FigurePlaybackGate.resumes(from: g, to: gate))
            #expect(!FigurePlaybackGate.resumes(from: gate, to: g))
        }
        for change in [\FigurePlaybackGate.isActive, \.isInViewport, \.isInWindow, \.isReady, \.isAnimating] {
            var g = gate
            g[keyPath: change] = false
            #expect(!g.runs)
        }
        #expect(!FigurePlaybackGate.resumes(from: gate, to: gate))
    }

    @Test("a frame after a hold in sight resumes it; after a hold out of sight, or with no hold, it does not")
    func resumesHold() {
        var running = FigurePlaybackGate()
        running.isActive = true
        running.isInWindow = true
        running.isReady = true
        var held = running
        held.holds = true
        #expect(FigurePlaybackGate.resumesHold(from: held, to: running), "the scene changed while the frame held in sight")
        #expect(!FigurePlaybackGate.resumesHold(from: running, to: running), "no hold")
        var hidden = held
        hidden.isActive = false
        #expect(!FigurePlaybackGate.resumesHold(from: hidden, to: running), "held while the app was not active")
        var covered = held
        covered.isCovered = true
        #expect(!FigurePlaybackGate.resumesHold(from: covered, to: running), "held under a sheet")
        var stillHidden = running
        stillHidden.isInViewport = false
        #expect(!FigurePlaybackGate.resumesHold(from: held, to: stillHidden), "the link does not run yet")
    }

    @Test("a frame equal to the last one drawn is not drawn again; a skipped frame is")
    func redraw() {
        var redraw = FigureRedraw<[Int]>()
        #expect(redraw.needsDraw([1]))
        #expect(redraw.needsDraw([1]), "not drawn yet: still needed")
        redraw.drew([1])
        #expect(!redraw.needsDraw([1]))
        #expect(redraw.needsDraw([2]))
        redraw.forget()
        #expect(redraw.needsDraw([1]))
    }
}
