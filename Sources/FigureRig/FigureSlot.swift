import Foundation

/// The illustrator's step 2 parts (rig v2, `docs/ui-artist/parts-v2-spec.md` section 4; the lab's `RIG_SLOTS`), back to front:
/// the base draw order. A slot shows one image at a time, its current attachment (the first listed is the default). The
/// first PSD's 20 parts (`FigurePart`) stay the art the app draws until the step 2 art arrives; the action player poses
/// both sets (`FigureActionPlayer.pose()` and `slotPose()`), and clips may swap either set's names (FORMAT.md, "v2 slots").
public enum FigureSlot: String, CaseIterable, Sendable {
    case handFar = "hand_far"
    case forearmFar = "farm_far"
    case upperArmFar = "uarm_far"
    case shinFar = "shin_far"
    case thighFar = "thigh_far"
    case shoeFar = "shoe_far"
    case toeFar = "toe_far"
    case shinNear = "shin_near"
    case thighNear = "thigh_near"
    case shoeNear = "shoe_near"
    case toeNear = "toe_near"
    case neck
    /// A long coat's or a dress's part below the hips (11 November 2026, the grown-up's coat; optional): drawn over the legs and
    /// under the pelvis, its lower part following the thigh in front and the thigh behind (`SlotSkin.skirtBinding`).
    case skirt
    case pelvis
    case chest
    case cup
    case book
    case cane
    case handNear = "hand_near"
    case upperArmNear = "uarm_near"
    case shoulderNear = "shoulder_near"
    case forearmNear = "farm_near"
    case face
    case eye
    case mouth
    case hairTuftBack = "hair_tuft_back"
    case hair
    case hairTuftFront = "hair_tuft_front"
    case scarfTail = "scarf_tail"
    case scarfCollar = "scarf_collar"

    /// The attachments the spec names, the default first; empty for a slot with one image.
    public var attachments: [String] {
        switch self {
        case .handFar: ["relaxed", "open", "fist"]
        case .book: ["open", "closed"]
        case .handNear: ["relaxed", "open", "fist", "scratch", "hold", "palm_up"]
        case .eye: ["open", "half", "closed", "up", "smile"]
        case .mouth: ["smile", "yawn", "content"]
        case .scarfTail: ["blown", "hang"]
        default: []
        }
    }

    /// Drawn only when its art exists (the toe split, the props, the hair tufts, a long coat's skirt).
    public var isOptional: Bool {
        switch self {
        case .toeFar, .toeNear, .skirt, .cup, .book, .cane, .hairTuftBack, .hairTuftFront: true
        default: false
        }
    }

    /// The first PSD's part the slot stands for in a pose of a body drawn in its slots (`PartPose.part`, with `PartPose.image`
    /// the slot's image): the part of the same name, the torso for the pelvis and the chest, the features for the eye and the
    /// mouth, the shoe for its toe, the upper arm for the shoulder cap, the hair for its tufts, the near hand for what it holds, the
    /// near thigh for a skirt (the garment over it; not the torso, which the reading book is drawn after).
    public var part: FigurePart {
        switch self {
        case .handFar: .handFar
        case .forearmFar: .forearmFar
        case .upperArmFar: .upperArmFar
        case .shinFar: .shinFar
        case .thighFar: .thighFar
        case .shoeFar, .toeFar: .shoeFar
        case .shinNear: .shinNear
        case .thighNear, .skirt: .thighNear
        case .shoeNear, .toeNear: .shoeNear
        case .neck: .neck
        case .pelvis, .chest: .torso
        case .cup, .book, .cane, .handNear: .handNear
        case .upperArmNear, .shoulderNear: .upperArmNear
        case .forearmNear: .forearmNear
        case .face: .face
        case .eye, .mouth: .features
        case .hairTuftBack, .hair, .hairTuftFront: .hair
        case .scarfTail: .scarfTail
        case .scarfCollar: .scarfCollar
        }
    }
}

extension FigurePose {
    /// A body's slots as its pose: each slot a part standing for it (`FigureSlot.part`), naming its image (`PartPose.image`),
    /// hidden when its swap hides it, in the slots' order.
    init(_ slots: FigureSlotPose) {
        self.init(parts: slots.slots.map {
            PartPose(part: $0.slot.part, strips: $0.strips, attachment: $0.isHidden ? PartPose.hidden : nil, image: $0.image)
        })
    }
}

/// The figure in the step 2 slots for one frame (rig v2): the slots that have art, back to front (a clip's draw order
/// applied), each with the image it shows. Coordinates as in `FigurePose`.
public struct FigureSlotPose: Sendable, Equatable {
    public var slots: [SlotPose]

    public init(slots: [SlotPose]) {
        self.slots = slots
    }
}

/// One step 2 slot in a frame.
public struct SlotPose: Sendable, Equatable {
    public var slot: FigureSlot
    /// The image drawn: a key of the art (`slot` or `slot.attachment`, or a first-PSD part's name), whose box the strips'
    /// source rects are in. A swap to an attachment the art lacks draws the slot's default image.
    public var image: String
    /// The swap in force (an attachment name, "none" for hidden), or nil: the slot's default.
    public var attachment: String?
    /// Whether the image is a stand-in cut from the first PSD (art/standins), not the illustrator's step 2 art.
    public var isStandIn: Bool
    public var strips: [StripPose]

    public init(slot: FigureSlot, image: String, attachment: String?, isStandIn: Bool, strips: [StripPose]) {
        self.slot = slot
        self.image = image
        self.attachment = attachment
        self.isStandIn = isStandIn
        self.strips = strips
    }

    public var isHidden: Bool { attachment == PartPose.hidden }
}

extension FigureSlot {
    /// The image's box in the PSD (px) for a key of the art (`slot`, `slot.attachment`, or a first-PSD part's name), or nil.
    public static func imageBox(_ key: String) -> RigRect? {
        FigureRigArt.slotImage(key)?.box ?? FigurePart(rawValue: key).map(FigureRigArt.box)
    }
}

/// How the step 2 slots follow the skeleton (the lab's `V2_RULES` over `V1_RULES`), and their lattices.
enum SlotSkin {
    /// How a slot's image deforms: rigid on a bone, as the first PSD's part of the same name, the waist's blend, or the hair.
    enum Rule {
        case rigid(BoneID)
        case part(FigurePart)
        /// Pelvis and chest: rigid on their bones with a blend of ±`RigSkeleton.waistZone` across the waist (no limb curve).
        case waist(BoneID)
        case hair
        /// A skirt: on the pelvis above the hip line, below it on the thighs in front and behind and at the hem on the legs'
        /// hanging maps (`skirtBinding`).
        case skirt
    }

    /// The image keys of the reference's art: the step 2 images, then the first PSD's parts (`imageOf` in the lab).
    static func image(_ key: String) -> (box: RigRect, standIn: Bool, paint: () -> PaintMask)? {
        FigureBodyArt.reference.image(key)
    }

    static func rule(_ slot: FigureSlot, hairBends: Bool, art: FigureBodyArt = .reference) -> Rule {
        let toe = Sides(art.image(FigureSlot.toeNear.rawValue) != nil, art.image(FigureSlot.toeFar.rawValue) != nil)
        switch slot {
        case .shoeFar: return toe.far ? .rigid(.footFar) : .part(.shoeFar)
        case .shoeNear: return toe.near ? .rigid(.footNear) : .part(.shoeNear)
        case .toeFar: return .rigid(.toeFar)
        case .toeNear: return .rigid(.toeNear)
        case .skirt: return .skirt
        case .pelvis: return .waist(.pelvis)
        case .chest: return .waist(.chest)
        case .cup, .book: return .rigid(.handNear)
        case .cane: return .rigid(.cane)
        case .shoulderNear: return .rigid(.shoulderCap)
        case .eye, .mouth: return .rigid(.head)
        case .hairTuftBack: return .rigid(.tuftBack)
        case .hairTuftFront: return .rigid(.tuftFront)
        case .hair: return hairBends ? .hair : .part(.hair)
        default: return .part(FigurePart(rawValue: slot.rawValue)!)
        }
    }

    /// The waist's mesh weights on the skeleton `K` (the lab's `waistMesh`): pelvis below the waist, chest above, blended across it.
    static func waistBinding(at p: Vec2, _ K: RigSkeleton) -> FigureSkin.Binding {
        let d = (p - K.restHip).dot((K.restNeck - K.restHip).normalized) - K.pelvis
        let w = RigMath.ramp(d, -K.waistZone, K.waistZone)
        var binding = FigureSkin.Binding()
        binding.add(.pelvis, 1 - w)
        binding.add(.chest, w)
        return binding
    }

    /// A skirt's share of the legs (the lab's `SKIRT_DEPTH`: of the thigh's length below the hip line, over which the legs take
    /// over from the pelvis) and the middle share of its width over which its front and back blend (`SKIRT_BAND`).
    static let skirtDepth = 0.25
    static let skirtBand = 0.6

    /// A skirt's mesh weights on the skeleton `K` (the lab's `skirtMesh`) for the image whose box (PSD px) is `box`: the pelvis
    /// above the hip line, the legs' share rising below it over `skirtDepth` of the thigh; across the width the thigh in front for
    /// the front and the thigh behind for the back, blended over the middle `skirtBand`; within `FigureSkin.kneeZone` of the knees
    /// and below, the legs' hanging maps instead. At most four bones: the legs' share is whole before the knees' band begins.
    static func skirtBinding(at p: Vec2, box: RigRect, _ K: RigSkeleton) -> FigureSkin.Binding {
        let up = (K.restMid - K.restHip).normalized, forward = Vec2(x: up.y, y: -up.x)
        func depth(_ q: Vec2) -> Double { -(q - K.restHip).dot(up) }
        func fore(_ q: Vec2) -> Double { (q - K.restHip).dot(forward) }
        let thigh = ((K.restKnees.near - K.restHip).length + (K.restKnees.far - K.restHip).length) / 2
        let knee = (depth(K.restKnees.near) + depth(K.restKnees.far)) / 2
        let corners = [(box.x, box.y), (box.x + box.width, box.y), (box.x, box.y + box.height), (box.x + box.width, box.y + box.height)]
            .map { fore(RigSkeleton.rest(Vec2(x: $0.0, y: $0.1))) }
        let low = corners.min()!, high = corners.max()!, middle = (low + high) / 2, half = skirtBand * (high - low) / 2
        let legs = RigMath.ramp(depth(p), 0, skirtDepth * thigh), front = RigMath.ramp(fore(p), middle - half, middle + half)
        let hem = RigMath.ramp(depth(p) - knee, -FigureSkin.kneeZone, FigureSkin.kneeZone)
        var binding = FigureSkin.Binding()
        binding.add(.skirtTop, 1 - legs)
        binding.add(.skirtFront, legs * front * (1 - hem))
        binding.add(.skirtBack, legs * (1 - front) * (1 - hem))
        binding.add(.skirtFrontHem, legs * front * hem)
        binding.add(.skirtBackHem, legs * (1 - front) * hem)
        return binding
    }

    /// A slot's images and their lattices.
    struct Slot: Sendable {
        struct Image: Sendable {
            let key: String
            let standIn: Bool
            let lattice: StripLayout.Part
        }

        let slot: FigureSlot
        /// The default attachment, or nil for a slot with one image.
        let defaultAttachment: String?
        /// By attachment name ("" for a slot with one image).
        let images: [String: Image]

        var defaultImage: Image { images[defaultAttachment ?? ""]! }
    }

    /// The slots `art` draws on the skeleton `K` (the lab's `slotSet`): each attachment's image, the real art winning over a
    /// stand-in (the default may also be the bare `slot` image); a slot without its default's art (the toes, the props, the
    /// tufts) is left out. `sharing`: the same body's slots laid out before with the hair the other way, whose lattices these go on
    /// with; only the hair's own differ (`rule(_:hairBends:art:)`).
    static func layOut(levels: Int, hairBends: Bool, art: FigureBodyArt, skeleton K: RigSkeleton, sharing: [Slot] = []) -> [Slot] {
        FigureSlot.allCases.compactMap { slot -> Slot? in
            if slot != .hair, let known = sharing.first(where: { $0.slot == slot }) { return known }
            let manifest = art.slotManifest(slot.rawValue)
            let defaultAttachment = manifest?.default ?? slot.attachments.first
            var attachments = slot.attachments
            for a in manifest?.attachments ?? [] where !attachments.contains(a) { attachments.append(a) }
            func pick(_ attachment: String?) -> String? {
                let keys = attachment.map { a in ["\(slot.rawValue).\(a)"] + (a == defaultAttachment ? [slot.rawValue] : []) } ?? [slot.rawValue]
                let found = keys.filter { art.image($0) != nil }
                return found.first { art.image($0)?.standIn == false } ?? found.first
            }
            var keys: [String: String] = [:]
            if attachments.isEmpty {
                if let k = pick(nil) { keys[""] = k }
            } else {
                for a in attachments { if let k = pick(a) { keys[a] = k } }
            }
            let defaultName = attachments.isEmpty ? nil : defaultAttachment
            guard keys[defaultName ?? ""] != nil else { return nil }
            let rule = rule(slot, hairBends: hairBends, art: art)
            var images: [String: Slot.Image] = [:]
            for (name, key) in keys {
                let image = art.image(key)!
                let lattice: StripLayout.Part
                switch rule {
                case .rigid(let bone):
                    lattice = StripLayout.layOut(.slotImage(slot, key), rigid: bone, box: image.box, axis: nil, levels: levels,
                                                 mask: image.paint, binding: { _ in FigureSkin.Binding() })
                case .part(let part):
                    let bone = FigureSkin.bends(part) ? FigureSkin.restAxis(part, K) : nil
                    lattice = StripLayout.layOut(.slotImage(slot, key), rigid: FigureSkin.rigidBone(part), box: image.box, axis: bone,
                                                 levels: levels, mask: image.paint, binding: { FigureSkin.binding(part, at: $0, K) })
                case .waist(let bone):
                    let axis = (from: K.landmark("hip"), to: K.landmark("neckBase"))
                    lattice = StripLayout.layOut(.slotImage(slot, key), rigid: bone, box: image.box, axis: axis, levels: levels,
                                                 mask: image.paint, binding: { waistBinding(at: $0, K) })
                case .hair:
                    lattice = StripLayout.layOut(.slotImage(slot, key), rigid: .head, box: image.box, axis: FigureSkin.hairAxis(K),
                                                 levels: levels, mask: image.paint, binding: { FigureSkin.hairBinding(at: $0, K) })
                case .skirt:
                    // its tiles laid down the pelvis's axis from the hip (PSD px, y down)
                    let hip = K.landmark("hip"), down = Vec2(x: K.restHip.x - K.restMid.x, y: K.restMid.y - K.restHip.y) * RigSkeleton.unit
                    let axis = (from: hip, to: hip + down), box = image.box
                    lattice = StripLayout.layOut(.slotImage(slot, key), rigid: .pelvis, box: box, axis: axis, levels: levels,
                                                 mask: image.paint, binding: { skirtBinding(at: $0, box: box, K) })
                }
                images[name] = Slot.Image(key: key, standIn: image.standIn, lattice: lattice)
            }
            return Slot(slot: slot, defaultAttachment: defaultName, images: images)
        }
    }

    /// The reference's default layout's slots (the step 2 stand-ins cut from the first PSD), built once.
    static let defaultSlots = layOut(levels: StripLayout.defaultLevels, hairBends: true, art: .reference, skeleton: .reference)
}

extension StripLayout {
    /// The frame in the step 2 slots: every slot with art, its attachment's image (`attachments` in the slots' names), its
    /// strips, then `order`'s moves. The body's own slots for a body drawn in them (`bodySlots`), else the reference's stand-ins.
    func slotPose(_ skin: FigureSkin, attachments: [String: String], order: FigureClip.DrawOrder?) -> FigureSlotPose {
        let slots = bodySlots ?? (levels == Self.defaultLevels && hairBends
            ? SlotSkin.defaultSlots : SlotSkin.layOut(levels: levels, hairBends: hairBends, art: .reference, skeleton: .reference))
        var out = slots.map { s -> SlotPose in
            let attachment = attachments[s.slot.rawValue]
            let image = attachment.flatMap { s.images[$0] } ?? s.defaultImage
            return SlotPose(slot: s.slot, image: image.key, attachment: attachment, isStandIn: image.standIn, strips: placed(image.lattice, skin))
        }
        if let order {
            let names = ArtSet.order(out.map(\.slot.rawValue), order.moves)
            out = names.compactMap { name in out.first { $0.slot.rawValue == name } }
        }
        // A coat squeezed to a band on the ground is drawn over the hip part, so the two overlap and the trousers behind show through no seam.
        if skin.skirtOverHip, let from = out.firstIndex(where: { $0.slot == .skirt }), let to = out.firstIndex(where: { $0.slot == .pelvis }), from < to {
            let skirt = out.remove(at: from)
            out.insert(skirt, at: to)   // the pelvis moved one place down: the skirt now follows it
        }
        return FigureSlotPose(slots: out)
    }
}

/// The two art sets a pose can be drawn with (the lab's `parts` option), and the names a clip's swaps take in each (the lab's
/// `SWAP_ALIASES` and `swapsFor`).
enum ArtSet: Sendable {
    /// The first PSD's 20 parts.
    case firstPSD
    /// The step 2 slots.
    case slots

    private static let firstPSDNames = Set(FigurePart.allCases.map(\.rawValue))
    private static let slotNames = Set(FigureSlot.allCases.map(\.rawValue))

    /// The swaps the other set's names stand for, `part@attachment` (or `part@*`): `*` is the same attachment; an empty
    /// result drops the swap.
    private static let aliases: [ArtSet: [String: [(String, String)]]] = [
        .slots: [
            "features@eyesHalf": [("eye", "half")], "features@eyesClosed": [("eye", "closed")],
            "features@none": [("eye", "none"), ("mouth", "none")], "eye_hi@*": [], "torso@*": [("chest", "*"), ("pelvis", "*")],
        ],
        .firstPSD: [
            "eye@half": [("features", "eyesHalf"), ("eye_hi", "eyesHalf")], "eye@closed": [("features", "eyesClosed"), ("eye_hi", "none")],
            "eye@none": [("eye_hi", "none")], "eye@*": [], "mouth@*": [], "hand_near@relaxed": [], "hand_far@relaxed": [],
            "scarf_tail@blown": [], "chest@none": [("torso", "none")], "chest@*": [], "pelvis@*": [],
        ],
    ]

    /// Swaps (part or slot → attachment, in the order they were first set) in this set's names: an alias where there is
    /// one, else the swap itself when the set has that part, else nothing.
    func names(_ swaps: [(String, String)]) -> [String: String] {
        let own = self == .firstPSD ? Self.firstPSDNames : Self.slotNames
        let table = Self.aliases[self]!
        var out: [String: String] = [:]
        for (key, value) in swaps {
            if let alias = table["\(key)@\(value)"] ?? table["\(key)@*"] {
                for (k, v) in alias { out[k] = v == "*" ? value : v }
            } else if own.contains(key) {
                out[key] = value
            }
        }
        return out
    }

    /// The blink (`eyesHalf` or `eyesClosed`) and, with the slots, the look-at's eyes, unless a clip shows its own eyes.
    func addEyes(_ attachments: inout [String: String], blink: String?, lookEyes: String?) {
        switch self {
        case .firstPSD:
            guard let blink, attachments["features"] == nil else { return }
            attachments["features"] = blink
            if attachments["eye_hi"] == nil { attachments["eye_hi"] = blink == Automatic.eyesHalf ? Automatic.eyesHalf : PartPose.hidden }
        case .slots:
            guard attachments["eye"] == nil else { return }
            if let blink {
                attachments["eye"] = blink == Automatic.eyesHalf ? "half" : "closed"
            } else if let lookEyes {
                attachments["eye"] = lookEyes
            }
        }
    }

    /// Back-to-front names after draw-order moves (the lab's `orderParts`): each move puts its names (those drawn, in the
    /// listed order) just after `after` or just before `before`; after an absent name moves them to the back, before an
    /// absent name to the front.
    static func order(_ names: [String], _ moves: [FigureClip.Move]) -> [String] {
        var out = names
        for m in moves {
            let moved = m.move.filter { out.contains($0) }
            let rest = out.filter { !moved.contains($0) }
            var at: Int
            if let before = m.before {
                at = rest.firstIndex(of: before) ?? -1
            } else {
                at = (rest.firstIndex(of: m.after ?? "") ?? -1) + 1
            }
            if at < 0 { at = rest.count }
            out = Array(rest[..<at]) + moved + Array(rest[at...])
        }
        return out
    }
}
