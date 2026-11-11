import Foundation
@testable import FigureRig

/// The parts lab on another body (`tools/figure-rig/fixtures/lab-character-<id>.json`, written by
/// `tools/figure-rig/export_clip_poses.js --character <id>` from `lab/rig.js` and the lab's `characters/<id>/`): the rig's measures,
/// the body's walk from rest on 0° and 5° and its stand (joints every 32 steps in figure space, its slots' skinned meshes at one
/// step), and the lab's player on it with every clip retargeted (sequences and stills, as `ClipFixture`'s, in the step 2 slots'
/// names). The bodies are the TEST-ONLY `test_elder` and `test_child`, whose tables (`figure-body-<id>.json`) live in
/// App/Debug/FigureBodies, and the illustrator's older man, `old` (10 November 2026), who ships (Sources/FigureRig/Resources)
/// and holds a cane in his near hand (character.json `holds`), and her grown-up, `middle` (11 November 2026), who ships and wears
/// a long coat whose part below the hips is the `skirt` slot (`skirtStills`: its mesh where the hem hangs from the knees).
struct CharacterFixture: Decodable {
    struct Consts: Decodable {
        struct Arm: Decodable {
            let UARM: Double
            let FARM: Double
        }

        struct Local: Decodable {
            let a: Double
            let b: Double
        }

        let THIGH: Double
        let SHIN: Double
        let LEG: Double
        let KB: Double
        let HEEL: Double
        let ANK: Double
        let BALL: Double
        let PELVIS: Double
        let CHEST: Double
        let NECK: Double
        let HAND: Double
        let HEAD_SIZE: Double
        let STAND_HIP: Double
        let STAND_FEET: [Double]
        let REST_LEAN: [Double]
        let REST_CHEST: Double
        let REST_UARM0: Double
        let REST_EYE: [Double]
        let TUFT_ROOT: [[Double]]
        let WAIST: [Double]
        let arms: [Arm]
        let shoulderLocal: [Local]
    }

    struct Leg: Decodable {
        let knee: [Double]
        let ankle: [Double]
        let pitchDeg: Double
        let toeDeg: Double
    }

    struct Arm: Decodable {
        let shoulder: [Double]
        let elbow: [Double]
        let wrist: [Double]
        let hand: [Double]
        let bowUnits: Double
    }

    struct WalkSample: Decodable {
        let step: Int
        let phase: Double
        let distance: Double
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

    struct MeshPart: Decodable {
        let image: String
        let vertices: Int
        let positions: [Double]
    }

    struct Mesh: Decodable {
        let step: Int
        let parts: [String: MeshPart]
    }

    struct Walk: Decodable {
        let posture: String
        let slopeDegrees: Double
        let samples: [WalkSample]
        let mesh: Mesh?
    }

    struct SlotAttachments: Decodable, Equatable {
        let step: Int
        let swaps: [String: String]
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

    struct SlotMesh: Decodable {
        let step: Int
        let parts: [String: MeshPart]
    }

    struct Sequence: Decodable {
        let name: String
        let slopeDegrees: Double
        let seed: UInt32
        let options: ClipFixture.PlayerOptions?
        let steps: Int
        let script: [ClipFixture.Command]
        let samples: [ClipFixture.Sample]
        let events: [ClipFixture.EventRecord]
        let slotAttachments: [SlotAttachments]
        let locomotion: [ClipFixture.Locomotion]
        let slotMeshes: [SlotMesh]
    }

    struct Still: Decodable {
        let clip: String
        let t: Double
        let slopeDegrees: Double
        let front: Int
        let seat: [String: Double]?
        let root: Double
        let headAngleDeg: Double
        let hip: [Double]
        let spineMid: [Double]
        let neck: [Double]
        let headBase: [Double]
        let head: [Double]
        let legs: [ClipFixture.Leg]
        let arms: [ClipFixture.Arm]
        let tail: [[Double]]
        let slotSwaps: [String: String]
        let order: FigureClip.Value?
        let look: ClipFixture.Look?
    }

    struct Player: Decodable {
        let walk: String
        let body: Int
        let spirit: Int
    }

    /// A body with a skirt: the skirt's skinned mesh (world PSD px) in a still of a clip (the lab's evalStatic, posed).
    struct SkirtStill: Decodable {
        let clip: String
        let t: Double
        let slopeDegrees: Double
        let front: Int
        let seat: [String: Double]?
        let mesh: MeshPart
    }

    let character: String
    let stepHz: Double
    let player: Player
    let consts: Consts
    let walks: [Walk]
    let testClips: [String: String]
    let sequences: [Sequence]
    let stills: [Still]
    /// A body with a skirt only (nil otherwise).
    let skirtStills: [SkirtStill]?

    /// The bodies the fixtures are made on: the TEST-ONLY ones, the older man and the grown-up.
    static let bodies = ["test_elder", "test_child", "old", "middle"]
    /// The TEST-ONLY ones.
    static let testBodies = ["test_elder", "test_child"]

    static func load(_ id: String) throws -> CharacterFixture {
        let url = ClipFixture.repository.appendingPathComponent("tools/figure-rig/fixtures/lab-character-\(id).json")
        return try JSONDecoder().decode(CharacterFixture.self, from: Data(contentsOf: url))
    }

    /// A body's tables, read by path: a TEST-ONLY body's from App/Debug/FigureBodies (bundled only in the app's Debug
    /// configuration), a shipping body's from FigureRig's resources.
    static func bodyURL(_ id: String) -> URL {
        ClipFixture.repository.appendingPathComponent(id.hasPrefix("test_") ? "App/Debug/FigureBodies/figure-body-\(id).json"
                                                                            : "Sources/FigureRig/Resources/figure-body-\(id).json")
    }

    static func body(_ id: String) throws -> FigureBody {
        try FigureBody.load(contentsOf: bodyURL(id))
    }

    /// The bundled clips and the test clips.
    func library() throws -> FigureClipLibrary {
        var library = try FigureClipLibrary.loadBundled()
        for text in testClips.values { library.add(try FigureClip(json: Data(text.utf8))) }
        return library
    }
}
