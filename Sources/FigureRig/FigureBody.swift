import Foundation

/// A body the figure can be drawn as (docs/handoffs/characters.md): the reference figure, `young` (the illustrator's first PSD,
/// the body the clips, the poses and the walks are written for), or another age or build the illustrator paints in parts, which
/// the parts lab imports (`tools/character.py add`, `characters/<id>/`) and `tools/figure-rig/gen_art.py` writes for the app as
/// `figure-body-<id>.json` (format `longroad-figure-body`, version 1): its art tables (each image's box and painted cells, its
/// landmarks, its slots), its walk, its style and how it stands.
///
/// Everything that poses a figure takes a body (`FigureRig`, `FigureActionPlayer`, `FigureActionStage`, `FigureRigFrame.drawn`,
/// `FigureActionPlayer.still(of:at:)`), `reference` by default. The reference poses exactly as before bodies existed, bit for
/// bit, drawn in the first PSD's 20 parts. Another body is measured against it as the lab measures a character (`RigSkeleton`),
/// walks its own walk scaled to its legs, plays every clip retargeted onto it (`FigureActionPlayer`, "Characters and
/// retargeting" in clips/FORMAT.md), and is drawn in its own step 2 slots: each `PartPose` of its poses names the image it draws
/// (`PartPose.image`).
///
/// Which body a person sees is not decided here (Roger's open decision: their own age, or an age that follows body state):
/// SceneRendering draws the reference unless its environment names another (`SceneFigureBody`).
///
/// A final class: one pointer in every rig, player and stage that holds it, and its lattices are built once.
public final class FigureBody: Sendable {
    /// The reference figure: the first PSD (`FigureRigArt`).
    public static let reference = FigureBody()

    /// The registry id (`characters/index.json`): "young" for the reference.
    public let id: String
    /// Its title in the lab (Chinese, as the lab's pickers show it).
    public let title: String
    /// `child`, `young`, `middle` or `old` (`FigureAge`), or nil.
    public let age: String?
    /// The figure it is an age of (character.json `family`: the person's sex and look, which they will pick themselves; Roger, 9
    /// November 2026): `FigureBodyCatalog.referenceFamily` for the first PSD's figure and a body that names none.
    public let family: String
    /// A body made for tests from the reference's own pixels (`tools/make_test_bodies.py`): never shipped, never art. Its files
    /// live where only DEBUG builds and the tests see them.
    public let isTestOnly: Bool
    /// The walk it walks by default (a `walk-variants.json` key: character.json's `walk`, else its age's), and the set itself, in
    /// the reference's units (the walk scales it to the body's legs).
    public let walkName: String
    public let gait: WalkGait
    /// Its style (character.json `style`): the spirit its walk is shown with (the lab's row, 0 Go to 3 Recover) and the tempo its
    /// clips play at (1 as written; an older body 1.15, slower).
    public let spirit: Int
    public let tempo: Double

    let art: FigureBodyArt
    let skeleton: RigSkeleton
    /// The step 2 slots' lattices at the default levels, the hair rigid (the walk) and bending (the action player), which share all but
    /// the hair's; nil for the reference, which is drawn in the first PSD's parts (`StripLayout`'s own lattices).
    let slots: (rigidHair: [SlotSkin.Slot], bendingHair: [SlotSkin.Slot])?

    /// Whether this is the reference figure.
    public var isReference: Bool { skeleton.isReference }

    /// The body's legs over the reference's: what its walk's lengths, the stand's feet and the player's steps scale by.
    public var legScale: Double { skeleton.kb }

    /// The file a body's tables are bundled as (`figure-body-<id>.json`).
    public static func resourceName(_ id: String) -> String { "figure-body-" + id }

    /// The format a body's file says it is.
    public static let format = "longroad-figure-body"
    public static let formatVersion = 1

    private init() {
        id = "young"
        title = "年轻"
        age = "young"
        family = FigureBodyCatalog.referenceFamily
        isTestOnly = false
        walkName = "C"
        gait = WalkParameters.defaultGait
        spirit = 1
        tempo = 1
        art = .reference
        skeleton = .reference
        slots = nil
    }

    /// A body from its file (`figure-body-<id>.json`, written by tools/figure-rig/gen_art.py from the lab's `characters/<id>/`).
    /// A file of another format or version, a walk the rig does not know, a landmark the skeleton needs that is missing, or an
    /// image whose painted cells do not fit its box is refused (`DecodingError`).
    public convenience init(json data: Data) throws {
        let file = try JSONDecoder().decode(FigureBodyFile.self, from: data)
        try self.init(file: file)
    }

    /// The body in the file at `url`.
    public static func load(contentsOf url: URL) throws -> FigureBody {
        try FigureBody(json: Data(contentsOf: url))
    }

    /// A body bundled with the rig (`Resources/figure-body-<id>.json`, the bodies that ship), or nil: the reference for "young",
    /// nil for an id the bundle does not have or a file it cannot read. TEST-ONLY bodies are never bundled here.
    public static func bundled(_ id: String) -> FigureBody? {
        if id == reference.id { return reference }
        guard let url = Bundle.module.url(forResource: resourceName(id), withExtension: "json") else { return nil }
        return try? load(contentsOf: url)
    }

    private init(file: FigureBodyFile) throws {
        func refuse(_ message: String) -> DecodingError {
            DecodingError.dataCorrupted(DecodingError.Context(codingPath: [], debugDescription: message))
        }
        guard file.format == Self.format, file.version == Self.formatVersion else {
            throw refuse("not a \(Self.format) file of version \(Self.formatVersion): \(file.format) \(file.version)")
        }
        guard file.id != Self.reference.id, !file.id.isEmpty else { throw refuse("the reference figure is not read from a file") }
        guard let gait = WalkGait.preset(named: file.walk) else { throw refuse("\(file.id): no walk named \(file.walk)") }
        let landmarks = try file.landmarks.mapValues { pair -> Vec2 in
            guard pair.count == 2, pair.allSatisfy(\.isFinite) else { throw refuse("\(file.id): a landmark is not a point") }
            return Vec2(x: pair[0], y: pair[1])
        }
        let missing = FigureBodyArt.requiredLandmarks.filter { landmarks[$0] == nil }
        guard missing.isEmpty else { throw refuse("\(file.id): no \(missing.joined(separator: ", ")) among the landmarks") }
        var images: [String: FigureBodyArt.Image] = [:]
        for (key, image) in file.images {
            guard image.bbox.count == 4, image.bbox.allSatisfy(\.isFinite), image.bbox[2] > image.bbox[0], image.bbox[3] > image.bbox[1]
            else { throw refuse("\(file.id): \(key)'s box is not a box") }
            let box = RigRect(x: image.bbox[0], y: image.bbox[1], width: image.bbox[2] - image.bbox[0], height: image.bbox[3] - image.bbox[1])
            let columns = Int((box.width / FigureRigArt.paintCell).rounded(.up)), rows = Int((box.height / FigureRigArt.paintCell).rounded(.up))
            let digits = image.paint.hex.utf8.filter { (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) || (UInt8(ascii: "a")...UInt8(ascii: "f")).contains($0) }
            guard image.paint.columns == columns, image.paint.rows == rows, digits.count * 4 >= columns * rows,
                  digits.contains(where: { $0 != UInt8(ascii: "0") })
            else { throw refuse("\(file.id): \(key)'s painted cells do not fit its box, or it holds no paint") }
            images[key] = FigureBodyArt.Image(box: box, standIn: image.standIn ?? false,
                                              paint: PaintMask(columns: columns, rows: rows, hex: image.paint.hex))
        }
        guard let canvas = file.canvas, canvas.count == 2 else { throw refuse("\(file.id): no canvas") }
        let ground = file.ground.flatMap { $0.count == 2 ? Vec2(x: $0[0], y: $0[1]) : nil }
        let art = FigureBodyArt(
            isReference: false, canvas: Vec2(x: canvas[0], y: canvas[1]), images: images,
            slots: file.slots.mapValues { (default: $0.default, attachments: $0.attachments ?? []) }, ground: ground
        )
        let lean = file.stand?.lean
        if let lean, lean.count != 3 || !lean.allSatisfy(\.isFinite) { throw refuse("\(file.id): stand.lean is not three angles") }
        var character = RigSkeleton.Character(reference: FigureRigArt.Landmark.byName, standHip: file.stand?.hipHeight, standLean: lean)
        if let holds = file.holds {
            let angles = holds.pose.stand.angles + holds.pose.walk.angles
            guard holds.hand == "near", holds.tip.count == 2, (holds.tip + angles).allSatisfy(\.isFinite),
                  FigureSlot(rawValue: holds.prop)?.isOptional == true, images[holds.prop] != nil
            else { throw refuse("\(file.id): holds is not a prop with its image held in the near hand") }
            character.holds = (Vec2(x: holds.tip[0], y: holds.tip[1]), holds.pose.stand.angles, holds.pose.walk.angles)
            if let plant = holds.plant {
                let numbers = [plant.stance, plant.ahead, plant.lift, plant.stand.ahead, plant.stand.tilt] + plant.tilt
                // (The lift must be above 0: the seated stick's arc divides by it, `RigSkeleton.plantSeated`; 20 November 2026.)
                guard plant.with == "far" || plant.with == "near", plant.tilt.count == 2, numbers.allSatisfy(\.isFinite),
                      plant.stance > 0, plant.stance < 1, plant.lift > 0
                else { throw refuse("\(file.id): holds.plant is not a step of its prop") }
                let unit = RigSkeleton.unit
                character.plant = RigSkeleton.Plant(
                    side: plant.with == "near" ? 0 : 1, stance: plant.stance, ahead: plant.ahead / unit, lift: plant.lift / unit,
                    tilt: (plant.tilt[0] * RigMath.degree, plant.tilt[1] * RigMath.degree),
                    standAhead: plant.stand.ahead / unit, standTilt: plant.stand.tilt * RigMath.degree
                )
            }
        }
        if let seat = file.seat {
            guard seat.feetAhead.count == 2, seat.feetAhead.allSatisfy({ $0.isFinite && $0 > 0 }) else {
                throw refuse("\(file.id): seat.feetAhead is not two distances")
            }
            character.seatFeet = (seat.feetAhead[0] / RigSkeleton.unit, seat.feetAhead[1] / RigSkeleton.unit)
        }
        if let far = file.arms?.far {
            guard far == "still" || far == "swing" else { throw refuse("\(file.id): arms.far is neither still nor swing") }
            character.farArmStill = far == "still"
        }
        if let skirt = images[FigureSlot.skirt.rawValue] {
            character.skirtBottom = skirt.box.y + skirt.box.height
            character.skirtSides = (skirt.box.x, skirt.box.x + skirt.box.width)
            character.skirtBox = skirt.box
        }
        let skeleton = RigSkeleton(landmarks: landmarks, character: character)
        // A held prop has a length (its tip away from the hand): the seated stick divides by it (`RigSkeleton.plantSeated`).
        if character.holds != nil, !(skeleton.propLength > 0) { throw refuse("\(file.id): holds.tip is where the hand holds the prop") }
        id = file.id
        title = file.title ?? file.id
        age = file.age
        family = file.family ?? FigureBodyCatalog.referenceFamily
        isTestOnly = file.testOnly ?? false
        walkName = file.walk
        self.gait = gait
        spirit = min(max(file.style?.spirit ?? 1, 0), 3)
        let tempo = file.style?.tempo ?? 1
        self.tempo = tempo.isFinite && tempo > 0 ? tempo : 1
        self.art = art
        self.skeleton = skeleton
        let rigidHair = SlotSkin.layOut(levels: StripLayout.defaultLevels, hairBends: false, art: art, skeleton: skeleton)
        slots = (rigidHair, SlotSkin.layOut(levels: StripLayout.defaultLevels, hairBends: true, art: art, skeleton: skeleton, sharing: rigidHair))
        let drawn = Set(rigidHair.map(\.slot))
        let needed: [FigureSlot] = [.thighNear, .thighFar, .shinNear, .shinFar, .shoeNear, .shoeFar, .pelvis, .chest, .neck, .face, .hair,
                                    .upperArmNear, .upperArmFar, .forearmNear, .forearmFar, .handNear, .handFar]
        let absent = needed.filter { !drawn.contains($0) }
        guard absent.isEmpty else { throw refuse("\(file.id): no image for \(absent.map(\.rawValue).joined(separator: ", "))") }
    }

    /// The keys of the images a body drawn in its own slots draws (`PartPose.image`: `slot` or `slot.attachment`), sorted; none
    /// for the reference, whose parts are `FigurePart`s.
    public var imageKeys: [String] { art.images.keys.sorted() }

    /// The box (PSD px) of the image `key`, the space its strips' source rects are in; nil for a key the body does not have.
    public func imageBox(_ key: String) -> RigRect? { isReference ? nil : art.images[key]?.box }

    /// The image file of `key` for the body `id`, as tools/watercolor-art/build_figure_parts.py names it (without the `.png`):
    /// `figure-part-<id>-<key>`, the key's dot an `@` (`figure-part-middle-eye@open`).
    public static func imageResource(_ id: String, _ key: String) -> String {
        "figure-part-" + id + "-" + key.replacingOccurrences(of: ".", with: "@")
    }

    /// A point of the ground the body's drawn soles stand on (PSD px), for its drawn pose; nil for the reference (the renderer's
    /// table has its own).
    public var drawnGround: FigureJoints.Point? { art.ground.map { FigureJoints.Point(x: $0.x, y: $0.y) } }

    /// `parameters` walking this body's own walk (its `gait`; the body, the spirit and the slope as given).
    public func walking(_ parameters: WalkParameters) -> WalkParameters {
        var p = parameters
        p.gait = gait
        return p
    }

    /// How far the hip travels in one cycle of `parameters`' walk on this body, PSD px along the horizontal (two steps): the
    /// walk's lengths are on its legs.
    public func distancePerCycle(_ parameters: WalkParameters) -> Double {
        skeleton.walking(parameters).distancePerCycle
    }
}

extension FigureBody: Equatable {
    /// Bodies are equal when they are the same body (one object per file read).
    public static func == (a: FigureBody, b: FigureBody) -> Bool { a === b }
}

extension FigureBody: Hashable {
    public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

/// A body's art as the rig reads it, in its canvas's pixels (y down): the reference's (`FigureRigArt`: the first PSD's 20 parts
/// and the step 2 stand-ins cut from them) or another body's tables (`FigureBody`'s file): its step 2 images (the illustrator's
/// layers over the stand-ins the lab made for what she has not painted yet) and their slots.
struct FigureBodyArt: Sendable {
    struct Image: Sendable {
        let box: RigRect
        let standIn: Bool
        let paint: PaintMask
    }

    /// The landmarks every body has (the delivery's 15 pivots, and what the importer carries over from the first PSD).
    static let requiredLandmarks = ["hip", "neckBase", "headBase", "kneeN", "ankleN", "heelN", "toeN", "kneeF", "ankleF", "heelF", "toeF",
                                    "shoulderN", "elbowN", "wristN", "shoulderF", "elbowF", "wristF", "scarfKnot", "scarfTip"]

    let isReference: Bool
    let canvas: Vec2
    /// Another body's images by key (`slot` or `slot.attachment`); empty for the reference, whose images are `FigureRigArt`'s.
    let images: [String: Image]
    /// Another body's slots: default attachment and attachments, by slot name.
    let slots: [String: (default: String?, attachments: [String])]
    /// A point of the ground the drawn soles stand on (PSD px: midway between the shoes' lowest ink), for the drawn pose; nil for
    /// the reference, whose point the renderer's table holds.
    let ground: Vec2?

    static let reference = FigureBodyArt(isReference: true, canvas: FigureRigArt.canvas, images: [:], slots: [:], ground: nil)

    /// An image of the art by key (the lab's `imageOf`): for the reference, a step 2 stand-in, else a first-PSD part of that name;
    /// for another body, its own image.
    func image(_ key: String) -> (box: RigRect, standIn: Bool, paint: () -> PaintMask)? {
        if isReference {
            if let image = FigureRigArt.slotImage(key) { return (image.box, image.standIn, { image.paint }) }
            if let part = FigurePart(rawValue: key) { return (FigureRigArt.box(part), false, { FigureRigArt.paint(part) }) }
            return nil
        }
        guard let image = images[key] else { return nil }
        return (image.box, image.standIn, { image.paint })
    }

    /// The slot's manifest from the art (default attachment, attachments), over `FigureSlot`'s own lists.
    func slotManifest(_ slot: String) -> (default: String?, attachments: [String])? {
        isReference ? FigureRigArt.slotManifest(slot) : slots[slot]
    }
}

/// `figure-body-<id>.json` (tools/figure-rig/gen_art.py): what `FigureBody(json:)` reads. Unknown keys are ignored (the file
/// also records its sources and, for a TEST-ONLY body, a marker the release check looks for).
private struct FigureBodyFile: Decodable {
    struct Image: Decodable {
        struct Paint: Decodable {
            let columns: Int
            let rows: Int
            let hex: String
        }

        let bbox: [Double]
        let standIn: Bool?
        let paint: Paint
    }

    struct Slot: Decodable {
        let `default`: String?
        let attachments: [String]?
    }

    struct Style: Decodable {
        let spirit: Int?
        let tempo: Double?
    }

    struct Stand: Decodable {
        let hipHeight: Double?
        let lean: [Double]?
    }

    /// A prop held (character.json `holds`): the hand (only "near"), the prop's slot, its tip in the drawing (PSD px) and the
    /// arm's pose against the chest standing and walking (degrees).
    struct Holds: Decodable {
        struct Pose: Decodable {
            let uarm: Double
            let farm: Double
            let hand: Double
            var angles: [Double] { [uarm, farm, hand] }
        }

        struct Poses: Decodable {
            let stand: Pose
            let walk: Pose
        }

        /// Its step (version 2): the leg it steps with ("far" or "near"), the share of the cycle it stands, where it stands ahead
        /// of the hip in the stance's middle and its tip's lift (PSD px), its lean at the landing and at the lift (degrees), and
        /// standing, where it stands ahead of the stand's root (PSD px) and its lean.
        struct Plant: Decodable {
            struct Stand: Decodable {
                let ahead: Double
                let tilt: Double
            }

            let with: String
            let stance: Double
            let ahead: Double
            let lift: Double
            let tilt: [Double]
            let stand: Stand
        }

        let hand: String
        let prop: String
        let tip: [Double]
        let pose: Poses
        let plant: Plant?
    }

    /// The seat on the ground (character.json `seat`): how far ahead of the hip the front and the back foot's ankle sit (PSD px).
    struct Seat: Decodable {
        let feetAhead: [Double]
    }

    /// How the arms move in the walk and the stand (character.json `arms`): the far arm "still" (as drawn against the chest) or
    /// "swing" (the default).
    struct Arms: Decodable {
        let far: String?
    }

    let format: String
    let version: Int
    let id: String
    let title: String?
    let age: String?
    let family: String?
    let testOnly: Bool?
    let walk: String
    let style: Style?
    let stand: Stand?
    let arms: Arms?
    let holds: Holds?
    let seat: Seat?
    let canvas: [Double]?
    let ground: [Double]?
    let landmarks: [String: [Double]]
    let images: [String: Image]
    let slots: [String: Slot]
}
