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
    case pelvis
    case chest
    case cup
    case book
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

    /// Drawn only when its art exists (the toe split, the props, the hair tufts).
    public var isOptional: Bool {
        switch self {
        case .toeFar, .toeNear, .cup, .book, .hairTuftBack, .hairTuftFront: true
        default: false
        }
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
