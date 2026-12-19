import Foundation
@testable import FigureRig

/// The parts lab's action player frames (`tools/figure-rig/fixtures/lab-clip-poses.json`, written by
/// `tools/figure-rig/export_clip_poses.js` from `lab/rig.js` on `claude/animation`): sequences of 1/240 s steps over the lab's
/// clips (walk, stop, sit down, sit idle twice, stand up, walk on, on 0° and 5°; scratch head standing and seated; stretch),
/// the frozen version 1 clips, and test clips that use every version 2 key; each with the calls that drove it, the joints every
/// 24 steps (world PSD px: x along the level from where the player started, y down), every step's events, attachment changes
/// (in both art sets' names) and locomotion changes, and the step 2 slots' meshes at a few steps (the hair bending with its
/// follow-through among them); and stills of every clip at three of its times (the lab's `evalStatic`).
struct ClipFixture: Decodable {
    struct Command: Decodable {
        let step: Int
        let op: String
        let clip: String?
        let track: String?
        let x: Double?
        let phase: Double?
        let front: Int?
        let cut: [String]?
        let fade: Double?
        /// `blinkProfile`'s profile ("normal", "heavy").
        let profile: String?
    }

    struct Leg: Decodable {
        let knee: [Double]
        let ankle: [Double]
        let pitchDeg: Double
        let toeDeg: Double
        let missPx: Double
    }

    struct Arm: Decodable {
        let shoulder: [Double]
        let elbow: [Double]
        let wrist: [Double]
        let hand: [Double]
        let bowUnits: Double
    }

    struct Look: Decodable {
        let target: [Double]
        let weight: Double
        let errorDeg: Double
        let eye: String?
    }

    struct Sample: Decodable {
        let step: Int
        let root: Double
        let walkShare: Double
        let hairRotDeg: Double
        let tuftRotDeg: [Double]
        let headAngleDeg: Double
        let hip: [Double]
        let spineMid: [Double]
        let neck: [Double]
        let headBase: [Double]
        let head: [Double]
        let legs: [Leg]
        let arms: [Arm]
        let tail: [[Double]]
        let look: Look?
        /// The stick's line where the player sets it apart from the near hand (the older man on the ground seat), in the bodies'
        /// sequences since 20 November 2026; nil otherwise, and in the reference's fixture.
        let cane: Cane?
    }

    struct Cane: Decodable {
        let tip: [Double]
        let grip: [Double]
    }

    struct EventRecord: Decodable, Equatable, CustomStringConvertible {
        let step: Int
        let name: String
        let source: String
        let data: FigureClip.Value?

        var description: String { "\(name) (\(source)) at step \(step)" }
    }

    struct Attachments: Decodable, Equatable {
        let step: Int
        let swaps: [String: String]
        /// The draw order as the lab gives it: a name, a move, a list of moves, or null.
        let order: FigureClip.Value?

        init(step: Int, swaps: [String: String], order: FigureClip.Value?) {
            self.step = step
            self.swaps = swaps
            self.order = order
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            step = try c.decode(Int.self, forKey: .step)
            swaps = try c.decode([String: String].self, forKey: .swaps)
            order = try c.decodeIfPresent(FigureClip.Value.self, forKey: .order).flatMap { $0 == .null ? nil : $0 }
        }

        enum CodingKeys: String, CodingKey { case step, swaps, order }
    }

    struct SlotAttachments: Decodable, Equatable {
        let step: Int
        let swaps: [String: String]
    }

    struct Locomotion: Decodable, Equatable {
        let step: Int
        let loco: String
    }

    /// A slot's (or an attachment's) skinned mesh: the lab's grid over its image's box, positions in world PSD px.
    struct MeshPart: Decodable {
        let image: String
        let box: [Double]
        let vertices: Int
        let positions: [Double]
    }

    struct Mesh: Decodable {
        let step: Int
        let parts: [String: MeshPart]
    }

    /// Version 5: a first-PSD part's skinned mesh in a frame that deforms it (the lab's grid over the part's box, positions in
    /// world PSD px) and the weights of its shapes, in order.
    struct PartMesh: Decodable {
        let vertices: Int
        let positions: [Double]
        let weights: [Double]
    }

    struct PartMeshes: Decodable {
        let step: Int
        let parts: [String: PartMesh]
    }

    /// Player options a sequence plays with (the lab's names; nil: the default).
    struct PlayerOptions: Decodable {
        let gapFades: Bool?
        let c2Weights: Bool?
        let idle: Double?
        let blinkShape: String?
        let breath: Double?
        let breeze: Double?
        let blinkProfile: String?

        /// As the Swift player's options.
        var options: FigureActionPlayer.Options {
            var o = FigureActionPlayer.Options()
            if let gapFades { o.gapFades = gapFades }
            if let c2Weights { o.c2Weights = c2Weights }
            if let idle { o.idle = idle }
            if let blinkShape { o.blinkShape = FigureActionPlayer.BlinkShape(rawValue: blinkShape)! }
            if let breath { o.breath = breath }
            if let breeze { o.breeze = breeze }
            if let blinkProfile { o.blinkProfile = FigureActionPlayer.BlinkProfile(rawValue: blinkProfile)! }
            return o
        }
    }

    struct Sequence: Decodable {
        let name: String
        /// "lab": the lab's clips/ and the test clips; "v1": the frozen version 1 copies.
        let clips: String
        let slopeDegrees: Double
        let seed: UInt32
        let options: PlayerOptions?
        let steps: Int
        let script: [Command]
        let samples: [Sample]
        let events: [EventRecord]
        let attachments: [Attachments]
        let slotAttachments: [SlotAttachments]
        let locomotion: [Locomotion]
        let slotMeshes: [Mesh]
        /// Version 5: the deformed parts' meshes at a few steps (nil for a sequence without deformations).
        let partMeshes: [PartMeshes]?
    }

    /// A clip's still (the lab's `evalStatic`) over the still stand: the joints as a sample's (world PSD px from the stand's
    /// root), the attachments in both art sets' names, the draw order and the look-at.
    struct Still: Decodable {
        let clip: String
        let t: Double
        let slopeDegrees: Double
        let front: Int
        let seat: FigureClip.Seat?
        let root: Double
        let headAngleDeg: Double
        let hip: [Double]
        let spineMid: [Double]
        let neck: [Double]
        let headBase: [Double]
        let head: [Double]
        let legs: [Leg]
        let arms: [Arm]
        let tail: [[Double]]
        let swaps: [String: String]
        let slotSwaps: [String: String]
        let order: FigureClip.Value?
        let look: Look?
        /// Version 5: the deformed parts' meshes (nil for a clip without deformations).
        let partMeshes: [String: PartMesh]?

        enum CodingKeys: String, CodingKey {
            case clip, t, slopeDegrees, front, seat, root, headAngleDeg, hip, spineMid, neck, headBase, head, legs, arms, tail, swaps
            case slotSwaps, order, look, partMeshes
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            clip = try c.decode(String.self, forKey: .clip)
            t = try c.decode(Double.self, forKey: .t)
            slopeDegrees = try c.decode(Double.self, forKey: .slopeDegrees)
            front = try c.decode(Int.self, forKey: .front)
            seat = try c.decodeIfPresent([String: Double].self, forKey: .seat).map {
                FigureClip.Seat(x: $0["x"]!, height: $0["height"]!, depth: $0["depth"]!)
            }
            root = try c.decode(Double.self, forKey: .root)
            headAngleDeg = try c.decode(Double.self, forKey: .headAngleDeg)
            hip = try c.decode([Double].self, forKey: .hip)
            spineMid = try c.decode([Double].self, forKey: .spineMid)
            neck = try c.decode([Double].self, forKey: .neck)
            headBase = try c.decode([Double].self, forKey: .headBase)
            head = try c.decode([Double].self, forKey: .head)
            legs = try c.decode([Leg].self, forKey: .legs)
            arms = try c.decode([Arm].self, forKey: .arms)
            tail = try c.decode([[Double]].self, forKey: .tail)
            swaps = try c.decode([String: String].self, forKey: .swaps)
            slotSwaps = try c.decode([String: String].self, forKey: .slotSwaps)
            order = try c.decodeIfPresent(FigureClip.Value.self, forKey: .order).flatMap { $0 == .null ? nil : $0 }
            look = try c.decodeIfPresent(Look.self, forKey: .look)
            partMeshes = try c.decodeIfPresent([String: PartMesh].self, forKey: .partMeshes)
        }
    }

    let stepHz: Double
    let sampleEvery: Int
    /// The test clips' JSON text, by name.
    let testClips: [String: String]
    let sequences: [Sequence]
    let stills: [Still]

    static var repository: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    /// The repository's copy (found from this file's path, so it works in the checkout and in the Linux check's worktree).
    static func load() throws -> ClipFixture {
        let url = repository.appendingPathComponent("tools/figure-rig/fixtures/lab-clip-poses.json")
        return try JSONDecoder().decode(ClipFixture.self, from: Data(contentsOf: url))
    }

    /// The parts lab's frozen version 1 clips (`examples/character-parts-lab/tools/fixtures/clips-v1/`).
    static func frozenVersion1() throws -> FigureClipLibrary {
        let folder = repository.appendingPathComponent("examples/character-parts-lab/tools/fixtures/clips-v1")
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".json") }
        return try FigureClipLibrary.load(urls: names.map { folder.appendingPathComponent($0) })
    }

    /// The bundled clips and the test clips.
    func labLibrary() throws -> FigureClipLibrary {
        var library = try FigureClipLibrary.loadBundled()
        for text in testClips.values { library.add(try FigureClip(json: Data(text.utf8))) }
        return library
    }

    /// The clips a sequence plays.
    func library(_ sequence: Sequence) throws -> FigureClipLibrary {
        sequence.clips == "v1" ? try Self.frozenVersion1() : try labLibrary()
    }

    /// The lab's name for a locomotion.
    static func labName(_ l: FigureActionPlayer.Locomotion) -> String {
        switch l {
        case .standing: "stand"
        case .walking: "walk"
        case .stopping: "toStand"
        case .starting: "toWalk"
        }
    }

    /// A draw order as the lab writes it.
    static func value(_ order: FigureClip.DrawOrder?) -> FigureClip.Value? {
        func move(_ m: FigureClip.Move) -> FigureClip.Value {
            var o: [String: FigureClip.Value] = ["move": .array(m.move.map(FigureClip.Value.string))]
            if let after = m.after { o["after"] = .string(after) }
            if let before = m.before { o["before"] = .string(before) }
            return .object(o)
        }
        switch order {
        case nil: return nil
        case .named(let a)?: return .string(a.rawValue)
        case .move(let m)?: return move(m)
        case .moves(let list)?: return .array(list.map(move))
        }
    }
}

/// A sequence replayed on the Swift player: the same placement and calls at the same steps.
struct ClipReplay {
    let sequence: ClipFixture.Sequence
    var player: FigureActionPlayer
    private var next = 1
    /// The last whole step advanced to.
    private(set) var done = 0

    init(_ sequence: ClipFixture.Sequence, clips: FigureClipLibrary) {
        self.sequence = sequence
        player = FigureActionPlayer(parameters: WalkParameters(labBody: 0, labSpirit: 1, gait: .c, slopeDegrees: sequence.slopeDegrees),
                                    clips: clips, seed: sequence.seed, options: sequence.options?.options ?? FigureActionPlayer.Options())
        let start = sequence.script[0]
        if start.op == "startWalking" {
            player.placeWalking(at: start.x ?? 0, phase: start.phase ?? 0)
        } else {
            player.placeStanding(at: start.x ?? 0, front: start.front ?? 0)
        }
    }

    static func track(_ name: String?) -> FigureClip.Track { name == "gesture" ? .gesture : .body }

    /// Advances to the end of `step` (the lab's `step` updates of 1/240 s), then issues that step's calls. Returns the events.
    @discardableResult
    mutating func step(to step: Int) -> [FigureActionPlayer.Event] {
        let events = player.advance(to: Double(step) / FigureActionPlayer.stepRate)
        done = step
        while next < sequence.script.count && sequence.script[next].step == step {
            let c = sequence.script[next]
            switch c.op {
            case "play": player.play(clip: c.clip!, cut: (c.cut ?? []).map(Self.track))
            case "release": player.release(track: Self.track(c.track))
            case "stop": player.stopWalking()
            case "walk": player.startWalking()
            case "cut": player.cut(track: Self.track(c.track), fade: c.fade)
            case "blinkProfile": player.setBlinkProfile(FigureActionPlayer.BlinkProfile(rawValue: c.profile!)!)
            default: fatalError("unknown command \(c.op)")
            }
            next += 1
        }
        return events
    }

    /// Advances to any `time`: through each step on the way (`everyStep`), or straight to it, stopping only on the steps
    /// that issue calls, so the calls land on the same steps either way.
    mutating func advance(to time: Double, everyStep: Bool = false) {
        let last = Int((time * FigureActionPlayer.stepRate + 1e-9).rounded(.down))
        if everyStep {
            while done < last { step(to: done + 1) }
        } else {
            while next < sequence.script.count && sequence.script[next].step <= last { step(to: sequence.script[next].step) }
        }
        player.advance(to: time)
    }
}
