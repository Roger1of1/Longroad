import Foundation
import Testing
@testable import FigureRig

/// The clip format's reader and sampling (clips/FORMAT.md; the lab's `parseClip`, `sampleKeys`, `bezierEase`), and the
/// bundled clips.
@Suite("FigureClip")
struct FigureClipTests {
    static func clip(_ json: String) throws -> FigureClip { try FigureClip(json: Data(json.utf8)) }

    static let minimal = #"{ "format": "longroad-clip", "version": 1, "name": "x", "duration": 1 }"#

    @Test("the bundled clips are the lab's five, read and checked")
    func bundled() throws {
        let library = try FigureClipLibrary.loadBundled()
        #expect(library.names == ["scratch_head", "sit_down", "sit_idle", "stand_up", "stretch"])
        #expect(FigureClipLibrary.bundled == library)
        let sitDown = try #require(library["sit_down"])
        #expect(sitDown.next == "sit_idle" && sitDown.track == .body && sitDown.mode == .override)
        #expect(sitDown.fadeIn == 0.2 && sitDown.fadeOut == 0.3 && sitDown.entry == .stand)
        #expect(sitDown.stageSeat == FigureClip.Seat(x: -0.45, height: 0.75, depth: 1))
        #expect(sitDown.ik[.hip]?.space == .seat && sitDown.ik[.foot0]?.x == nil)
        #expect(library["sit_idle"]?.loop == FigureClip.Loop(start: 0, end: 3.2))
        let scratch = try #require(library["scratch_head"])
        #expect(scratch.track == .gesture && scratch.swaps["hand_near"]?.first?.v == "scratch")
        #expect(scratch.order.first?.v == FigureClip.Arrangement.nearHandFront.rawValue)
        #expect(scratch.ik[.hand0]?.space == .head)
        // Every clip's chain is in the library.
        for clip in library.clips.values { if let next = clip.next { #expect(library[next] != nil, "\(clip.name) → \(next)") } }
    }

    @Test("a clip written out reads back the same")
    func roundTrip() throws {
        for clip in try FigureClipLibrary.loadBundled().clips.values {
            let data = try JSONEncoder().encode(clip)
            #expect(try FigureClip(json: data) == clip, "\(clip.name)")
        }
    }

    @Test("defaults: body track, override, fades 0.3, stand entry, no loop, the mask is every keyed bone")
    func defaults() throws {
        let c = try Self.clip(#"{ "format": "longroad-clip", "version": 1, "name": "x", "duration": 1, "bones": { "uarm0": { "rot": [ { "t": 0, "v": 4 } ] }, "head": { "rot": [ { "t": 0, "v": 1 } ] } } }"#)
        #expect(c.track == .body && c.mode == .override && c.fadeIn == 0.3 && c.fadeOut == 0.3 && c.entry == .stand)
        #expect(c.loop == nil && c.next == nil && c.fps == 30 && c.stageSlope == 0 && c.stageSeat == nil)
        #expect(c.mask == [.uarm0: 1, .head: 1])
    }

    @Test("unknown keys are skipped at every level; part-swap slots are kept as names")
    func unknownKeys() throws {
        let json = #"""
        { "format": "longroad-clip", "version": 1, "name": "wave", "duration": 1.5, "physics": { "hair": 1 },
          "layer": { "track": "gesture", "mask": { "uarm0": 1, "spine2": 0.5 }, "reference": "stand" },
          "fade": { "in": 0.2, "out": 0.4, "curve": "smooth" },
          "exit": { "next": null, "weights": [] },
          "bones": {
            "uarm0": { "rot": [ { "t": 0, "v": 4, "tin": 1 }, { "t": 0.5, "v": 150, "ease": "out", "tout": 0 } ], "scale": [ { "t": 0, "v": 1 } ] },
            "jaw": { "rot": [ { "t": 0, "v": 3 } ] }
          },
          "ik": { "hand0": { "space": "head", "x": [ { "t": 0, "v": 0.1 } ], "weight": [ { "t": 0, "v": 1 } ], "pole": [] },
                  "look": { "space": "head", "weight": [ { "t": 0, "v": 1 } ] } },
          "swaps": { "hand_near": [ { "t": 0.5, "v": "open" } ], "hand_near.open": [ { "t": 0, "v": "wave" } ] },
          "events": [ { "t": 1.1, "name": "canInterrupt", "extra": true } ] }
        """#
        let c = try Self.clip(json)
        #expect(c.track == .gesture && c.fadeIn == 0.2 && c.fadeOut == 0.4)
        #expect(c.mask == [.uarm0: 1])
        #expect(Set(c.bones.keys) == [.uarm0])
        #expect(c.bones[.uarm0] == [.rot: [FigureClip.Key(t: 0, v: 4), FigureClip.Key(t: 0.5, v: 150, ease: .named(.out))]])
        #expect(Set(c.ik.keys) == [.hand0])
        #expect(c.ik[.hand0]?.x?.count == 1 && c.ik[.hand0]?.y == nil)
        #expect(Set(c.swaps.keys) == ["hand_near", "hand_near.open"])
        #expect(c.events == [FigureClip.Event(t: 1.1, name: "canInterrupt")])
        // A version 1.1 file that only adds keys reads too.
        #expect(try Self.clip(Self.minimal.replacingOccurrences(of: #""version": 1"#, with: #""version": 1.1"#)).version == 1.1)
    }

    @Test("another version is refused, clearly")
    func versions() throws {
        for version in ["2", "0", "\"1\""] {
            let json = Self.minimal.replacingOccurrences(of: #""version": 1"#, with: "\"version\": \(version)")
            do {
                _ = try Self.clip(json)
                Issue.record("version \(version) was read")
            } catch let error as FigureClip.FormatError {
                #expect(error.problems.contains { $0.contains("this reader reads version 1") }, "\(error)")
            }
        }
    }

    @Test("what the format forbids is refused, every problem listed (the lab's parseClip cases)")
    func rejects() throws {
        let bad: [(String, String)] = [
            (#""name": "Bad""#, "lower_snake_case"),
            (#""format": "other""#, "format"),
            (#""bones": { "uarm0": { "rot": [ { "t": 0.5, "v": 0 }, { "t": 0.2, "v": 1 } ] } }"#, "increase"),
            (#""bones": { "uarm0": { "rot": [] } }"#, "at least one key"),
            (#""bones": { "uarm0": { "rot": [ { "t": 2, "v": 0 } ] } }"#, "outside"),
            (#""bones": { "uarm0": { "rot": [ { "t": 0, "v": 0, "ease": "bouncy" } ] } }"#, "unknown ease"),
            (#""bones": { "uarm0": { "rot": [ { "t": 0, "v": 0, "ease": [ 1.5, 0, 0.5, 1 ] } ] } }"#, "Bézier"),
            (#""ik": { "hand0": { "space": "seat" } }"#, "weight"),
            (#""ik": { "foot0": { "space": "head", "weight": [ { "t": 0, "v": 1 } ] } }"#, "space"),
            (#""ik": { "hip": { "space": "seat", "weight": [ { "t": 0, "v": 1.5 } ] } }"#, "0..1"),
            (#""order": [ { "t": 0, "v": "sideways" } ]"#, "arrangement"),
            (#""loop": { "start": 0.5, "end": 2 }"#, "loop"),
            (#""layer": { "track": "face" }"#, "layer.track"),
            (#""layer": { "mask": { "uarm0": 2 } }"#, "mask"),
            (#""fade": { "in": -1 }"#, "fade"),
            (#""stage": { "seat": { "x": 0, "height": 1, "depth": 0 } }"#, "seat"),
            (#""events": [ { "t": 0.5, "name": "a" }, { "t": 0.2, "name": "b" } ]"#, "decrease"),
            (#""swaps": { "hand_near": [ { "t": 0 } ] }"#, "name or null"),
        ]
        for (fragment, expected) in bad {
            var json = Self.minimal
            if fragment.hasPrefix(#""name""#) || fragment.hasPrefix(#""format""#) {
                let key = fragment.hasPrefix(#""name""#) ? #""name": "x""# : #""format": "longroad-clip""#
                json = json.replacingOccurrences(of: key, with: fragment)
            } else {
                json = json.replacingOccurrences(of: " }", with: ", \(fragment) }")
            }
            do {
                _ = try Self.clip(json)
                Issue.record("read: \(fragment)")
            } catch let error as FigureClip.FormatError {
                #expect(error.description.contains(expected), "\(fragment): \(error)")
            }
        }
    }

    @Test("easing: keys, smooth tangents without overshoot, Béziers, hold, linear (the lab's test_player cases)")
    func easing() {
        typealias Key = FigureClip.Key
        let keys = [Key(t: 0, v: 0), Key(t: 1, v: 10), Key(t: 2, v: 10.5), Key(t: 3, v: 0)]
        #expect(FigureClip.value(of: keys, at: -1) == 0 && FigureClip.value(of: keys, at: 9) == 0)
        #expect(abs(FigureClip.value(of: keys, at: 1) - 10) < 1e-12)
        for k in 0...300 {
            let v = FigureClip.value(of: keys, at: Double(k) / 100)
            #expect(v >= -1e-9 && v <= 10.5 + 1e-9, "overshoot at \(Double(k) / 100): \(v)")
        }
        let rising = [Key(t: 0, v: 0), Key(t: 1, v: 5), Key(t: 2, v: 10)]
        #expect(FigureClip.value(of: rising, at: 1.01) - FigureClip.value(of: rising, at: 0.99) > 0.05, "stops at a breakdown")
        #expect(abs(FigureClip.bezier(0.42, 0, 0.58, 1, 0.5) - 0.5) < 1e-6)
        #expect(abs(FigureClip.bezier(0.42, 0, 0.58, 1, 0)) < 1e-9 && abs(FigureClip.bezier(0.42, 0, 0.58, 1, 1) - 1) < 1e-9)
        let back = FigureClip.Ease.Preset.backOut.controlPoints
        #expect(FigureClip.bezier(back.x1, back.y1, back.x2, back.y2, 0.6) > 1, "backOut overshoots")
        let backIn = FigureClip.Ease.Preset.backIn.controlPoints
        #expect(FigureClip.bezier(backIn.x1, backIn.y1, backIn.x2, backIn.y2, 0.3) < 0, "backIn pulls back first")
        #expect(FigureClip.value(of: [Key(t: 0, v: 1, ease: .hold), Key(t: 1, v: 2)], at: 0.99) == 1)
        #expect(abs(FigureClip.value(of: [Key(t: 0, v: 1, ease: .linear), Key(t: 1, v: 2)], at: 0.25) - 1.25) < 1e-12)
        let cubic = [Key(t: 0, v: 0, ease: .cubicBezier(x1: 0.42, y1: 0, x2: 0.58, y2: 1)), Key(t: 2, v: 4)]
        #expect(abs(FigureClip.value(of: cubic, at: 1) - 2) < 1e-6)
        // Step tracks: nil before the first key, then the last key at or before t.
        let steps = [FigureClip.StepKey(t: 0.5, v: "open"), FigureClip.StepKey(t: 1, v: nil)]
        #expect(FigureClip.value(of: steps, at: 0.4) == nil)
        #expect(FigureClip.value(of: steps, at: 0.5) == "open")
        #expect(FigureClip.value(of: steps, at: 2) == nil)
    }
}
