import Foundation
@testable import FigureRig

/// The parts lab's golden poses (`tools/figure-rig/fixtures/lab-walk-poses.json`, written by
/// `tools/figure-rig/export_lab_poses.js` from the lab's own page on `claude/walk-lab`): the normal walk (young body, Steady)
/// with walk sets A and B on 0° and 5° and C on 5°, joints every 32 steps of 1/240 s for 4 s from rest, and every part's
/// skinned mesh at one step for A and B on 5°; and the walk sets themselves. Points are in figure space (PSD px).
struct LabFixture: Decodable {
    struct Leg: Decodable {
        let knee: [Double]
        let ankle: [Double]
        let pitchDeg: Double
        let toeDeg: Double
        let missUnits: Double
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
        let phase: Double
        let distance: Double
        let hip: [Double]
        let spineMid: [Double]
        let neck: [Double]
        let headBase: [Double]
        let head: [Double]
        let headAngleDeg: Double
        let legs: [Leg]
        let arms: [Arm]
        let tail: [[Double]]
        let tailAngRad: [Double]
    }

    struct Mesh: Decodable {
        struct Part: Decodable {
            let vertices: Int
            let positions: [Double]
        }

        let step: Int
        let parts: [String: Part]
    }

    struct Case: Decodable {
        let walk: String
        let slopeDegrees: Double
        let samples: [Sample]
        let mesh: Mesh?
    }

    let stepHz: Double
    let walks: [String: WalkGait]
    let cases: [Case]

    /// The case's walk: the normal walk (young body, Steady) with the case's set and slope.
    func parameters(_ labCase: Case) -> WalkParameters {
        WalkParameters(labBody: 0, labSpirit: 1, gait: walks[labCase.walk]!, slopeDegrees: labCase.slopeDegrees)
    }

    /// The repository's copy (found from this file's path, so it works in the checkout and in the Linux check's worktree).
    static func load() throws -> LabFixture {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("tools/figure-rig/fixtures/lab-walk-poses.json")
        return try JSONDecoder().decode(LabFixture.self, from: Data(contentsOf: url))
    }
}
