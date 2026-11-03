import Foundation
import Testing
@testable import FigureRig

/// What `main`'s first port of the clip reader refused beyond the lab's `parseClip` (merged into this reader on 31 October
/// 2026, `claude/animation-main`): numbers that are not finite or too large, a stage slope of 90° or more, events the schema
/// does not name, an event's data that is not an object, a title that is not text. The lab's own cases, the easing, the
/// random numbers and the kinematics are in `FigureClipTests` and `ActionPlayerTests`.
@Suite("FigureClip: values out of range")
struct ClipFormatTests {
    /// The smallest clip (version 3 when asked), with the keys of `extra` (JSON members) set over it.
    static func clip(_ extra: String = "", version: Int = 1) throws -> FigureClip {
        var object: [String: Any] = ["format": "longroad-clip", "version": version, "name": "x", "duration": 1]
        let members = try JSONSerialization.jsonObject(with: Data("{ \(extra) }".utf8)) as! [String: Any]
        object.merge(members) { _, new in new }
        return try FigureClip(json: try JSONSerialization.data(withJSONObject: object))
    }

    @Test("refuses numbers that are not finite or too large, steep stages, unknown events, odd event data, a title that is not text",
          arguments: [
              #""bones": { "uarm0": { "rot": [ { "t": 0, "v": 1e7 } ] } }"#, #""duration": 1e300"#, #""fps": 1e9"#,
              #""fade": { "in": 1e7 }"#, #""stage": { "slope": 95 }"#, #""stage": { "slope": -90 }"#,
              #""stage": { "seat": { "x": 1e9, "height": 0.7, "depth": 1 } }"#,
              #""bones": { "uarm0": { "rot": [ { "t": 0, "v": 0, "ease": [0.5, 1e9, 0.5, 1] } ] } }"#,
              #""events": [ { "t": 0, "name": "jump" } ]"#, #""events": [ { "t": 0, "name": "xsound" } ]"#,
              #""events": [ { "t": 0, "name": "xSound", "data": 3 } ]"#, #""title": 3"#, #""note": [ "a" ]"#,
              #""version": 6"#, #""loop": { "start": 0, "end": 1, "cyclic": 1 }"#,
          ])
    func refuses(_ extra: String) {
        #expect(throws: FigureClip.FormatError.self, "\(extra)") { try Self.clip(extra) }
    }

    @Test("version 2 and 3 keys: slopes and spring fields too large are refused")
    func laterVersions() {
        for extra in [#""bones": { "uarm0": { "rot": [ { "t": 0, "v": 0, "tout": 1e7 } ] } }"#, #""springs": { "head": { "gain": 1e7 } }"#,
                      #""exit": { "next": [ { "name": "a", "weight": 1e9 } ] }"#] {
            #expect(throws: FigureClip.FormatError.self, "\(extra)") { try Self.clip(extra, version: 3) }
        }
    }

    @Test("refuses JSON that is not a clip, and lists every problem it finds")
    func problems() throws {
        for text in ["[]", "3", #"{ "format": "longroad-clip", "version": 1, "name": "x", "duration": 1e999 }"#, "{"] {
            #expect(throws: FigureClip.FormatError.self, "\(text)") { try FigureClip(json: Data(text.utf8)) }
        }
        do {
            _ = try Self.clip(#""fps": -1, "fade": { "out": -2 }, "events": [ { "t": 9, "name": "contact" } ]"#)
            Issue.record("accepted a broken clip")
        } catch let error as FigureClip.FormatError {
            #expect(error.clip == "x" && error.problems.count == 3, "\(error)")
        }
        // Custom events: x, a capital, letters and digits; data an object.
        let custom = try Self.clip(#""events": [ { "t": 0, "name": "xSound2", "data": { "cue": "a" } } ]"#)
        #expect(custom.events.map(\.name) == ["xSound2"])
        // The largest values allowed still read, and every bundled clip stays within them.
        _ = try Self.clip(#""duration": 1000000, "stage": { "slope": 89.9 }, "bones": { "uarm0": { "rot": [ { "t": 0, "v": -1000000 } ] } }"#)
        #expect(try FigureClipLibrary.loadBundled().clips.count == FigureClipLibrary.bundled.clips.count)
    }

    @Test("draw-order arrangements move parts to just after the hair, every part once")
    func arrangements() {
        let order = FigureSkin.drawOrder.map(\.rawValue)
        let front = ArtSet.order(order, FigureClip.Arrangement.nearArmFront.move.asList)
        #expect(front.count == 20 && Set(front) == Set(order))
        let hair = front.firstIndex(of: "hair")!
        #expect(Array(front[hair...hair + 3]) == ["hair", "uarm_near", "farm_near", "hand_near"])
        let hand = ArtSet.order(order, FigureClip.Arrangement.nearHandFront.move.asList)
        #expect(hand[hand.firstIndex(of: "hair")! + 1] == "hand_near" && hand.firstIndex(of: "uarm_near")! < hand.firstIndex(of: "face")!)
    }
}

private extension FigureClip.Move {
    var asList: [FigureClip.Move] { [self] }
}
