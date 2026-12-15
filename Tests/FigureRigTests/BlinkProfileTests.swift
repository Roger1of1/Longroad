import Foundation
import Testing
@testable import FigureRig

/// The heavy blink profile (14 November 2026, the action pruning: a tired body's blinks; `FigureActionPlayer.BlinkProfile`): longer
/// blinks that close fast and open slowly, now and then the lid held half closed, on the same seeded schedule as the normal ones;
/// changed live on a player and on a stage (whose options are fixed when it is made), kept by `reset()`, deterministic. The lab's
/// `blinkProfile` matches it step for step (`ClipGoldenTests`, sequence `opt_heavy_blinks`).
@Suite("The heavy blink profile")
struct BlinkProfileTests {
    /// A blink as seen at 240 Hz: the step it starts at and the eyes at each of its steps.
    struct Blink {
        var start: Int
        var eyes: [String] = []
        var seconds: Double { Double(eyes.count) / FigureActionPlayer.stepRate }
        var closed: Double { Double(eyes.filter { $0 == Automatic.eyesClosed }.count) / FigureActionPlayer.stepRate }
        /// Half closed before the lid first closes, and after it last opens (s).
        var before: Double { Double(eyes.firstIndex(of: Automatic.eyesClosed) ?? 0) / FigureActionPlayer.stepRate }
        var after: Double { Double(eyes.count - 1 - (eyes.lastIndex(of: Automatic.eyesClosed) ?? eyes.count - 1)) / FigureActionPlayer.stepRate }
    }

    /// The eyes (`features` in the first PSD's names) at every 1/240 s step for `seconds`, standing, with `change` applied at a step.
    static func eyes(_ options: FigureActionPlayer.Options = .init(), seconds: Double = 60, seed: UInt32 = 3,
                     change: (step: Int, to: FigureActionPlayer.BlinkProfile)? = nil) -> [String?] {
        var player = FigureActionPlayer(clips: FigureClipLibrary(), seed: seed, options: options)
        var out: [String?] = []
        for k in 0..<Int(seconds * FigureActionPlayer.stepRate) {
            if let change, k == change.step { player.setBlinkProfile(change.to) }
            player.update(by: 1 / FigureActionPlayer.stepRate)
            out.append(player.attachments["features"])
        }
        return out
    }

    static func blinks(_ eyes: [String?]) -> [Blink] {
        var out: [Blink] = []
        var open = true
        for (k, e) in eyes.enumerated() {
            guard let e else { open = true; continue }
            if open { out.append(Blink(start: k)); open = false }
            out[out.count - 1].eyes.append(e)
        }
        return out
    }

    @Test("normal is the default and as before; heavy blinks last 0.24–0.36 s, closed for longer, and reopen slowly")
    func heavyBlinks() {
        let normal = Self.eyes(), plain = Self.eyes(.init(blinkProfile: .normal))
        #expect(plain == normal)
        #expect(FigureActionPlayer.Options().blinkProfile == .normal && FigureActionPlayer().blinkProfile == .normal)
        let even = Self.blinks(normal), heavy = Self.blinks(Self.eyes(.init(blinkProfile: .heavy)))
        #expect(even.allSatisfy { $0.seconds <= 0.151 }, "normal blinks stay 0.10–0.15 s")
        #expect(heavy.count >= 8, "\(heavy.count) heavy blinks in a minute")
        var held = 0
        for b in heavy {
            // Closed for 0.40 of 0.24–0.36 s, against 0.04–0.06 s; half closed for its first 15 % and at least its last 45 %.
            #expect(b.closed >= 0.095 && b.closed <= 0.145, "closed for \(b.closed) s")
            #expect(b.before <= 0.36 * 0.15 + 1e-9, "half closed \(b.before) s before closing")
            #expect(b.after >= 0.24 * 0.45 - 0.01, "half closed \(b.after) s after opening")
            if b.after > 0.36 * 0.45 + 0.01 {
                held += 1
                #expect(b.after >= 0.6 + 0.24 * 0.45 - 0.01 && b.after <= 1.2 + 0.36 * 0.45 + 0.01, "a half-lid hold of \(b.after) s")
            }
        }
        // Now and then: some blinks hold the half lid, most do not.
        #expect(held >= 1 && held * 2 <= heavy.count, "\(held) holds in \(heavy.count) blinks")
        // The same seed and calls give the same eyes; another seed other ones.
        #expect(Self.eyes(.init(blinkProfile: .heavy)) == Self.eyes(.init(blinkProfile: .heavy)))
        #expect(Self.eyes(.init(blinkProfile: .heavy), seed: 4) != Self.eyes(.init(blinkProfile: .heavy)))
    }

    @Test("set on a live player: the blinks before are the normal ones, every blink that starts after it is heavy; reset keeps it")
    func liveChange() {
        let step = 20 * Int(FigureActionPlayer.stepRate)
        let normal = Self.eyes(), switched = Self.eyes(change: (step, .heavy))
        #expect(Array(switched[..<step]) == Array(normal[..<step]))
        let after = Self.blinks(switched).filter { $0.start > step + Int(FigureActionPlayer.stepRate) }
        #expect(!after.isEmpty && after.allSatisfy { $0.seconds >= 0.239 }, "\(after.map(\.seconds))")
        // And back: blinks starting after the change back are normal again.
        let back = Self.eyes(.init(blinkProfile: .heavy), change: (step, .normal))
        #expect(Self.blinks(back).filter { $0.start > step + 2 * Int(FigureActionPlayer.stepRate) }.allSatisfy { $0.seconds <= 0.151 })
        var player = FigureActionPlayer(clips: FigureClipLibrary(), seed: 3)
        player.setBlinkProfile(.heavy)
        player.update(by: 5)
        player.reset()
        #expect(player.blinkProfile == .heavy)
        // Off (Options.blinks false), no profile blinks.
        #expect(Self.eyes(.init(blinks: false, blinkProfile: .heavy), seconds: 10).allSatisfy { $0 == nil })
    }

    @Test("a stage's setter reaches its running player, on every program, and the stage's blinks follow it")
    func stage() throws {
        let t0 = 800_000_000.0
        var stage = FigureActionStage(program: .posture(ActionStageTests.breathing, triggers: nil), seed: 5, time: t0)
        #expect(stage.blinkProfile == .normal)
        stage.setBlinkProfile(.heavy)
        #expect(stage.blinkProfile == .heavy && stage.engine.blinkProfile == .heavy)
        var last: String?
        var blinkFrames = 0, blinks = 0
        ActionStageTests.play(&stage, seconds: 40) { _, s in
            let e = s.engine.attachments["features"]
            if e != nil { blinkFrames += 1; if last == nil { blinks += 1 } }
            last = e
        }
        let heavy = Double(blinkFrames) / Double(max(blinks, 1))
        // At 30 fps a normal blink shows in at most 5 frames; a heavy one in 8 or more on average.
        #expect(blinks >= 5 && heavy >= 7, "\(blinks) blinks, \(heavy) frames each")
        // The director program: its player is the director's.
        // Typed, so that `#require` unwraps: passed straight to the optional parameter it checked nothing (the compiler said so).
        let states: FigureStates = try #require(FigureStates.bundled)
        var director = FigureActionStage(program: .director, states: states, time: t0)
        director.setBlinkProfile(.heavy)
        #expect(director.blinkProfile == .heavy)
        // The other programs too (a clip program's player).
        var clip = FigureActionStage(program: .clip("idle_breathe"), time: t0)
        clip.setBlinkProfile(.heavy)
        #expect(clip.blinkProfile == .heavy)
    }
}
