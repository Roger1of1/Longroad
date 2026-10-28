import Foundation

/// The parts lab's golden poses (`tools/figure-rig/fixtures/lab-walk-poses.json`, written by
/// `tools/figure-rig/export_lab_poses.js` from the lab's own page): the normal walk on 0° and 5°, joints every 16 steps of
/// 1/240 s for 4 s from rest, and every part's skinned mesh at one step. Points are in figure space (PSD px).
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
        let slopeDegrees: Double
        let samples: [Sample]
        let mesh: Mesh
    }

    let stepHz: Double
    let cases: [Case]

    /// The repository's copy (found from this file's path, so it works in the checkout and in the Linux check's worktree).
    static func load() throws -> LabFixture {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("tools/figure-rig/fixtures/lab-walk-poses.json")
        return try JSONDecoder().decode(LabFixture.self, from: Data(contentsOf: url))
    }
}
