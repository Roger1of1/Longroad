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

    @Test("a clock's interval asked of the system: 1/30 s exactly 30, 2/30 s exactly 15, nothing for the still")
    func rateForInterval() {
        #expect(FigurePlayback.FrameRate.every(1.0 / 30) == .exactly(30))
        #expect(FigurePlayback.FrameRate.every(2.0 / 30) == .exactly(15))
        for interval in [nil, 0, -1, Double.infinity, Double.nan] as [Double?] {
            #expect(FigurePlayback.FrameRate.every(interval) == nil, "\(String(describing: interval))")
        }
    }

    @Test("the Metal player's calls: the link starts when everything is ready, anchors its clock, holds a frame that may stop, and runs again on a change")
    func loop() throws {
        typealias Loop = FigurePlaybackLoop<Int>
        var loop = Loop()
        let start = Loop.Now(host: 100, wall: 800_000_000)
        // Mutating calls are made outside the expectations (a macro's operands are immutable).
        func update(_ changed: Bool, active: Bool = true, covered: Bool = false, inSight: Bool = true, animating: Bool = true,
                    at now: Loop.Now) -> Bool {
            loop.update(sceneChanged: changed, isActive: active, isCovered: covered, isInViewport: inSight, isAnimating: animating, at: now)
        }
        var runs = loop.windowChanged(inWindow: true, at: start)
        #expect(!runs, "in a window, the app not active yet")
        runs = update(true, at: start)
        #expect(!runs, "the renderer is not ready yet")
        let idle = loop.frame(atTarget: 100)
        #expect(idle == nil, "nothing is posed while the link does not run")
        runs = loop.prepared(true, at: start)
        #expect(runs, "ready: the link runs")
        let anchored: Double = 800_000_000 - 100
        #expect(loop.clock.offset == anchored, "anchored when it started")
        let firstFrame = loop.frame(atTarget: 100 + 1.0 / 30)
        let first = try #require(firstFrame)
        #expect(abs(first.time - (800_000_000 + 1.0 / 30)) < 1e-6 && !first.resumesHold)
        #expect(loop.needsDraw(1))
        runs = loop.finish(1, drawn: true, mayStop: false, at: start)
        #expect(runs, "a moving frame: the link runs on")
        #expect(!loop.needsDraw(1), "the same frame is not encoded twice")
        // A frame skipped for want of a buffer or a drawable is drawn next time and never holds.
        runs = loop.finish(2, drawn: false, mayStop: true, at: start)
        #expect(runs && loop.needsDraw(2) && !loop.gate.holds)
        // A frame that may stop holds: the link pauses until something changes; an update that changes nothing keeps the hold.
        _ = loop.frame(atTarget: 100 + 2.0 / 30)
        runs = loop.finish(2, drawn: true, mayStop: true, at: start)
        let whileHeld = loop.frame(atTarget: 100 + 3.0 / 30)
        #expect(!runs && loop.gate.holds && whileHeld == nil)
        runs = update(false, at: start)
        #expect(!runs, "nothing changed: still held")
        // The scene changes while the frame holds in sight: the link runs again from a new reading of the clocks, and its first
        // frame, once, follows the held one.
        let later = Loop.Now(host: 110, wall: 800_000_012)
        runs = update(true, at: later)
        #expect(runs)
        let reread: Double = 800_000_012 - 110
        #expect(loop.clock.offset == reread, "a new reading more than a second off the mapping is taken")
        let resumedFrame = loop.frame(atTarget: 110 + 1.0 / 30)
        let resumed = try #require(resumedFrame)
        let nextFrame = loop.frame(atTarget: 110 + 2.0 / 30)
        let next = try #require(nextFrame)
        #expect(resumed.resumesHold && !next.resumesHold, "said once")
        // Held, then scrolled out of sight: back in sight with a new scene, the frame does not follow a hold seen on screen.
        runs = loop.finish(3, drawn: true, mayStop: true, at: later)
        #expect(!runs)
        runs = update(false, inSight: false, at: later)
        #expect(!runs)
        runs = update(true, at: later)
        let afterSightFrame = loop.frame(atTarget: 110 + 3.0 / 30)
        let afterSight = try #require(afterSightFrame)
        #expect(runs && !afterSight.resumesHold)
        // Back from the background: the frame on screen is drawn again (the layer may have let it go).
        runs = loop.finish(4, drawn: true, mayStop: false, at: later)
        runs = update(false, active: false, at: later)
        #expect(!runs)
        runs = update(false, at: later)
        #expect(runs && loop.needsDraw(4))
        // Out of a window and back, and a resize: a fresh frame each time.
        runs = loop.finish(4, drawn: true, mayStop: false, at: later)
        let outOfWindow = loop.windowChanged(inWindow: false, at: later)
        let backInWindow = loop.windowChanged(inWindow: true, at: later)
        #expect(!outOfWindow && backInWindow && loop.needsDraw(4))
        runs = loop.finish(4, drawn: true, mayStop: false, at: later)
        runs = loop.resized(at: later)
        #expect(runs && loop.needsDraw(4))
        // A sheet over the picture, critically hot, the renderer gone: paused.
        runs = update(false, covered: true, at: later)
        #expect(!runs)
        runs = update(false, animating: false, at: later)
        #expect(!runs)
        runs = update(false, at: later)
        #expect(runs)
        runs = loop.prepared(false, at: later)
        #expect(!runs)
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
