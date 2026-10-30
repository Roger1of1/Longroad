import Foundation
@testable import FigureRig

/// The parts lab's action player golden frames (`tools/figure-rig/fixtures/lab-clip-frames.json`, written by
/// `tools/figure-rig/export_lab_clips.js` from `lab/rig.js`'s `createActionPlayer` and `clips/`): scenarios of calls and
/// frames, with the final joints every few frames and the events, swaps, draw order and locomotion whenever they change;
/// two frames' skinned meshes; and stills (`evalStatic`) of every clip. Lab space: 1 unit = 240 PSD px, y up, world
/// coordinates.
struct ClipFixture: Decodable, Sendable {
    struct Leg: Decodable, Sendable {
        let knee: [Double]
        let ankle: [Double]
        let pitch: Double
        let toe: Double
        let miss: Double
    }

    struct Arm: Decodable, Sendable {
        let shoulder: [Double]
        let elbow: [Double]
        let wrist: [Double]
        let hand: [Double]
        let bow: Double
    }

    struct Joints: Decodable, Sendable {
        let hip: [Double]
        let spineMid: [Double]
        let neck: [Double]
        let headBase: [Double]
        let head: [Double]
        let headAngle: Double
        let legs: [Leg]
        let arms: [Arm]
        let tail: [[Double]]
        let tailAngles: [Double]
        let hairRotation: Double
    }

    struct Frame: Decodable, Sendable {
        let frame: Int
        let t: Double
        let loco: String
        let walkShare: Double
        let root: Double
        let busy: Bool
        let joints: Joints
    }

    /// A frame where something happened or the swaps, draw order or locomotion changed.
    struct Moment: Decodable, Equatable, Sendable, CustomStringConvertible {
        let frame: Int
        let events: [[String]]
        let loco: String
        let swaps: [String: String]
        let order: String?

        var description: String {
            "\(frame): \(events.map { $0.joined(separator: "/") }) \(loco) \(swaps.sorted { $0.key < $1.key }) \(order ?? "-")"
        }
    }

    struct Call: Decodable, Sendable {
        let frame: Int
        let call: [ClipValue]
    }

    struct Mesh: Decodable, Sendable {
        struct Part: Decodable, Sendable {
            let vertices: Int
            let positions: [Double]
        }

        let frame: Int
        let parts: [String: Part]
    }

    struct Options: Decodable, Sendable {
        let slope: Double
        let seed: UInt32?
        let body: Int?
        let spirit: Int?
        let secondary: Bool?
        let breathing: Bool?
        let blinks: Bool?
    }

    struct Scenario: Decodable, Sendable {
        let name: String
        let options: Options
        let fps: Double
        let calls: [Call]
        let frames: [Frame]
        let timeline: [Moment]
        let meshes: [Mesh]
        let lastFrame: Int
    }

    struct Still: Decodable, Sendable {
        let clip: String
        let t: Double
        let slope: Double
        let front: Int
        let joints: Joints
        let swaps: [String: String]
        let order: String?
    }

    let stepHz: Double
    let walkSet: String
    let syntheticClips: [String: FigureClip]
    let scenarios: [Scenario]
    let stills: [Still]

    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static func load() throws -> ClipFixture {
        let url = root.appendingPathComponent("tools/figure-rig/fixtures/lab-clip-frames.json")
        return try JSONDecoder().decode(ClipFixture.self, from: Data(contentsOf: url))
    }

    /// The lab's clips (`examples/character-parts-lab/clips/*.json`), by name.
    static func labClips() throws -> [String: FigureClip] {
        let folder = root.appendingPathComponent("examples/character-parts-lab/clips")
        var clips: [String: FigureClip] = [:]
        for name in try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
        where name.hasSuffix(".json") && name != "clip.schema.json" {
            let clip = try FigureClip(json: Data(contentsOf: folder.appendingPathComponent(name)))
            clips[clip.name] = clip
        }
        return clips
    }

    /// Every clip the scenarios use: the lab's and the fixture's synthetic ones.
    func clips() throws -> [FigureClip] {
        let lab = try Self.labClips()
        return lab.merging(syntheticClips) { a, _ in a }.values.sorted { $0.name < $1.name }
    }

    /// The scenario's walk: the lab player's defaults (young body, Steady, walk set C, flex 0.8) and its options.
    func parameters(_ o: Options) -> WalkParameters {
        var p = parameters(slope: o.slope, body: o.body ?? 0, spirit: o.spirit ?? 1)
        p.secondary = o.secondary ?? true
        return p
    }

    func parameters(slope: Double, body: Int = 0, spirit: Int = 1) -> WalkParameters {
        WalkParameters(labBody: body, labSpirit: spirit, gait: WalkGait.preset(named: walkSet)!, slopeDegrees: slope)
    }

    func player(_ scenario: Scenario) throws -> FigureActionPlayer {
        let o = scenario.options
        return FigureActionPlayer(parameters: parameters(o), clips: try clips(),
                                  options: .init(seed: o.seed ?? 1, breathing: o.breathing ?? true, blinks: o.blinks ?? true))
    }
}

extension FigureActionPlayer {
    /// Applies a fixture call (`["play", "stretch", 0.6]`, …), with positions in lab units as the lab takes them.
    mutating func apply(_ call: [ClipValue]) {
        func number(_ i: Int) -> Double? {
            guard i < call.count, case .number(let x) = call[i] else { return nil }
            return x
        }
        func string(_ i: Int) -> String? {
            guard i < call.count, case .string(let s) = call[i] else { return nil }
            return s
        }
        switch string(0) {
        case "startWalking": startWalking(labX: number(1) ?? 0, phase: number(2) ?? 0)
        case "startStanding": startStanding(labX: number(1) ?? 0, front: Int(number(2) ?? 0))
        case "stop": stop()
        case "walk": walk()
        case "play": play(string(1)!, fade: number(2))
        case "release": release(string(1).flatMap(FigureClip.Track.init(rawValue:)) ?? .body)
        case "setSlope": setSlope(number(1)!)
        case "setSeat":
            if call.count > 1, case .object(let s) = call[1], case .number(let x)? = s["x"], case .number(let h)? = s["height"],
               case .number(let d)? = s["depth"] {
                setSeat(lab: ClipSeat(x: x, height: h, depth: d))
            } else {
                setSeat(lab: nil)
            }
        default: fatalError("unknown call \(call)")
        }
    }
}
