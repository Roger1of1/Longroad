import Foundation
import Testing
@testable import FigureRig

/// The clip format's reader and sampling (clips/FORMAT.md versions 1 to 5; the lab's `parseClip`, `sampleKeys`, `bezierEase`),
/// and the bundled clips.
@Suite("FigureClip")
struct FigureClipTests {
    static func clip(_ json: String) throws -> FigureClip { try FigureClip(json: Data(json.utf8)) }

    static let minimal = #"{ "format": "longroad-clip", "version": 1, "name": "x", "duration": 1 }"#

    @Test("the bundled clips are the lab's, read and checked")
    func bundled() throws {
        let library = try FigureClipLibrary.loadBundled()
        #expect(Set(library.names).isSuperset(of: ["scratch_head", "sit_down", "sit_idle", "stand_up", "stretch"]))
        #expect(FigureClipLibrary.bundled == library)
        // None is skipped (20 November 2026, the outside review's F-46: `bundled` leaves out a file that does not read, and a file
        // whose `format` is misspelled is passed over as not a clip, both silently): every clip file of the lab's, which
        // sync_clips.py bundles, is in the library by its name.
        let lab = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../examples/character-parts-lab/clips")
        let labClips: [String] = try FileManager.default.contentsOfDirectory(atPath: lab.path).filter { $0.hasSuffix(".json") }.compactMap { file in
            let object = try JSONSerialization.jsonObject(with: Data(contentsOf: lab.appendingPathComponent(file))) as? [String: Any]
            return object?["format"] as? String == FigureClip.format ? String(file.dropLast(5)) : nil
        }
        #expect(labClips.count >= 40 && Set(labClips) == Set(library.names), "\(Set(labClips).symmetricDifference(library.names).sorted())")
        let sitDown = try #require(library["sit_down"])
        #expect(sitDown.next == "sit_idle" && sitDown.track == .body && sitDown.mode == .override)
        #expect(sitDown.fadeIn == 0.2 && sitDown.fadeOut == 0.3 && sitDown.entry == .stand)
        #expect(sitDown.version == 2 && sitDown.entryPosture == .stand && sitDown.exitPosture == .seated)
        #expect(sitDown.stageSeat == FigureClip.Seat(x: -0.45, height: 0.75, depth: 1))
        #expect(sitDown.ik[.hip]?.space == .seat && sitDown.ik[.foot0]?.x == nil)
        #expect(sitDown.ikOrder == [.hip, .foot0, .foot1, .hand0, .hand1])
        // Version 4 (1 November 2026): sit_idle's loop is cyclic, so the sway carries on through its seam.
        #expect(library["sit_idle"]?.loop == FigureClip.Loop(start: 0, end: 3.2, cyclic: true) && library["sit_idle"]?.version == 4)
        let scratch = try #require(library["scratch_head"])
        // The far hand scratches since 31 October 2026 (Roger: a raised near arm folded back read as a reversed joint): its arm
        // is drawn behind the head, in the rig's own order.
        #expect(scratch.track == .gesture && scratch.swaps["hand_far"]?.first?.v == "open")
        #expect(scratch.swaps["eye"]?.first?.v == "half")
        #expect(scratch.order.isEmpty)
        #expect(scratch.ik[.hand1]?.space == .head && scratch.ik[.hand1]?.fold == .back && scratch.ik[.hand0] == nil)
        // Every clip's chain is in the library.
        for clip in library.clips.values {
            for next in [clip.next].compactMap({ $0 }) + (clip.nextChoices ?? []).map(\.name) {
                #expect(library[next] != nil, "\(clip.name) → \(next)")
            }
        }
    }

    /// Clips whose timing changed after the move to version 2: Roger's picks of 30 October 2026 (`sit_down`, `scratch_head`), of
    /// 4 November 2026 (the calmer `stretch`, a calmer `scratch_head` again) and of 10 November 2026 (the calm hands of both).
    static let retuned: Set<String> = ["sit_down", "scratch_head", "stretch"]

    @Test("the frozen version 1 clips read as version 1, as before (the lab's tools/fixtures/clips-v1)")
    func frozenVersion1() throws {
        let v1 = try ClipFixture.frozenVersion1(), v2 = try FigureClipLibrary.loadBundled()
        #expect(v1.names == ["scratch_head", "sit_down", "sit_idle", "stand_up", "stretch"])
        for clip in v1.clips.values {
            #expect(clip.version == 1 && clip.minimumVersion == 1 && clip.versionTwoUses.isEmpty, "\(clip.name)")
            #expect(clip.ik.values.allSatisfy { $0.fold == nil && $0.rot == nil && $0.reach == nil })
            // Version 2 kept each clip's layering and chain, and its timing until Roger had sit_down and scratch_head retuned
            // (30 October 2026) and took the calmer stretch (4 November 2026; the lab's clips/TUNING-LOG.md).
            // (Its loop's span: sit_idle's loop became cyclic in version 4, 1 November 2026.)
            let now = try #require(v2[clip.name])
            #expect(now.track == clip.track && now.next == clip.next && now.loop?.start == clip.loop?.start && now.loop?.end == clip.loop?.end)
            if !Self.retuned.contains(clip.name) { #expect(now.duration == clip.duration, "\(clip.name)") }
        }
        #expect(v1["scratch_head"]?.swaps["features"]?.first?.v == "eyesHalf")
    }

    @Test("a clip written out reads back the same")
    func roundTrip() throws {
        let fixture = try ClipFixture.load()
        var clips = Array(try FigureClipLibrary.loadBundled().clips.values) + Array(try ClipFixture.frozenVersion1().clips.values)
        clips += try fixture.testClips.values.map { try FigureClip(json: Data($0.utf8)) }
        for clip in clips {
            // A tree keeps no key order: the hands' listing order goes beside it.
            #expect(try FigureClip(parsing: clip.tree, ikListing: clip.ikOrder.map(\.rawValue)) == clip, "\(clip.name)")
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            var reread = try FigureClip(json: try encoder.encode(clip))
            reread.ikOrder = clip.ikOrder
            #expect(reread == clip, "\(clip.name)")
        }
    }

    @Test("the IK targets keep the order the file lists them in (the hands solve in that order)")
    func listingOrder() throws {
        let json = #"""
        { "format": "longroad-clip", "version": 2, "name": "x", "duration": 1,
          "ik": { "hand1": { "space": "farm0", "x": [ { "t": 0, "v": 0.1 } ], "weight": [ { "t": 0, "v": 1 } ] },
                  "look": { "space": "root", "weight": [ { "t": 0, "v": 1 } ] },
                  "hand0": { "space": "head", "weight": [ { "t": 0, "v": 1 } ] },
                  "hip": { "space": "root", "weight": [ { "t": 0, "v": 1 } ] } } }
        """#
        let c = try Self.clip(json)
        #expect(c.ikOrder == [.hip, .hand1, .hand0, .look])
        #expect(try FigureClip(parsing: c.tree).ikOrder == [.hip, .hand0, .hand1, .look])
    }

    @Test("defaults: body track, override, fades 0.3, stand entry, no loop, the mask is every keyed bone")
    func defaults() throws {
        let c = try Self.clip(#"{ "format": "longroad-clip", "version": 1, "name": "x", "duration": 1, "bones": { "uarm0": { "rot": [ { "t": 0, "v": 4 } ] }, "head": { "rot": [ { "t": 0, "v": 1 } ] } } }"#)
        #expect(c.track == .body && c.mode == .override && c.fadeIn == 0.3 && c.fadeOut == 0.3 && c.entry == .stand)
        #expect(c.loop == nil && c.next == nil && c.fps == 30 && c.stageSlope == 0 && c.stageSeat == nil)
        #expect(c.mask == [.uarm0: 1, .head: 1])
        #expect(c.reference == nil && c.entryPosture == nil && c.nextChoices == nil && c.pins == nil && c.springs == nil)
    }

    @Test("unknown keys are skipped at every level; part-swap slots are kept as names")
    func unknownKeys() throws {
        let json = #"""
        { "format": "longroad-clip", "version": 1, "name": "wave", "duration": 1.5, "physics": { "hair": 1 },
          "layer": { "track": "gesture", "mask": { "uarm0": 1, "spine2": 0.5 } },
          "fade": { "in": 0.2, "out": 0.4, "curve": "smooth" },
          "exit": { "next": null, "weights": [] },
          "bones": {
            "uarm0": { "rot": [ { "t": 0, "v": 4 }, { "t": 0.5, "v": 150, "ease": "out" } ], "scale": [ { "t": 0, "v": 1 } ] },
            "jaw": { "rot": [ { "t": 0, "v": 3 } ] }
          },
          "ik": { "hand0": { "space": "head", "x": [ { "t": 0, "v": 0.1 } ], "weight": [ { "t": 0, "v": 1 } ], "pole": [] },
                  "elbow0": { "space": "head", "weight": [ { "t": 0, "v": 1 } ] } },
          "swaps": { "hand_near": [ { "t": 0.5, "v": "open" } ] },
          "events": [ { "t": 1.1, "name": "canInterrupt", "extra": true } ] }
        """#
        let c = try Self.clip(json)
        #expect(c.track == .gesture && c.fadeIn == 0.2 && c.fadeOut == 0.4)
        #expect(c.mask == [.uarm0: 1])
        #expect(Set(c.bones.keys) == [.uarm0])
        #expect(c.bones[.uarm0] == [.rot: [FigureClip.Key(t: 0, v: 4), FigureClip.Key(t: 0.5, v: 150, ease: .named(.out))]])
        #expect(Set(c.ik.keys) == [.hand0])
        #expect(c.ik[.hand0]?.x?.count == 1 && c.ik[.hand0]?.y == nil)
        #expect(Set(c.swaps.keys) == ["hand_near"])
        #expect(c.events == [FigureClip.Event(t: 1.1, name: "canInterrupt")])
        #expect(c.version == 1 && c.minimumVersion == 1)
        // A version 1.1 file that only adds keys reads too.
        #expect(try Self.clip(Self.minimal.replacingOccurrences(of: #""version": 1"#, with: #""version": 1.1"#)).version == 1.1)
    }

    @Test("version 2 keys: read in a version 2 file, refused in a version 1 file (FORMAT.md, Versioning)")
    func versionTwoKeys() throws {
        let json = #"""
        { "format": "longroad-clip", "version": 2, "name": "wave", "duration": 2,
          "layer": { "track": "gesture", "mode": "additive", "reference": "stand" },
          "entry": { "locomotion": "any", "posture": "seated" },
          "exit": { "next": [ { "name": "a", "weight": 1 }, { "name": "b", "weight": 2.5 } ], "posture": "stand" },
          "bones": { "uarm0": { "rot": [ { "t": 0, "v": 4, "tout": 30 }, { "t": 0.5, "v": 150, "tin": -2, "tout": 5 } ] } },
          "ik": { "hand0": { "space": "thigh0", "reach": "hand", "fold": "back", "rot": [ { "t": 0, "v": 20 } ], "weight": [ { "t": 0, "v": 1 } ] },
                  "look": { "space": "chest", "eyes": false, "y": [ { "t": 0, "v": 2 } ], "weight": [ { "t": 0, "v": 1 } ] } },
          "swaps": { "eye": [ { "t": 0, "v": "up" } ], "mouth": [ { "t": 1, "v": "yawn" } ] },
          "order": [ { "t": 0, "v": "farHandFront" }, { "t": 0.5, "v": { "move": [ "hand_far" ], "before": "face" } },
                     { "t": 1, "v": [ { "move": [ "eye" ], "after": "hair" } ] }, { "t": 1.5, "v": null } ],
          "pins": { "foot0": [ { "t": 0, "v": 1 }, { "t": 1, "v": 0 } ] },
          "springs": { "head": { "stiffness": 1.5, "mix": [ { "t": 0, "v": 2 } ] }, "scarf": { "gravity": 0.5 } } }
        """#
        let c = try Self.clip(json)
        #expect(c.version == 2 && c.mode == .additive && c.reference == .stand)
        #expect(c.entryPosture == .seated && c.exitPosture == .stand && c.next == nil)
        #expect(c.nextChoices == [FigureClip.NextChoice(name: "a", weight: 1), FigureClip.NextChoice(name: "b", weight: 2.5)])
        #expect(c.bones[.uarm0]?[.rot]?[1] == FigureClip.Key(t: 0.5, v: 150, tin: -2, tout: 5))
        let hand = try #require(c.ik[.hand0])
        #expect(hand.space == .thigh0 && hand.reach == .hand && hand.fold == .back && hand.rot?.first?.v == 20)
        #expect(c.ik[.look]?.space == .chest && c.ik[.look]?.eyes == false && c.ik[.look]?.x == nil)
        let order: [FigureClip.DrawOrder?] = [.named(.farHandFront), .move(FigureClip.Move(move: ["hand_far"], before: "face")),
                                              .moves([FigureClip.Move(move: ["eye"], after: "hair")]), nil]
        #expect(c.order.map(\.v) == order)
        #expect(c.pins?.foot0?.count == 2 && c.pins?.foot1 == nil)
        #expect(c.springs?[.head] == FigureClip.SpringSetting(fields: [.stiffness: 1.5], mix: [FigureClip.Key(t: 0, v: 2)]))
        #expect(c.springs?[.scarf]?.fields == [.gravity: 0.5])
        let uses: Set<String> = ["tin/tout", "ik.hand0", "ik.look", "layer.reference", "swaps.eye", "swaps.mouth", "order", "pins",
                                 "springs", "exit.next", "entry.posture", "exit.posture"]
        #expect(Set(c.versionTwoUses) == uses)
        // The same file as version 1 is refused, naming what needs version 2.
        do {
            _ = try Self.clip(json.replacingOccurrences(of: #""version": 2"#, with: #""version": 1"#))
            Issue.record("a version 1 file with version 2 keys was read")
        } catch let error as FigureClip.FormatError {
            #expect(error.description.contains("version 1 cannot use") && error.description.contains("set version 2"), "\(error)")
        }
    }

    @Test("another version is refused, clearly")
    func versions() throws {
        #expect(try Self.clip(Self.minimal.replacingOccurrences(of: #""version": 1"#, with: #""version": 2"#)).version == 2)
        #expect(try Self.clip(Self.minimal.replacingOccurrences(of: #""version": 1"#, with: #""version": 3"#)).version == 3)
        #expect(try Self.clip(Self.minimal.replacingOccurrences(of: #""version": 1"#, with: #""version": 4"#)).version == 4)
        #expect(try Self.clip(Self.minimal.replacingOccurrences(of: #""version": 1"#, with: #""version": 5"#)).version == 5)
        for version in ["6", "0", "\"1\""] {
            let json = Self.minimal.replacingOccurrences(of: #""version": 1"#, with: "\"version\": \(version)")
            do {
                _ = try Self.clip(json)
                Issue.record("version \(version) was read")
            } catch let error as FigureClip.FormatError {
                #expect(error.problems.contains { $0.contains("this reader reads versions 1 to 5") }, "\(error)")
            }
        }
    }

    @Test("version 4: a cyclic loop reads in a version 4 file, is refused in older ones, and writes back")
    func versionFourKeys() throws {
        let json = #"""
        { "format": "longroad-clip", "version": 4, "name": "sway", "duration": 2, "loop": { "start": 0, "end": 2, "cyclic": true },
          "bones": { "chest": { "rot": [ { "t": 0, "v": 0 }, { "t": 0.5, "v": 4 }, { "t": 1.5, "v": -4 }, { "t": 2, "v": 0 } ] } } }
        """#
        let c = try Self.clip(json)
        #expect(c.version == 4 && c.minimumVersion == 4 && c.versionFourUses == ["loop.cyclic"] && c.cyclicSeam == c.loop)
        let back = try FigureClip(parsing: c.tree)
        #expect(back.loop?.cyclic == true && back.minimumVersion == 4)
        for older in ["1", "2", "3"] {
            do {
                _ = try Self.clip(json.replacingOccurrences(of: #""version": 4"#, with: "\"version\": \(older)"))
                Issue.record("version \(older) read loop.cyclic")
            } catch let error as FigureClip.FormatError {
                #expect(error.problems.contains { $0.contains("cannot use loop.cyclic: set version 4") }, "\(error)")
            }
        }
        // cyclic: false is a version 4 key too, and plays as an ordinary loop
        let off = try Self.clip(json.replacingOccurrences(of: "true", with: "false"))
        #expect(off.minimumVersion == 4 && off.cyclicSeam == nil)
    }

    @Test("version 4: overlap reads in a version 4 file (0…4), is refused in older ones and out of range, and writes back")
    func overlapKey() throws {
        let json = #"{ "format": "longroad-clip", "version": 4, "name": "o", "duration": 1, "overlap": 1.5 }"#
        let c = try Self.clip(json)
        #expect(c.overlap == 1.5 && c.minimumVersion == 4 && c.versionFourUses == ["overlap"])
        #expect(try FigureClip(parsing: c.tree).overlap == 1.5)
        #expect(throws: FigureClip.FormatError.self) { try Self.clip(json.replacingOccurrences(of: #""version": 4"#, with: #""version": 3"#)) }
        #expect(throws: FigureClip.FormatError.self) { try Self.clip(json.replacingOccurrences(of: "1.5", with: "5")) }
        let lagging = PlayableClip(c)
        #expect(lagging.channelLag.isEmpty)
    }

    @Test("version 4: a cyclic loop's seam keys share one tangent across the wrap (the lab's seamTangent); other keys keep theirs")
    func cyclicTangents() throws {
        let k = [FigureClip.Key(t: 0, v: 0), FigureClip.Key(t: 0.5, v: 4), FigureClip.Key(t: 1.5, v: -4), FigureClip.Key(t: 2, v: 0)]
        let seam = FigureClip.Loop(start: 0, end: 2, cyclic: true)
        // Across the wrap: from -4 at 1.5 through 0 to 4 at 0.5, (4 - -4) / (0.5 + 0.5) = 8, limited to 3 x 8 (not reached).
        #expect(abs(FigureClip.tangent(k, 0, seam: seam) - 8) < 1e-12 && abs(FigureClip.tangent(k, 3, seam: seam) - 8) < 1e-12)
        #expect(FigureClip.tangent(k, 0) == 0 && FigureClip.tangent(k, 3) == 0)
        #expect(FigureClip.tangent(k, 1, seam: seam) == FigureClip.tangent(k, 1) && FigureClip.tangent(k, 2, seam: seam) == FigureClip.tangent(k, 2))
        // The slope arriving at the end equals the slope leaving the start.
        let h = 1e-6
        let arrive = (FigureClip.value(of: k, at: 2, seam: seam) - FigureClip.value(of: k, at: 2 - h, seam: seam)) / h
        let leave = (FigureClip.value(of: k, at: h, seam: seam) - FigureClip.value(of: k, at: 0, seam: seam)) / h
        #expect(abs(arrive - leave) < 1e-4 && abs(arrive - 8) < 1e-3)
        // A turning point across the seam stays flat; a channel without a key at both ends keeps the ordinary rule.
        let turn = [FigureClip.Key(t: 0, v: 0), FigureClip.Key(t: 1, v: 3), FigureClip.Key(t: 2, v: 0)]
        #expect(FigureClip.tangent(turn, 0, seam: seam) == 0)
        let partial = [FigureClip.Key(t: 0, v: 0), FigureClip.Key(t: 1, v: 3), FigureClip.Key(t: 1.8, v: 1)]
        #expect(FigureClip.tangent(partial, 0, seam: seam) == 0)
    }

    @Test("c2Weights: a weight ramp that leaves and arrives flat is the quintic smoother (the lab's sampleKeys with weight)")
    func quinticWeights() {
        let ramp = [FigureClip.Key(t: 0, v: 0), FigureClip.Key(t: 1, v: 1), FigureClip.Key(t: 2, v: 1)]
        for u in [0.1, 0.25, 0.5, 0.9] {
            #expect(abs(FigureClip.value(of: ramp, at: u, weight: true) - RigMath.smoother(u)) < 1e-12)
            #expect(abs(FigureClip.value(of: ramp, at: u) - (3 * u * u - 2 * u * u * u)) < 1e-12)
        }
        let sloped = [FigureClip.Key(t: 0, v: 0), FigureClip.Key(t: 1, v: 0.5), FigureClip.Key(t: 2, v: 1)]
        for t in [0.5, 1.5] { #expect(FigureClip.value(of: sloped, at: t, weight: true) == FigureClip.value(of: sloped, at: t)) }
    }

    @Test("version 3 keys: feet by stance and relative foot targets read in a version 3 file, refused in older ones")
    func versionThreeKeys() throws {
        let json = #"""
        { "format": "longroad-clip", "version": 3, "name": "kick", "duration": 2,
          "ik": { "footBack": { "space": "ground", "relative": true, "x": [ { "t": 0, "v": 0 }, { "t": 1, "v": 0.5, "tout": 0 } ],
                                "weight": [ { "t": 0, "v": 1 } ] },
                  "footFront": { "space": "root", "weight": [ { "t": 0, "v": 1 } ] } },
          "pins": { "footFront": [ { "t": 0, "v": 1 } ] } }
        """#
        let c = try Self.clip(json)
        #expect(c.version == 3 && c.minimumVersion == 3 && c.feetByStance && c.movesFeetByStanceOrContact)
        #expect(c.ik[.footBack]?.relative == true && c.ik[.footFront]?.relative == nil && c.ik[.footFront]?.space == .root)
        #expect(c.pins?.footFront?.count == 1 && c.pins?.keys(1, front: 1) != nil && c.pins?.keys(0, front: 1) == nil)
        #expect(Set(c.versionThreeUses) == ["ik.footBack", "ik.footBack.relative", "ik.footFront", "pins.footFront"])
        #expect(Set(c.versionTwoUses) == ["tin/tout", "pins"])
        #expect(c.ikOrder == [.footFront, .footBack])
        #expect(FigureClip.Effector.footFront.bySide(front: 1) == .foot1 && FigureClip.Effector.footBack.bySide(front: 1) == .foot0)
        // Written back and read again, the same clip.
        #expect(try FigureClip(parsing: c.tree) == c)
        // As version 2 or 1 it is refused, naming what needs version 3.
        for older in ["2", "1"] {
            do {
                _ = try Self.clip(json.replacingOccurrences(of: #""version": 3"#, with: "\"version\": \(older)"))
                Issue.record("a version \(older) file with version 3 keys was read")
            } catch let error as FigureClip.FormatError {
                #expect(error.description.contains("version \(older) cannot use") && error.description.contains("set version 3"), "\(error)")
            }
        }
        // A relative target by side is version 3 too; feet by side and by stance do not mix; relative is a boolean.
        let side = try Self.clip(#"""
        { "format": "longroad-clip", "version": 3, "name": "x", "duration": 1,
          "ik": { "foot0": { "space": "ground", "relative": true, "weight": [ { "t": 0, "v": 1 } ] } } }
        """#)
        #expect(side.versionThreeUses == ["ik.foot0.relative"] && !side.feetByStance && side.movesFeetByStanceOrContact)
        let weight = #""weight": [ { "t": 0, "v": 1 } ]"#
        let bad = [
            #""ik": { "foot0": { "space": "ground", \#(weight) }, "footBack": { "space": "ground", \#(weight) } }"#,
            #""ik": { "footFront": { "space": "ground", \#(weight) } }, "pins": { "foot1": [ { "t": 0, "v": 1 } ] }"#,
            #""ik": { "foot1": { "space": "ground", "relative": "yes", \#(weight) } }"#,
            #""ik": { "footFront": { "space": "head", \#(weight) } }"#,
        ]
        for keys in bad {
            #expect(throws: FigureClip.FormatError.self, "\(keys)") {
                _ = try Self.clip(#"{ "format": "longroad-clip", "version": 3, "name": "x", "duration": 1, "# + keys + " }")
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
        // Version 2 files (the lab's version 2 cases).
        let bad2: [(String, String)] = [
            (#""layer": { "reference": "stand" }"#, "only for an additive clip"),
            (#""layer": { "mode": "additive", "reference": "pose" }"#, "layer.reference"),
            (#""entry": { "posture": "lying" }"#, "entry.posture"),
            (#""exit": { "next": [] }"#, "at least one clip"),
            (#""exit": { "next": [ { "name": "a", "weight": 0 } ] }"#, "weight > 0"),
            (#""bones": { "uarm0": { "rot": [ { "t": 0, "v": 0, "tin": "x" } ] } }"#, "tin is a slope"),
            (#""ik": { "hand0": { "space": "farm0", "weight": [ { "t": 0, "v": 1 } ] } }"#, "space"),
            (#""ik": { "hand0": { "space": "head", "fold": "up", "weight": [ { "t": 0, "v": 1 } ] } }"#, "fold"),
            (#""ik": { "look": { "space": "head", "weight": [ { "t": 0, "v": 1 } ] } }"#, "space"),
            (#""ik": { "look": { "space": "root", "eyes": "no", "weight": [ { "t": 0, "v": 1 } ] } }"#, "eyes"),
            (#""order": [ { "t": 0, "v": { "move": [ "hand_far" ] } } ]"#, "arrangement"),
            (#""order": [ { "t": 0, "v": { "move": [ "hand_far" ], "after": "hair", "before": "face" } } ]"#, "arrangement"),
            (#""pins": { "foot0": [ { "t": 0, "v": 1.5 } ] }"#, "0..1"),
            (#""springs": { "head": { "stiffness": 0 } }"#, "out of range"),
            (#""springs": { "scarf": { "gravity": 2 } }"#, "out of range"),
            (#""springs": { "farm0": { "mix": [ { "t": 0, "v": 3 } ] } }"#, "0..2"),
        ]
        let minimal2 = Self.minimal.replacingOccurrences(of: #""version": 1"#, with: #""version": 2"#)
        for (fragment, expected, base) in bad.map({ ($0.0, $0.1, Self.minimal) }) + bad2.map({ ($0.0, $0.1, minimal2) }) {
            var json = base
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

    @Test("easing: keys, smooth tangents without overshoot, Béziers, hold, linear, key slopes (the lab's test_player cases)")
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
        // Version 2: a key's own slopes replace the automatic tangent of a smooth segment (and may overshoot).
        let u = 0.25
        let expected: Double = (u * u * u - 2 * u * u + u) * 30 + (-2 * u * u * u + 3 * u * u) * 10
        #expect(abs(FigureClip.value(of: [Key(t: 0, v: 0, tout: 30), Key(t: 1, v: 10, tin: 0)], at: u) - expected) < 1e-12)
        let steep = FigureClip.value(of: [Key(t: 0, v: 0, tout: 60), Key(t: 1, v: 10, tin: 60)], at: 0.25)
        #expect(steep > FigureClip.value(of: [Key(t: 0, v: 0), Key(t: 1, v: 10)], at: 0.25))
        let broken = [Key(t: 0, v: 0), Key(t: 1, v: 5, tin: 0, tout: 20), Key(t: 2, v: 10)]
        #expect(FigureClip.value(of: broken, at: 0.99) - FigureClip.value(of: broken, at: 0.98) < 0.01, "slow arriving")
        #expect(FigureClip.value(of: broken, at: 1.02) - FigureClip.value(of: broken, at: 1.01) > 0.15, "fast leaving")
        // Other easings ignore the slopes.
        #expect(FigureClip.value(of: [Key(t: 0, v: 1, ease: .linear, tout: 50), Key(t: 1, v: 2)], at: 0.25) == 1.25)
        // Step tracks: nil before the first key, then the last key at or before t.
        let steps = [FigureClip.StepKey(t: 0.5, v: "open"), FigureClip.StepKey(t: 1, v: nil)]
        #expect(FigureClip.value(of: steps, at: 0.4) == nil)
        #expect(FigureClip.value(of: steps, at: 0.5) == "open")
        #expect(FigureClip.value(of: steps, at: 2) == nil)
    }

    @Test("the order-keeping JSON reader reads what JSONDecoder reads")
    func json() throws {
        let text = #"{ "a": [1, -2.5e-3, 0, 1E2, true, false, null], "b": { "z": "x\"\\\/\b\f\n\r\t\u00e9\ud83d\ude00", "y": {} }, "c": [] }"#
        let parsed = try ClipJSON(Data(text.utf8))
        #expect(parsed.tree == (try JSONDecoder().decode(FigureClip.Value.self, from: Data(text.utf8))))
        #expect(parsed.listing["b"] == ["z", "y"])
        for bad in ["{", "[1,]", "{\"a\" 1}", "01", "\"\\x\"", "1 2", "{\"a\":1,}", "nul"] {
            #expect(throws: (any Error).self, "\(bad)") { try ClipJSON(Data(bad.utf8)) }
        }
    }
}
