import Foundation
@testable import FigureRig

/// The parts lab's action player frames (`tools/figure-rig/fixtures/lab-clip-poses.json`, written by
/// `tools/figure-rig/export_clip_poses.js` from `lab/rig.js` on `claude/animation`): five sequences of 1/240 s steps (walk, stop,
/// sit down, sit idle twice, stand up, walk on, on 0° and 5°; scratch head standing and seated; stretch), each with the calls
/// that drove it, the joints every 24 steps (world PSD px: x along the level from where the player started, y down), and every
/// step's events, attachment changes and locomotion changes.
struct ClipFixture: Decodable {
    struct Command: Decodable {
        let step: Int
        let op: String
        let clip: String?
        let track: String?
        let x: Double?
        let phase: Double?
        let front: Int?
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

    struct Sample: Decodable {
        let step: Int
        let root: Double
        let walkShare: Double
        let hairRotDeg: Double
        let headAngleDeg: Double
        let hip: [Double]
        let spineMid: [Double]
        let neck: [Double]
        let headBase: [Double]
        let head: [Double]
        let legs: [Leg]
        let arms: [Arm]
        let tail: [[Double]]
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
        let order: String?
    }

    struct Locomotion: Decodable, Equatable {
        let step: Int
        let loco: String
    }

    struct Sequence: Decodable {
        let name: String
        let slopeDegrees: Double
        let seed: UInt32
        let steps: Int
        let script: [Command]
        let samples: [Sample]
        let events: [EventRecord]
        let attachments: [Attachments]
        let locomotion: [Locomotion]
    }

    let stepHz: Double
    let sampleEvery: Int
    let sequences: [Sequence]

    /// The repository's copy (found from this file's path, so it works in the checkout and in the Linux check's worktree).
    static func load() throws -> ClipFixture {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("tools/figure-rig/fixtures/lab-clip-poses.json")
        return try JSONDecoder().decode(ClipFixture.self, from: Data(contentsOf: url))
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
                                    clips: clips, seed: sequence.seed)
        let start = sequence.script[0]
        if start.op == "startWalking" {
            player.placeWalking(at: start.x ?? 0, phase: start.phase ?? 0)
        } else {
            player.placeStanding(at: start.x ?? 0, front: start.front ?? 0)
        }
    }

    /// Advances to the end of `step` (the lab's `step` updates of 1/240 s), then issues that step's calls. Returns the events.
    @discardableResult
    mutating func step(to step: Int) -> [FigureActionPlayer.Event] {
        let events = player.advance(to: Double(step) / FigureActionPlayer.stepRate)
        done = step
        while next < sequence.script.count && sequence.script[next].step == step {
            let c = sequence.script[next]
            switch c.op {
            case "play": player.play(clip: c.clip!)
            case "release": player.release(track: c.track == "gesture" ? .gesture : .body)
            case "stop": player.stopWalking()
            case "walk": player.startWalking()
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
