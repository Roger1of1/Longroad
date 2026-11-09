import Foundation

/// A keyframed action for the figure: sit down, scratch the head, stretch, … The contract is the parts lab's clip format,
/// versions 1 to 5 (`examples/character-parts-lab/clips/FORMAT.md`; `parseClip` in `lab/rig.js` is its JavaScript reader),
/// and `FigureActionPlayer` plays it over the walk and the stand.
///
/// Space and units are the lab's: 1 unit = 240 PSD px, x the way the figure faces, y up; degrees; seconds. Every bone channel is
/// absolute in its parent's frame (FORMAT.md, "Skeleton"), so a clip blends with the walk and the stand bone by bone.
///
/// Versions (FORMAT.md, "Versioning"): version 2 is additive, so this reader reads version 1 files exactly as before and
/// version 2 files with their additions (key slopes `tin`/`tout`, `layer.reference`, postures, weighted `exit.next`, the
/// look-at and the hands' bone spaces with `rot`, `reach` and `fold`, the step 2 slots, draw-order moves, `pins`, `springs`),
/// and version 3 files with theirs (the feet by stance, `footFront` and `footBack`, and foot targets `relative` to the foot's
/// contact), version 4 files with theirs (a cyclic loop, `loop.cyclic`, and `overlap`), and version 5 files with theirs (the
/// parts' corrective deformations, `deform`; `FigureDeform.swift`). A file that uses a key of a later version than it says is
/// refused, as the lab refuses it; versions from 6 on are refused. A key this reader does not know at all (at any level,
/// including bones, channels and effectors it does not know) is skipped rather than refused, so a file that only adds keys
/// still reads; part swaps are kept by slot name as strings. `deform` is read exactly as the lab reads it: an unknown part or
/// slot, or an unknown key in a part's deformation, is refused there.
/// That is why a new key raises the version: an older reader refuses the file instead of playing it without the key.
/// Everything the reader does read is checked as `parseClip` checks it, and a problem throws `FormatError` listing every
/// problem found. It also refuses, as `clip.schema.json` does, an event that is neither one of the format's
/// (`footPlant`, `loopStart`, `canInterrupt`, `contact`) nor a custom one (`x`, a capital, letters and digits), an event's
/// `data` that is not an object, and a title or a note that is not text; and what would only break the maths (`main`'s first
/// port of the reader, merged on 31 October 2026): a number that is not finite or is larger than `maxMagnitude`, and a stage
/// slope of 90° or more either way.
public struct FigureClip: Sendable, Equatable {
    /// The largest number a clip may hold (seconds, lab units, degrees, slopes): far beyond any pose, small enough that
    /// nothing overflows.
    public static let maxMagnitude = 1e6
    /// The events the format names (FORMAT.md, "Events"); a custom event is `x`, a capital, then letters and digits.
    public static let eventNames: Set<String> = ["footPlant", "loopStart", "canInterrupt", "contact"]

    /// The value of `format`.
    public static let format = "longroad-clip"
    /// The newest version this reader implements. It reads versions 1 to 5 (and 1.x to 5.x).
    public static let version = 5

    /// The skeleton's bones as clips name them (FORMAT.md): 0 is the near side (towards the viewer), 1 the far side.
    public enum Bone: String, CaseIterable, Sendable {
        case root, hip, pelvis, chest, neck, head
        case shoulder0, uarm0, farm0, hand0, shoulder1, uarm1, farm1, hand1
        case thigh0, shin0, foot0, toe0, thigh1, shin1, foot1, toe1

        /// `root`, `hip` and the shoulders move (channels `x` and `y`); the other bones turn (`rot`).
        public var moves: Bool { self == .root || self == .hip || self == .shoulder0 || self == .shoulder1 }
        /// The channels the bone has.
        public var channels: [Channel] { moves ? [.x, .y] : [.rot] }
    }

    /// A bone's channel: `x` and `y` (lab units) for the bones that move, `rot` (degrees) for the others.
    public enum Channel: String, CaseIterable, Sendable {
        case x, y, rot
    }

    /// The layer a clip plays on: tracks are composited `body` first, then `gesture`.
    public enum Track: String, CaseIterable, Sendable {
        case body, gesture
    }

    /// How a clip's channels meet the pose below its track.
    public enum BlendMode: String, CaseIterable, Sendable {
        /// Each keyed channel of a masked bone replaces the pose below, by the bone's mask weight.
        case override
        /// Each keyed channel of a masked bone adds to the pose below.
        case additive
    }

    /// Version 2: what an additive clip's absolute keys are measured from (`layer.reference`).
    public enum Reference: String, CaseIterable, Sendable {
        /// The still stand's channels.
        case stand
        /// The clip's own channels at time 0.
        case start
    }

    /// What the clip needs from the locomotion before it starts.
    public enum Entry: String, CaseIterable, Sendable {
        /// The player stops the walk on a foot plant first.
        case stand
        /// It may start over the walk.
        case any
    }

    /// Version 2: the posture a clip starts from or ends in (`entry.posture`, `exit.posture`), for routes and lints; the
    /// player does not read it.
    public enum Posture: String, CaseIterable, Sendable {
        case stand, seated
    }

    /// The IK effectors. The player solves the hip before the forward kinematics, then the feet, then the hands in the order
    /// the clip lists them (`ikOrder`); version 2's `look` comes between the hands outside the head's and the neck's spaces
    /// and those inside them.
    public enum Effector: String, CaseIterable, Sendable {
        case hip, foot0, foot1, hand0, hand1
        /// Version 2: the head's gaze (FORMAT.md, "Look-at").
        case look
        /// Version 3: the feet by stance, the foot further forward when the clip starts and the other one; the player names
        /// them by side (`foot0`, `foot1`) when the clip starts (FORMAT.md, "Feet by stance and relative foot targets").
        case footFront, footBack

        /// The channels its target may key besides `weight`.
        public var channels: [TargetChannel] {
            switch self {
            case .hip, .look: [.x, .y]
            case .foot0, .foot1, .footFront, .footBack: [.x, .y, .roll]
            case .hand0, .hand1: [.x, .y, .rot]
            }
        }

        /// The channels captured from the pose when they have no keys (a pin).
        public var captured: [TargetChannel] {
            switch self {
            case .foot0, .foot1, .footFront, .footBack: [.x, .y, .roll]
            default: [.x, .y]
            }
        }

        /// Version 3: whether it names a foot by stance.
        public var isStance: Bool { self == .footFront || self == .footBack }

        /// A foot by stance as a side, `front` being the front foot's side (0 near, 1 far); other effectors as they are.
        public func bySide(front: Int) -> Self {
            switch self {
            case .footFront: front == 0 ? .foot0 : .foot1
            case .footBack: front == 0 ? .foot1 : .foot0
            default: self
            }
        }

        /// The spaces its target may be given in.
        public var spaces: [Space] {
            switch self {
            case .hand0: [.head, .chest, .root, .ground, .seat, .pelvis, .neck, .thigh0, .thigh1, .shin0, .shin1, .uarm1, .farm1, .hand1]
            case .hand1: [.head, .chest, .root, .ground, .seat, .pelvis, .neck, .thigh0, .thigh1, .shin0, .shin1, .uarm0, .farm0, .hand0]
            case .foot0, .foot1, .footFront, .footBack: [.ground, .root, .seat]
            case .hip: [.seat, .root, .ground]
            case .look: [.ground, .root, .seat, .chest, .pelvis, .thigh0, .thigh1, .shin0, .shin1, .farm0, .farm1, .hand0, .hand1]
            }
        }

        /// The spaces version 1 had (nil: the effector is new in version 2 or 3).
        var firstSpaces: [Space]? {
            switch self {
            case .hand0, .hand1: [.head, .chest, .root, .ground, .seat]
            case .foot0, .foot1: [.ground, .root, .seat]
            case .hip: [.seat, .root, .ground]
            case .look, .footFront, .footBack: nil
            }
        }
    }

    /// An IK target's channels besides its weight.
    public enum TargetChannel: String, CaseIterable, Sendable {
        case x, y, roll
        /// Version 2, hands: the hand's angle from straight down (+ forward) as it would be with the space in its rest
        /// orientation, so the hand turns with the space.
        case rot
    }

    /// The frame an IK target is given in (FORMAT.md, "IK targets"); x forward, y up.
    public enum Space: String, CaseIterable, Sendable {
        /// Origin at the head base; y along the head's axis.
        case head
        /// Origin at the mid-spine; y along the chest.
        case chest
        /// x along the level from the current root; y above the ground there.
        case root
        /// x along the level from where the clip started (its anchor); y above the ground there.
        case ground
        /// From the seat's front top corner; the seat's top is level.
        case seat
        /// Version 2 bone spaces: origin at the bone's start joint, y along the bone, x square to it towards its front.
        case pelvis, neck, thigh0, thigh1, shin0, shin1, uarm0, uarm1, farm0, farm1, hand0, hand1
    }

    /// Version 2, hands: what lands on the target.
    public enum Reach: String, CaseIterable, Sendable {
        /// The wrist (version 1).
        case wrist
        /// The hand's end, 0.2 units past the wrist.
        case hand
    }

    /// Version 2, hands: the elbow's side, instead of the solution nearer the forward kinematics' elbow.
    public enum Fold: String, CaseIterable, Sendable {
        /// The forearm turned counterclockwise from the upper arm, as a positive `farm.rot`.
        case forward
        /// Clockwise.
        case back
    }

    /// A move of the draw order (FORMAT.md, "v2 draw order"): parts or slots moved, in their listed order, to just after
    /// (or before) another; names that are not drawn are skipped.
    public struct Move: Sendable, Equatable {
        public var move: [String]
        public var after: String?
        public var before: String?

        public init(move: [String], after: String? = nil, before: String? = nil) {
            self.move = move
            self.after = after
            self.before = before
        }
    }

    /// A named draw-order arrangement: parts moved to just after the hair.
    public enum Arrangement: String, CaseIterable, Sendable {
        /// The near arm (upper arm, shoulder cap, forearm, hand) in front of the head.
        case nearArmFront
        /// Only the near hand in front of the head (a hand on the head while the arm passes behind it).
        case nearHandFront
        /// Version 2: the far hand in front of the hair (scratching with the far hand).
        case farHandFront

        /// The arrangement as a move, in either art set's names (absent names are skipped).
        public var move: Move {
            switch self {
            case .nearArmFront: Move(move: ["uarm_near", "shoulder_near", "farm_near", "hand_near"], after: "hair")
            case .nearHandFront: Move(move: ["hand_near"], after: "hair")
            case .farHandFront: Move(move: ["hand_far"], after: "hair")
            }
        }
    }

    /// The value of a draw-order key: a named arrangement, or (version 2) one move or a list of moves applied in turn.
    public enum DrawOrder: Sendable, Equatable {
        case named(Arrangement)
        case move(Move)
        case moves([Move])

        /// The moves to apply, in turn.
        public var moves: [Move] {
            switch self {
            case .named(let a): [a.move]
            case .move(let m): [m]
            case .moves(let list): list
            }
        }
    }

    /// How a channel moves from a key to the next: the outgoing key's easing.
    public enum Ease: Sendable, Equatable {
        /// A monotone cubic through the keys (the default); version 2 keys may set its slopes (`tin`, `tout`).
        case smooth
        case linear
        /// The value stays until the next key.
        case hold
        /// A named cubic Bézier.
        case named(Preset)
        /// A cubic Bézier in the CSS convention (x1 and x2 in 0…1; y may leave 0…1 to overshoot).
        case cubicBezier(x1: Double, y1: Double, x2: Double, y2: Double)

        /// The format's named Béziers.
        public enum Preset: String, CaseIterable, Sendable {
            case `in`, out, inOut, backIn, backOut, backInOut

            public var controlPoints: (x1: Double, y1: Double, x2: Double, y2: Double) {
                switch self {
                case .in: (0.42, 0, 1, 1)
                case .out: (0, 0, 0.58, 1)
                case .inOut: (0.42, 0, 0.58, 1)
                case .backIn: (0.36, 0, 0.66, -0.56)
                case .backOut: (0.34, 1.56, 0.64, 1)
                case .backInOut: (0.68, -0.6, 0.32, 1.6)
                }
            }
        }
    }

    /// A key of a numeric channel.
    public struct Key: Sendable, Equatable {
        public var t: Double
        public var v: Double
        public var ease: Ease
        /// Version 2: the slopes (value per second) arriving at the key and leaving it, replacing the automatic tangent of a
        /// smooth segment; nil, the automatic one. `tin` ≠ `tout` is a broken tangent.
        public var tin: Double?
        public var tout: Double?

        public init(t: Double, v: Double, ease: Ease = .smooth, tin: Double? = nil, tout: Double? = nil) {
            self.t = t
            self.v = v
            self.ease = ease
            self.tin = tin
            self.tout = tout
        }
    }

    /// A key of a step track (part swaps): the value holds until the next key. nil: the part's own art.
    public struct StepKey: Sendable, Equatable {
        public var t: Double
        public var v: String?

        public init(t: Double, v: String?) {
            self.t = t
            self.v = v
        }
    }

    /// A key of the draw-order track: nil, the rig's order.
    public struct OrderKey: Sendable, Equatable {
        public var t: Double
        public var v: DrawOrder?

        public init(t: Double, v: DrawOrder?) {
            self.t = t
            self.v = v
        }
    }

    /// While the clip is held, its time wraps from `end` to `start`.
    public struct Loop: Sendable, Equatable {
        public var start: Double
        public var end: Double
        /// Version 4 (`loop.cyclic`; nil when the file does not say): the keys at `start` and `end` are one key across the
        /// wrap, their automatic tangent taken across the seam (FORMAT.md, "Cyclic loops").
        public var cyclic: Bool?

        public init(start: Double, end: Double, cyclic: Bool? = nil) {
            self.start = start
            self.end = end
            self.cyclic = cyclic
        }
    }

    /// A seat: its front top corner at `x` (lab units) and `height` above the ground there; `depth` back from it.
    public struct Seat: Sendable, Equatable {
        public var x: Double
        public var height: Double
        public var depth: Double

        public init(x: Double, height: Double, depth: Double) {
            self.x = x
            self.height = height
            self.depth = depth
        }
    }

    /// Version 2: one entry of a weighted `exit.next`.
    public struct NextChoice: Sendable, Equatable {
        public var name: String
        /// Above 0.
        public var weight: Double

        public init(name: String, weight: Double) {
            self.name = name
            self.weight = weight
        }
    }

    /// An IK target: its space, its keyed channels (an unkeyed channel is captured from the pose when the target's weight rises
    /// from zero, then held), its weight (0…1) and, version 2, its options.
    public struct Target: Sendable, Equatable {
        public var space: Space
        public var x: [Key]?
        public var y: [Key]?
        public var roll: [Key]?
        public var rot: [Key]?
        public var weight: [Key]
        public var reach: Reach?
        public var fold: Fold?
        /// The look-at's option `eyes`: false keeps the eyes from looking up past the head's range.
        public var eyes: Bool?
        /// Version 3, feet: true, the keyed `x`, `y` and `roll` are offsets from the foot's contact captured when the weight
        /// rises from zero (an unkeyed channel: offset 0), so the target starts where the foot stands.
        public var relative: Bool?

        public init(space: Space, x: [Key]? = nil, y: [Key]? = nil, roll: [Key]? = nil, rot: [Key]? = nil, weight: [Key],
                    reach: Reach? = nil, fold: Fold? = nil, eyes: Bool? = nil, relative: Bool? = nil) {
            self.space = space
            self.x = x
            self.y = y
            self.roll = roll
            self.rot = rot
            self.weight = weight
            self.reach = reach
            self.fold = fold
            self.eyes = eyes
            self.relative = relative
        }

        public func keys(_ channel: TargetChannel) -> [Key]? {
            switch channel {
            case .x: x
            case .y: y
            case .roll: roll
            case .rot: rot
            }
        }

        mutating func set(_ channel: TargetChannel, _ keys: [Key]) {
            switch channel {
            case .x: x = keys
            case .y: y = keys
            case .roll: roll = keys
            case .rot: rot = keys
            }
        }
    }

    /// Version 2: foot locks while the clip plays (`pins`), key tracks 0…1 that replace the stand's automatic pin weight;
    /// version 3: by stance (`footFront`, `footBack`) instead of by side.
    public struct Pins: Sendable, Equatable {
        public var foot0: [Key]?
        public var foot1: [Key]?
        public var footFront: [Key]?
        public var footBack: [Key]?

        public init(foot0: [Key]? = nil, foot1: [Key]? = nil, footFront: [Key]? = nil, footBack: [Key]? = nil) {
            self.foot0 = foot0
            self.foot1 = foot1
            self.footFront = footFront
            self.footBack = footBack
        }

        /// The lock named by side.
        public func keys(_ side: Int) -> [Key]? { side == 0 ? foot0 : foot1 }

        /// The lock on side `side` (0 near, 1 far) with the front foot on side `front`: by side, or by stance.
        public func keys(_ side: Int, front: Int) -> [Key]? { keys(side) ?? (side == front ? footFront : footBack) }

        /// Version 3: whether it names a foot by stance.
        public var byStance: Bool { footFront != nil || footBack != nil }
    }

    /// Version 2: the player's per-bone springs (FORMAT.md, "Springs (v2)", the lab's `SPRING_DEFAULTS`).
    public enum SpringName: String, CaseIterable, Sendable {
        case farm0, farm1, hand0, hand1, bow0, bow1, head, hair, scarf, tuft0, tuft1

        /// The fields the spring has (besides `mix`).
        public var fields: [SpringField] {
            switch self {
            case .farm0, .farm1, .hand0, .hand1, .bow0, .bow1: [.stiffness, .damping, .gain, .limit]
            case .head, .hair: [.stiffness, .damping, .gain, .turn, .limit]
            case .scarf: [.halfLife, .lag, .gain, .limit, .drag, .gravity, .tie, .wind, .windFreq]
            case .tuft0, .tuft1: [.stiffness, .damping, .gain, .turn, .limit, .gravity, .wind, .windFreq, .windLag]
            }
        }
    }

    /// A spring's settings (FORMAT.md, "Springs (v2)"). The scarf's `lag`, `drag` and `tie` since 9 November 2026 (its
    /// `gainX` and `windLag` went with the old sway and flutter; no clip set them).
    public enum SpringField: String, CaseIterable, Sendable {
        case stiffness, damping, gain, turn, limit, gravity, wind, windFreq, windLag, halfLife, lag, drag, tie
    }

    /// Version 2: a clip's settings for one spring while it plays: fields, lerped in by the clip's weight, and `mix`, a key
    /// track (0…2) scaling the spring's motion.
    public struct SpringSetting: Sendable, Equatable {
        public var fields: [SpringField: Double]
        public var mix: [Key]?

        public init(fields: [SpringField: Double] = [:], mix: [Key]? = nil) {
            self.fields = fields
            self.mix = mix
        }
    }

    /// An event the clip fires when its time passes `t`: `footPlant`, `loopStart`, `canInterrupt`, `contact`, or a custom name
    /// starting with `x`.
    public struct Event: Sendable, Equatable {
        public var t: Double
        public var name: String
        public var data: Value?

        public init(t: Double, name: String, data: Value? = nil) {
            self.t = t
            self.name = name
            self.data = data
        }
    }

    /// A JSON value (an event's `data`, and the tree the reader parses).
    public indirect enum Value: Sendable, Equatable, Codable {
        case null
        case bool(Bool)
        case number(Double)
        case string(String)
        case array([Value])
        case object([String: Value])

        public init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if c.decodeNil() { self = .null }
            else if let b = try? c.decode(Bool.self) { self = .bool(b) }
            else if let n = try? c.decode(Double.self) { self = .number(n) }
            else if let s = try? c.decode(String.self) { self = .string(s) }
            else if let a = try? c.decode([Value].self) { self = .array(a) }
            else { self = .object(try c.decode([String: Value].self)) }
        }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.singleValueContainer()
            switch self {
            case .null: try c.encodeNil()
            case .bool(let b): try c.encode(b)
            case .number(let n): try c.encode(n)
            case .string(let s): try c.encode(s)
            case .array(let a): try c.encode(a)
            case .object(let o): try c.encode(o)
            }
        }

        public var number: Double? { if case .number(let n) = self { n } else { nil } }
        public var string: String? { if case .string(let s) = self { s } else { nil } }
        public var bool: Bool? { if case .bool(let b) = self { b } else { nil } }
        public var object: [String: Value]? { if case .object(let o) = self { o } else { nil } }
        public var array: [Value]? { if case .array(let a) = self { a } else { nil } }
    }

    /// The problems that kept a clip from being read.
    public struct FormatError: Error, Sendable, Equatable, CustomStringConvertible {
        /// The clip's name, or "?".
        public var clip: String
        public var problems: [String]

        public var description: String { "clip \(clip): \(problems.joined(separator: "; "))" }
    }

    // MARK: - The clip

    /// The file's `version` (1 or 2, or a later 1.x or 2.x).
    public var version: Double
    /// `lower_snake_case`; the file name.
    public var name: String
    /// A title for people (Chinese) and a note for the next animator.
    public var title: String?
    public var note: String?
    /// Seconds.
    public var duration: Double
    /// The authoring grid (keys sit on it; sampling is continuous).
    public var fps: Double
    public var loop: Loop?
    public var track: Track
    public var mode: BlendMode
    /// Bone weights 0…1. The default: every bone with keys, at 1.
    public var mask: [Bone: Double]
    /// Version 2, additive clips: what the keys are measured from.
    public var reference: Reference?
    /// Crossfade seconds into the clip and out of it.
    public var fadeIn: Double
    public var fadeOut: Double
    public var entry: Entry
    /// Version 2: the posture the clip starts from and the one it ends in.
    public var entryPosture: Posture?
    public var exitPosture: Posture?
    /// The clip that follows (crossfaded with its `fadeIn`), or nil to fade back to the stand (or to draw from `nextChoices`).
    public var next: String?
    /// Version 2: a weighted `exit.next`, drawn once when the clip starts (`next` is then nil).
    public var nextChoices: [NextChoice]?
    /// The ground slope (degrees) and the seat (relative to where the clip starts) it was authored on.
    public var stageSlope: Double
    public var stageSeat: Seat?
    /// Bone channels' keys.
    public var bones: [Bone: [Channel: [Key]]]
    public var ik: [Effector: Target]
    /// The order the file lists the targets in, as far as it matters: the hip, the feet, the hands in the file's order, the
    /// look (FORMAT.md: hands are solved in the order the clip lists them; a hand in the other arm's space reads that arm as
    /// solved so far). Read from a file's bytes (`init(json:)`, `FigureClipLibrary`); a tree has no key order, and gives the
    /// hands as `hand0`, `hand1`.
    public var ikOrder: [Effector]
    /// Part swaps by slot: step keys whose value is an attachment name, "none" (hidden) or nil (the slot's own art). A slot is
    /// a first-PSD part's file name (`FigurePart.rawValue`) or, version 2, a step 2 slot (`FigureSlot.rawValue`); other names
    /// are kept as they are.
    public var swaps: [String: [StepKey]]
    /// Draw-order keys.
    public var order: [OrderKey]
    /// Times not decreasing.
    public var events: [Event]
    /// Version 2: foot locks.
    public var pins: Pins?
    /// Version 2: spring settings while the clip plays.
    public var springs: [SpringName: SpringSetting]?
    /// Version 4: overlap (0…4; nil, absent): the neck, the head, the forearms and the hands sampled a little later down each
    /// chain (FORMAT.md, "Overlap").
    public var overlap: Double?
    /// Version 5: corrective deformations of the painted parts, by part or step 2 slot name (FORMAT.md, "Deform (v5)").
    public var deform: [String: Deform]?

    public init(
        name: String, duration: Double, title: String? = nil, note: String? = nil, fps: Double = 30, loop: Loop? = nil,
        track: Track = .body, mode: BlendMode = .override, mask: [Bone: Double]? = nil, fadeIn: Double = 0.3,
        fadeOut: Double = 0.3, entry: Entry = .stand, next: String? = nil, stageSlope: Double = 0, stageSeat: Seat? = nil,
        bones: [Bone: [Channel: [Key]]] = [:], ik: [Effector: Target] = [:], swaps: [String: [StepKey]] = [:],
        order: [OrderKey] = [], events: [Event] = [], reference: Reference? = nil, entryPosture: Posture? = nil,
        exitPosture: Posture? = nil, nextChoices: [NextChoice]? = nil, ikOrder: [Effector]? = nil, pins: Pins? = nil,
        springs: [SpringName: SpringSetting]? = nil, overlap: Double? = nil, deform: [String: Deform]? = nil
    ) {
        version = 1
        self.name = name
        self.duration = duration
        self.title = title
        self.note = note
        self.fps = fps
        self.loop = loop
        self.track = track
        self.mode = mode
        self.mask = mask ?? Dictionary(uniqueKeysWithValues: bones.keys.map { ($0, 1.0) })
        self.reference = reference
        self.fadeIn = fadeIn
        self.fadeOut = fadeOut
        self.entry = entry
        self.entryPosture = entryPosture
        self.exitPosture = exitPosture
        self.next = next
        self.nextChoices = nextChoices
        self.stageSlope = stageSlope
        self.stageSeat = stageSeat
        self.bones = bones
        self.ik = ik
        self.ikOrder = Self.solvingOrder(listed: ikOrder ?? [], ik: ik)
        self.swaps = swaps
        self.order = order
        self.events = events
        self.pins = pins
        self.springs = springs
        self.overlap = overlap
        self.deform = deform
        version = Double(minimumVersion)
    }

    /// Whether any IK target is given in seat space.
    public var usesSeat: Bool { ik.values.contains { $0.space == .seat } }

    /// The lowest version that has every key the clip uses (the lab's `clipMinVersion`): 5 if it uses a version 5 key, 4 if a
    /// version 4 key, 3 if a version 3 key, 2 if a version 2 key.
    public var minimumVersion: Int {
        !versionFiveUses.isEmpty ? 5 : !versionFourUses.isEmpty ? 4 : !versionThreeUses.isEmpty ? 3 : versionTwoUses.isEmpty ? 1 : 2
    }

    /// The version 5 keys the clip uses (the lab's `clipMinVersion(c).byVersion[5]`): the parts' deformations.
    public var versionFiveUses: [String] { deform != nil ? ["deform"] : [] }

    /// The version 4 keys the clip uses (the lab's `clipMinVersion(c).byVersion[4]`): a cyclic loop.
    public var versionFourUses: [String] {
        (loop?.cyclic != nil ? ["loop.cyclic"] : []) + (overlap != nil ? ["overlap"] : [])
    }

    /// Version 4: the loop when it is cyclic (the lab's `clipSeam`), else nil: every numeric channel is sampled with it.
    public var cyclicSeam: Loop? { loop?.cyclic == true ? loop : nil }

    /// The version 2 keys the clip uses (the lab's `clipMinVersion(c).byVersion[2]`).
    public var versionTwoUses: [String] {
        var uses: [String] = []
        func use(_ s: String) { if !uses.contains(s) { uses.append(s) } }
        func sloped(_ keys: [Key]) -> Bool { keys.contains { $0.tin != nil || $0.tout != nil } }
        for bone in Bone.allCases { for channel in Channel.allCases where sloped(bones[bone]?[channel] ?? []) { use("tin/tout") } }
        for e in ikOrder {
            guard let s = ik[e] else { continue }
            if !e.isStance && (e.firstSpaces.map({ !$0.contains(s.space) }) ?? true || s.rot != nil || s.reach != nil || s.fold != nil) {
                use("ik.\(e.rawValue)")
            }
            for channel in TargetChannel.allCases where sloped(s.keys(channel) ?? []) { use("tin/tout") }
            if sloped(s.weight) { use("tin/tout") }
        }
        for d in (deform ?? [:]).values where d.shapes.contains(where: { sloped($0.weight) }) { use("tin/tout") }
        if reference != nil { use("layer.reference") }
        for slot in swaps.keys.sorted() where FigurePart(rawValue: slot) == nil { use("swaps.\(slot)") }
        for k in order {
            switch k.v {
            case nil, .named(.nearArmFront)?, .named(.nearHandFront)?: break
            default: use("order")
            }
        }
        if pins != nil { use("pins") }
        if springs != nil { use("springs") }
        if nextChoices != nil { use("exit.next") }
        if entryPosture != nil { use("entry.posture") }
        if exitPosture != nil { use("exit.posture") }
        return uses
    }

    /// The version 3 keys the clip uses (the lab's `clipMinVersion(c).byVersion[3]`): feet by stance, relative foot targets.
    public var versionThreeUses: [String] {
        var uses: [String] = []
        for e in ikOrder {
            guard let s = ik[e] else { continue }
            if e.isStance { uses.append("ik.\(e.rawValue)") }
            if s.relative != nil { uses.append("ik.\(e.rawValue).relative") }
        }
        if pins?.footFront != nil { uses.append("pins.footFront") }
        if pins?.footBack != nil { uses.append("pins.footBack") }
        return uses
    }

    /// Version 3: whether the clip names a foot by stance (in `ik` or `pins`).
    public var feetByStance: Bool { ik.keys.contains { $0.isStance } || pins?.byStance == true }

    /// Version 3: whether the clip moves a foot the version 3 way (a foot by stance, or a relative foot target): the stand
    /// takes its front foot from the pose when the clip hands over to it (FORMAT.md, "Player", "Hand-over").
    public var movesFeetByStanceOrContact: Bool { feetByStance || ik.values.contains { $0.relative != nil } }

    /// The solving order: hip, feet, the hands in the listed order, look.
    static func solvingOrder(listed: [Effector], ik: [Effector: Target]) -> [Effector] {
        let hands = listed.filter { $0 == .hand0 || $0 == .hand1 } + [Effector.hand0, .hand1].filter { !listed.contains($0) }
        return ([.hip, .foot0, .foot1, .footFront, .footBack] + hands + [.look]).filter { ik[$0] != nil }
    }
}

// MARK: - Reading and writing

extension FigureClip: Codable {
    /// Reads a clip file's JSON, keeping the order its IK targets are listed in.
    public init(json data: Data) throws {
        let parsed: ClipJSON
        do {
            parsed = try ClipJSON(data)
        } catch {
            throw FormatError(clip: "?", problems: ["\(error)"])
        }
        try self.init(parsing: parsed.tree, ikListing: parsed.listing["ik"])
    }

    public init(from decoder: Decoder) throws {
        try self.init(parsing: Value(from: decoder))
    }

    public func encode(to encoder: Encoder) throws {
        try tree.encode(to: encoder)
    }

    /// Reads a clip from its JSON tree, checking it as the lab's `parseClip` does; unknown keys are skipped. `ikListing`: the
    /// order the file lists the `ik` object's keys in (a tree has none).
    public init(parsing tree: Value, ikListing: [String]? = nil) throws {
        var reader = ClipReader()
        self = try reader.clip(tree, ikListing: ikListing ?? [])
    }

    /// The clip as the format's JSON tree, every default written out (a version 1 clip without version 2 keys).
    public var tree: Value {
        func keys(_ k: [Key]) -> Value {
            .array(k.map { key in
                var o: [String: Value] = ["t": .number(key.t), "v": .number(key.v)]
                switch key.ease {
                case .smooth: break
                case .linear: o["ease"] = .string("linear")
                case .hold: o["ease"] = .string("hold")
                case .named(let preset): o["ease"] = .string(preset.rawValue)
                case .cubicBezier(let x1, let y1, let x2, let y2): o["ease"] = .array([x1, y1, x2, y2].map(Value.number))
                }
                if let tin = key.tin { o["tin"] = .number(tin) }
                if let tout = key.tout { o["tout"] = .number(tout) }
                return .object(o)
            })
        }
        func steps(_ k: [StepKey]) -> Value {
            .array(k.map { .object(["t": .number($0.t), "v": $0.v.map(Value.string) ?? .null]) })
        }
        func move(_ m: Move) -> Value {
            var o: [String: Value] = ["move": .array(m.move.map(Value.string))]
            if let after = m.after { o["after"] = .string(after) }
            if let before = m.before { o["before"] = .string(before) }
            return .object(o)
        }
        func drawOrder(_ v: DrawOrder?) -> Value {
            switch v {
            case nil: .null
            case .named(let a)?: .string(a.rawValue)
            case .move(let m)?: move(m)
            case .moves(let list)?: .array(list.map(move))
            }
        }
        var layer: [String: Value] = [
            "track": .string(track.rawValue), "mode": .string(mode.rawValue),
            "mask": .object(Dictionary(uniqueKeysWithValues: mask.map { ($0.key.rawValue, Value.number($0.value)) })),
        ]
        if let reference { layer["reference"] = .string(reference.rawValue) }
        var entryTree: [String: Value] = ["locomotion": .string(entry.rawValue)]
        if let entryPosture { entryTree["posture"] = .string(entryPosture.rawValue) }
        var exitTree: [String: Value] = [
            "next": nextChoices.map { .array($0.map { .object(["name": .string($0.name), "weight": .number($0.weight)]) }) }
                ?? next.map(Value.string) ?? .null,
        ]
        if let exitPosture { exitTree["posture"] = .string(exitPosture.rawValue) }
        var o: [String: Value] = [
            "format": .string(Self.format), "version": .number(version), "name": .string(name),
            "duration": .number(duration), "fps": .number(fps),
            "loop": loop.map { l in
                var o: [String: Value] = ["start": .number(l.start), "end": .number(l.end)]
                if let cyclic = l.cyclic { o["cyclic"] = .bool(cyclic) }
                return .object(o)
            } ?? .null,
            "layer": .object(layer),
            "fade": .object(["in": .number(fadeIn), "out": .number(fadeOut)]),
            "entry": .object(entryTree),
            "exit": .object(exitTree),
            "stage": .object([
                "slope": .number(stageSlope),
                "seat": stageSeat.map { .object(["x": .number($0.x), "height": .number($0.height), "depth": .number($0.depth)]) } ?? .null,
            ]),
            "bones": .object(Dictionary(uniqueKeysWithValues: bones.map { bone, channels in
                (bone.rawValue, Value.object(Dictionary(uniqueKeysWithValues: channels.map { ($0.key.rawValue, keys($0.value)) })))
            })),
            "ik": .object(Dictionary(uniqueKeysWithValues: ik.map { effector, target in
                var t: [String: Value] = ["space": .string(target.space.rawValue), "weight": keys(target.weight)]
                for channel in TargetChannel.allCases { if let k = target.keys(channel) { t[channel.rawValue] = keys(k) } }
                if let reach = target.reach { t["reach"] = .string(reach.rawValue) }
                if let fold = target.fold { t["fold"] = .string(fold.rawValue) }
                if let eyes = target.eyes { t["eyes"] = .bool(eyes) }
                if let relative = target.relative { t["relative"] = .bool(relative) }
                return (effector.rawValue, Value.object(t))
            })),
            "swaps": .object(Dictionary(uniqueKeysWithValues: swaps.map { ($0.key, steps($0.value)) })),
            "order": .array(order.map { .object(["t": .number($0.t), "v": drawOrder($0.v)]) }),
            "events": .array(events.map { e in
                var o: [String: Value] = ["t": .number(e.t), "name": .string(e.name)]
                if let data = e.data { o["data"] = data }
                return .object(o)
            }),
        ]
        if let title { o["title"] = .string(title) }
        if let note { o["note"] = .string(note) }
        if let overlap { o["overlap"] = .number(overlap) }
        if let deform {
            o["deform"] = .object(deform.mapValues { d in
                let l = d.lattice
                return .object([
                    "box": .array([l.x0, l.y0, l.x1, l.y1].map(Value.number)),
                    "lattice": .array([Double(l.columns), Double(l.rows)].map(Value.number)),
                    "shapes": .object(Dictionary(uniqueKeysWithValues: d.shapes.map { shape in
                        (shape.name, Value.array(shape.offsets.map { .array([.number($0.dx), .number($0.dy)]) }))
                    })),
                    "weight": .object(Dictionary(uniqueKeysWithValues: d.shapes.map { ($0.name, keys($0.weight)) })),
                ])
            })
        }
        if let pins {
            var p: [String: Value] = [:]
            if let k = pins.foot0 { p["foot0"] = keys(k) }
            if let k = pins.foot1 { p["foot1"] = keys(k) }
            if let k = pins.footFront { p["footFront"] = keys(k) }
            if let k = pins.footBack { p["footBack"] = keys(k) }
            o["pins"] = .object(p)
        }
        if let springs {
            o["springs"] = .object(Dictionary(uniqueKeysWithValues: springs.map { name, setting in
                var s: [String: Value] = Dictionary(uniqueKeysWithValues: setting.fields.map { ($0.key.rawValue, Value.number($0.value)) })
                if let mix = setting.mix { s["mix"] = keys(mix) }
                return (name.rawValue, Value.object(s))
            }))
        }
        return .object(o)
    }
}

/// The checks of the lab's `parseClip`, collecting every problem; unknown keys are skipped.
private struct ClipReader {
    var problems: [String] = []

    mutating func problem(_ text: String) { problems.append(text) }

    static func isName(_ s: String) -> Bool {
        guard let first = s.unicodeScalars.first, ("a"..."z").contains(first) else { return false }
        return s.unicodeScalars.allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "_" }
    }

    // swiftlint:disable:next function_body_length cyclomatic_complexity
    mutating func clip(_ tree: FigureClip.Value, ikListing: [String]) throws -> FigureClip {
        guard let o = tree.object else { throw FigureClip.FormatError(clip: "?", problems: ["not an object"]) }
        let name = o["name"]?.string
        if o["format"]?.string != FigureClip.format { problem("format must be \"\(FigureClip.format)\"") }
        let version = o["version"]?.number ?? .nan
        if !(version >= 1 && version < 6) {
            problem("version \(o["version"]?.number.map { String($0) } ?? "missing") is not 1, 2, 3, 4 or 5: this reader reads versions 1 to 5")
        }
        if name.map(Self.isName) != true { problem("name must be lower_snake_case") }
        let duration = o["duration"]?.number ?? .nan
        if !(duration > 0) {
            problem("duration must be a positive number of seconds")
        } else if !(duration <= FigureClip.maxMagnitude) {
            problem("duration must be at most \(Self.text(FigureClip.maxMagnitude)) seconds")
        }
        let span = duration.isFinite ? duration : 0
        let fps = number(o["fps"], default: 30, "fps")
        if !(fps > 0) { problem("fps must be positive") }
        var overlap: Double?
        if let v = o["overlap"] {
            overlap = v.number
            if !(overlap.map { $0 >= 0 && $0 <= 4 } ?? false) { problem("overlap must be a number 0..4") }
        }
        for key in ["title", "note"] where o[key] != nil && o[key]?.string == nil { problem("\(key) must be text") }

        var loop: FigureClip.Loop?
        if let l = o["loop"], l != .null {
            let start = l.object?["start"]?.number ?? .nan, end = l.object?["end"]?.number ?? .nan
            if !(start >= 0 && end > start && end <= span + 1e-9) { problem("loop needs 0 <= start < end <= duration") }
            var cyclic: Bool?
            if let c = l.object?["cyclic"] {
                if case .bool(let b) = c { cyclic = b } else { problem("loop.cyclic must be true or false") }
            }
            loop = FigureClip.Loop(start: start, end: end, cyclic: cyclic)
        }

        let layer = o["layer"]?.object ?? [:]
        let track = choice(layer["track"], default: FigureClip.Track.body, "layer.track")
        let mode = choice(layer["mode"], default: FigureClip.BlendMode.override, "layer.mode")
        var reference: FigureClip.Reference?
        if let r = layer["reference"] {
            reference = r.string.flatMap(FigureClip.Reference.init(rawValue:))
            if reference == nil || mode != .additive { problem("layer.reference is stand or start, and only for an additive clip") }
        }
        let fade = o["fade"]?.object ?? [:]
        let fadeIn = number(fade["in"], default: 0.3, "fade.in"), fadeOut = number(fade["out"], default: 0.3, "fade.out")
        if !(fadeIn >= 0 && fadeOut >= 0) { problem("fade.in and fade.out must be >= 0") }
        let entryTree = o["entry"]?.object ?? [:], exitTree = o["exit"]?.object ?? [:]
        let entry = choice(entryTree["locomotion"], default: FigureClip.Entry.stand, "entry.locomotion")
        let entryPosture = posture(entryTree["posture"], "entry.posture")
        let exitPosture = posture(exitTree["posture"], "exit.posture")
        var next: String?
        var nextChoices: [FigureClip.NextChoice]?
        if let n = exitTree["next"], n != .null {
            if let list = n.array {
                if list.isEmpty { problem("exit.next: a weighted list needs at least one clip") }
                nextChoices = list.map { item in
                    let entryName = item.object?["name"]?.string ?? "", weight = item.object?["weight"]?.number ?? .nan
                    if !Self.isName(entryName) || !(weight > 0) || !Self.inRange(weight) { problem("exit.next: each entry is { name, weight > 0 }") }
                    return FigureClip.NextChoice(name: entryName, weight: weight)
                }
            } else if let s = n.string, Self.isName(s) {
                next = s
            } else {
                problem("exit.next must be a clip name, a weighted list or null")
            }
        }
        let stage = o["stage"]?.object ?? [:]
        let stageSlope = number(stage["slope"], default: 0, "stage.slope")
        if !(abs(stageSlope) < 90) { problem("stage.slope must be a number of degrees between -90 and 90") }
        var seat: FigureClip.Seat?
        if let s = stage["seat"], s != .null {
            let x = s.object?["x"]?.number ?? .nan, height = s.object?["height"]?.number ?? .nan, depth = s.object?["depth"]?.number ?? .nan
            if !(Self.inRange(x) && height >= 0 && depth > 0 && Self.inRange(height) && Self.inRange(depth)) {
                problem("stage.seat needs x, height >= 0 and depth > 0")
            }
            seat = FigureClip.Seat(x: x, height: height, depth: depth)
        }

        var bones: [FigureClip.Bone: [FigureClip.Channel: [FigureClip.Key]]] = [:]
        for (key, value) in o["bones"]?.object ?? [:] {
            guard let bone = FigureClip.Bone(rawValue: key) else { continue }
            var channels: [FigureClip.Channel: [FigureClip.Key]] = [:]
            for (c, keys) in value.object ?? [:] {
                guard let channel = FigureClip.Channel(rawValue: c), bone.channels.contains(channel) else { continue }
                channels[channel] = self.keys(keys, span, "bones.\(key).\(c)")
            }
            bones[bone] = channels
        }
        var mask: [FigureClip.Bone: Double] = [:]
        if let m = layer["mask"]?.object {
            for (key, value) in m {
                guard let bone = FigureClip.Bone(rawValue: key) else { continue }
                let w = value.number ?? .nan
                if !(w >= 0 && w <= 1) { problem("layer.mask.\(key): weight must be 0..1") }
                mask[bone] = w
            }
        } else {
            for bone in bones.keys { mask[bone] = 1 }
        }

        var ik: [FigureClip.Effector: FigureClip.Target] = [:]
        for (key, value) in o["ik"]?.object ?? [:] {
            guard let effector = FigureClip.Effector(rawValue: key) else { continue }
            let spec = value.object ?? [:]
            let space = spec["space"]?.string.flatMap(FigureClip.Space.init(rawValue:))
            if space.map(effector.spaces.contains) != true {
                problem("ik.\(key).space must be one of \(effector.spaces.map(\.rawValue).joined(separator: ", "))")
            }
            guard let weightTree = spec["weight"] else {
                problem("ik.\(key): needs weight keys")
                continue
            }
            let weight = keys(weightTree, span, "ik.\(key).weight")
            if weight.contains(where: { !($0.v >= 0 && $0.v <= 1) }) { problem("ik.\(key).weight: values must be 0..1") }
            var target = FigureClip.Target(space: space ?? .ground, weight: weight)
            for channel in effector.channels {
                guard let k = spec[channel.rawValue] else { continue }
                target.set(channel, keys(k, span, "ik.\(key).\(channel.rawValue)"))
            }
            if effector == .hand0 || effector == .hand1 {
                target.reach = option(spec["reach"], "ik.\(key).reach")
                target.fold = option(spec["fold"], "ik.\(key).fold")
            }
            if effector == .look, let eyes = spec["eyes"] {
                if let b = eyes.bool { target.eyes = b } else { problem("ik.\(key).eyes must be one of true, false") }
            }
            if effector.channels.contains(.roll), let relative = spec["relative"] {
                if let b = relative.bool { target.relative = b } else { problem("ik.\(key).relative must be one of true, false") }
            }
            ik[effector] = target
        }
        let listed = ikListing.compactMap(FigureClip.Effector.init(rawValue:))

        var swaps: [String: [FigureClip.StepKey]] = [:]
        for (slot, value) in o["swaps"]?.object ?? [:] {
            swaps[slot] = steps(value, span, "swaps.\(slot)")
        }
        var order: [FigureClip.OrderKey] = []
        if let tree = o["order"], tree != .array([]), tree != .null {
            order = orderKeys(tree, span)
        }

        var pins: FigureClip.Pins?
        if let p = o["pins"] {
            var parsed = FigureClip.Pins()
            for (key, value) in p.object ?? [:] {
                switch key {
                case "foot0": parsed.foot0 = keys(value, span, "pins.foot0", range: (0, 1))
                case "foot1": parsed.foot1 = keys(value, span, "pins.foot1", range: (0, 1))
                case "footFront": parsed.footFront = keys(value, span, "pins.footFront", range: (0, 1))
                case "footBack": parsed.footBack = keys(value, span, "pins.footBack", range: (0, 1))
                default: break
                }
            }
            pins = parsed
        }
        // Version 3: the feet are named by side or by stance, not both (the two could name the same foot).
        let bySide = ik[.foot0] != nil || ik[.foot1] != nil || pins?.foot0 != nil || pins?.foot1 != nil
        let byStance = ik[.footFront] != nil || ik[.footBack] != nil || pins?.byStance == true
        if bySide && byStance { problem("ik and pins name the feet by side (foot0, foot1) or by stance (footFront, footBack), not both") }
        var springs: [FigureClip.SpringName: FigureClip.SpringSetting]?
        if let s = o["springs"] {
            var parsed: [FigureClip.SpringName: FigureClip.SpringSetting] = [:]
            for (key, value) in s.object ?? [:] {
                guard let spring = FigureClip.SpringName(rawValue: key) else { continue }
                var setting = FigureClip.SpringSetting()
                for (f, v) in value.object ?? [:] {
                    if f == "mix" {
                        setting.mix = keys(v, span, "springs.\(key).mix", range: (0, 2))
                        continue
                    }
                    guard let field = FigureClip.SpringField(rawValue: f), spring.fields.contains(field) else { continue }
                    let n = v.number ?? .nan
                    let bad = !Self.inRange(n) || ([.stiffness, .halfLife].contains(field) && n <= 0)
                        || ([.damping, .limit, .windFreq, .lag, .drag].contains(field) && n < 0)
                        || ([.gravity, .tie].contains(field) && (n < 0 || n > 1)) || (spring == .scarf && field == .limit && n > 60)
                    if bad { problem("springs.\(key).\(f): out of range") }
                    setting.fields[field] = n
                }
                parsed[spring] = setting
            }
            springs = parsed
        }

        var events: [FigureClip.Event] = []
        var lastEvent = -Double.infinity
        for e in o["events"]?.array ?? [] {
            let t = e.object?["t"]?.number ?? .nan, eventName = e.object?["name"]?.string ?? ""
            if !(t >= 0 && t <= span + 1e-9) { problem("events: time \(t) outside 0..duration") }
            if t < lastEvent { problem("events: times must not decrease") }
            lastEvent = t
            if eventName.isEmpty {
                problem("events: an event needs a name")
            } else if !FigureClip.eventNames.contains(eventName) && !Self.isCustomEvent(eventName) {
                problem("events: unknown event \"\(eventName)\" (custom events start with x and a capital, as xSound)")
            }
            switch e.object?["data"] {
            case nil, .object?: break
            default: problem("events: data must be an object")
            }
            events.append(FigureClip.Event(t: t, name: eventName, data: e.object?["data"]))
        }

        var deform: [String: FigureClip.Deform]?
        if let tree = o["deform"] { deform = deformations(tree, span) }

        if !problems.isEmpty { throw FigureClip.FormatError(clip: name ?? "?", problems: problems) }
        var clip = FigureClip(
            name: name!, duration: duration, title: o["title"]?.string, note: o["note"]?.string, fps: fps, loop: loop,
            track: track, mode: mode, mask: mask, fadeIn: fadeIn, fadeOut: fadeOut, entry: entry, next: next,
            stageSlope: stageSlope, stageSeat: seat, bones: bones, ik: ik, swaps: swaps, order: order, events: events,
            reference: reference, entryPosture: entryPosture, exitPosture: exitPosture, nextChoices: nextChoices,
            ikOrder: listed, pins: pins, springs: springs, overlap: overlap, deform: deform
        )
        // A file must not use keys of a later version than it says: a reader of that version would misread it (FORMAT.md,
        // "Versioning").
        let later = (version < 2 ? clip.versionTwoUses : []) + (version < 3 ? clip.versionThreeUses : [])
            + (version < 4 ? clip.versionFourUses : []) + (version < 5 ? clip.versionFiveUses : [])
        if !later.isEmpty {
            let says = version.rounded(.down) == version ? String(Int(version)) : String(version)
            let problem = "version \(says) cannot use \(later.joined(separator: ", ")): set version \(clip.minimumVersion)"
            throw FigureClip.FormatError(clip: name!, problems: [problem])
        }
        clip.version = version
        return clip
    }

    mutating func number(_ value: FigureClip.Value?, default fallback: Double, _ at: String) -> Double {
        guard let value else { return fallback }
        guard let n = value.number else {
            problem("\(at) must be a number")
            return fallback
        }
        if !Self.inRange(n) { problem("\(at) must be a finite number no larger than \(Self.text(FigureClip.maxMagnitude))") }
        return n
    }

    /// A finite number no larger than `FigureClip.maxMagnitude` either way.
    static func inRange(_ x: Double) -> Bool { x.isFinite && abs(x) <= FigureClip.maxMagnitude }

    /// `x`, a capital, then letters and digits (the schema's `x[A-Z][A-Za-z0-9]*`).
    static func isCustomEvent(_ s: String) -> Bool {
        let u = Array(s.unicodeScalars)
        guard u.count >= 2, u[0] == "x", ("A"..."Z").contains(u[1]) else { return false }
        return u.dropFirst(2).allSatisfy { ("a"..."z").contains($0) || ("A"..."Z").contains($0) || ("0"..."9").contains($0) }
    }

    mutating func choice<T: RawRepresentable & CaseIterable>(_ value: FigureClip.Value?, default fallback: T, _ at: String) -> T
        where T.RawValue == String {
        guard let value else { return fallback }
        guard let s = value.string, let v = T(rawValue: s) else {
            problem("\(at) must be one of \(T.allCases.map(\.rawValue).joined(separator: ", "))")
            return fallback
        }
        return v
    }

    mutating func option<T: RawRepresentable & CaseIterable>(_ value: FigureClip.Value?, _ at: String) -> T? where T.RawValue == String {
        guard let value else { return nil }
        guard let s = value.string, let v = T(rawValue: s) else {
            problem("\(at) must be one of \(T.allCases.map(\.rawValue).joined(separator: ", "))")
            return nil
        }
        return v
    }

    mutating func posture(_ value: FigureClip.Value?, _ at: String) -> FigureClip.Posture? {
        guard let value else { return nil }
        guard let s = value.string, let v = FigureClip.Posture(rawValue: s) else {
            problem("\(at) must be one of \(FigureClip.Posture.allCases.map(\.rawValue).joined(separator: ", "))")
            return nil
        }
        return v
    }

    /// A numeric channel's keys: at least one, times increasing within 0…duration, finite values (within `range` if given),
    /// a known easing, numeric slopes.
    mutating func keys(_ tree: FigureClip.Value, _ span: Double, _ at: String, range: (Double, Double)? = nil) -> [FigureClip.Key] {
        guard let list = tree.array, !list.isEmpty else {
            problem("\(at): needs at least one key")
            return [FigureClip.Key(t: 0, v: 0)]
        }
        var last = -Double.infinity
        var out: [FigureClip.Key] = []
        for item in list {
            let k = item.object ?? [:]
            let t = k["t"]?.number ?? .nan, v = k["v"]?.number ?? .nan
            if !(t >= 0 && t <= span + 1e-9) { problem("\(at): key time \(t) outside 0..duration") }
            if !(t > last) { problem("\(at): key times must increase") }
            last = t
            if !v.isFinite {
                problem("\(at): key value must be a number")
            } else if !Self.inRange(v) {
                problem("\(at): key value \(v) is larger than \(Self.text(FigureClip.maxMagnitude))")
            } else if let range, v < range.0 || v > range.1 {
                problem("\(at): values must be \(Self.text(range.0))..\(Self.text(range.1))")
            }
            var ease = FigureClip.Ease.smooth
            switch k["ease"] {
            case nil: break
            case .string(let s)?:
                switch s {
                case "smooth": ease = .smooth
                case "linear": ease = .linear
                case "hold": ease = .hold
                default:
                    if let preset = FigureClip.Ease.Preset(rawValue: s) { ease = .named(preset) } else { problem("\(at): unknown ease \"\(s)\"") }
                }
            case .array(let a)?:
                let p = a.compactMap(\.number)
                if p.count != 4 || a.count != 4 || !(p[0] >= 0 && p[0] <= 1 && p[2] >= 0 && p[2] <= 1) || !p.allSatisfy(Self.inRange) {
                    problem("\(at): a Bézier ease is [x1, y1, x2, y2] with x1, x2 in 0..1")
                } else {
                    ease = .cubicBezier(x1: p[0], y1: p[1], x2: p[2], y2: p[3])
                }
            default: problem("\(at): unknown ease")
            }
            var key = FigureClip.Key(t: t, v: v, ease: ease)
            for (slope, field) in [("tin", \FigureClip.Key.tin), ("tout", \FigureClip.Key.tout)] {
                guard let s = k[slope] else { continue }
                if let n = s.number, Self.inRange(n) { key[keyPath: field] = n } else { problem("\(at): \(slope) is a slope in value per second") }
            }
            out.append(key)
        }
        return out
    }

    static func text(_ x: Double) -> String { x == x.rounded() ? String(Int(x)) : String(x) }

    /// Version 5: `deform`, checked as the lab's `parseClip` checks it: per part or slot, a box, a lattice of 2 to 16 control
    /// points a side, at least one shape of `nx × ny` offsets within ±64 PSD px, and a weight track (0…1) for each shape and
    /// no other.
    mutating func deformations(_ tree: FigureClip.Value, _ span: Double) -> [String: FigureClip.Deform] {
        guard let parts = tree.object else {
            problem("deform must be an object: { part: { box, lattice, shapes, weight } }")
            return [:]
        }
        var out: [String: FigureClip.Deform] = [:]
        for part in parts.keys.sorted() {
            let at = "deform.\(part)"
            guard FigureClip.deformNames.contains(part) else {
                problem("deform: unknown part or slot \"\(part)\"")
                continue
            }
            guard let d = parts[part]?.object else {
                problem("\(at): an object { box, lattice, shapes, weight }")
                continue
            }
            for key in d.keys.sorted() where !["box", "lattice", "shapes", "weight"].contains(key) { problem("\(at): unknown key \"\(key)\"") }
            let box = (d["box"]?.array ?? []).compactMap(\.number)
            let boxOK = d["box"]?.array?.count == 4 && box.count == 4 && box.allSatisfy(Self.inRange) && box[2] > box[0] && box[3] > box[1]
            if !boxOK { problem("\(at).box: [x0, y0, x1, y1] in PSD px with x1 > x0 and y1 > y0") }
            let sides = DeformLattice.sides
            let n = (d["lattice"]?.array ?? []).compactMap(\.number)
            let latticeOK = d["lattice"]?.array?.count == 2 && n.count == 2
                && n.allSatisfy { $0 == $0.rounded() && $0 >= Double(sides.lowerBound) && $0 <= Double(sides.upperBound) }
            if !latticeOK { problem("\(at).lattice: [nx, ny], whole numbers \(sides.lowerBound)..\(sides.upperBound)") }
            let count: Int? = latticeOK ? Int(n[0]) * Int(n[1]) : nil
            let shapeTree = d["shapes"]?.object ?? [:]
            if shapeTree.isEmpty { problem("\(at).shapes: at least one shape") }
            let weightTree = d["weight"]?.object ?? [:]
            var shapes: [FigureClip.Deform.Shape] = []
            for name in shapeTree.keys.sorted() {
                if !Self.isName(name) { problem("\(at).shapes: a shape's name is lower_snake_case (\"\(name)\")") }
                guard let list = shapeTree[name]?.array, count.map({ list.count == $0 }) ?? true else {
                    problem("\(at).shapes.\(name): \(count.map(String.init) ?? "nx x ny") offsets [dx, dy]")
                    continue
                }
                let limit = DeformLattice.largestOffset
                let offsets: [DeformOffset] = list.compactMap { item in
                    guard let pair = item.array, pair.count == 2, let dx = pair[0].number, let dy = pair[1].number,
                          dx.isFinite, dy.isFinite, abs(dx) <= limit, abs(dy) <= limit else { return nil }
                    return DeformOffset(dx: dx, dy: dy)
                }
                if offsets.count != list.count {
                    problem("\(at).shapes.\(name): each offset is [dx, dy] in PSD px, each within ±\(Self.text(limit))")
                }
                if weightTree[name] == nil { problem("\(at).weight: the shape \"\(name)\" needs weight keys") }
                shapes.append(FigureClip.Deform.Shape(name: name, offsets: offsets, weight: []))
            }
            var weights: [String: [FigureClip.Key]] = [:]
            for name in weightTree.keys.sorted() {
                if shapeTree[name] == nil { problem("\(at).weight: no shape \"\(name)\"") }
                weights[name] = keys(weightTree[name]!, span, "\(at).weight.\(name)", range: (0, 1))
            }
            guard boxOK, latticeOK else { continue }
            for k in shapes.indices { shapes[k].weight = weights[shapes[k].name] ?? [] }
            let lattice = DeformLattice(x0: box[0], y0: box[1], x1: box[2], y1: box[3], columns: Int(n[0]), rows: Int(n[1]))
            out[part] = FigureClip.Deform(lattice: lattice, shapes: shapes)
        }
        return out
    }

    /// A step track's keys: at least one, times increasing within 0…duration, values strings or null.
    mutating func steps(_ tree: FigureClip.Value, _ span: Double, _ at: String) -> [FigureClip.StepKey] {
        guard let list = tree.array, !list.isEmpty else {
            problem("\(at): needs at least one key")
            return []
        }
        var last = -Double.infinity
        var out: [FigureClip.StepKey] = []
        for item in list {
            let k = item.object ?? [:]
            let t = k["t"]?.number ?? .nan
            if !(t >= 0 && t <= span + 1e-9) { problem("\(at): key time \(t) outside 0..duration") }
            if !(t > last) { problem("\(at): key times must increase") }
            last = t
            switch k["v"] {
            case .string(let s)? where !s.isEmpty: out.append(FigureClip.StepKey(t: t, v: s))
            case .null?: out.append(FigureClip.StepKey(t: t, v: nil))
            default: problem("\(at): a step value is a name or null")
            }
        }
        return out
    }

    /// The draw-order track: step keys whose values are a named arrangement, a move or a list of moves, or null.
    mutating func orderKeys(_ tree: FigureClip.Value, _ span: Double) -> [FigureClip.OrderKey] {
        guard let list = tree.array, !list.isEmpty else {
            problem("order: needs at least one key")
            return []
        }
        func move(_ v: FigureClip.Value) -> FigureClip.Move? {
            guard let o = v.object, let names = o["move"]?.array, !names.isEmpty, o.keys.allSatisfy({ ["move", "after", "before"].contains($0) }),
                  (o["after"] == nil) != (o["before"] == nil) else { return nil }
            let moved = names.compactMap(\.string)
            let after = o["after"]?.string, before = o["before"]?.string
            guard moved.count == names.count, after != nil || before != nil else { return nil }
            return FigureClip.Move(move: moved, after: after, before: before)
        }
        var last = -Double.infinity
        var out: [FigureClip.OrderKey] = []
        for item in list {
            let k = item.object ?? [:]
            let t = k["t"]?.number ?? .nan
            if !(t >= 0 && t <= span + 1e-9) { problem("order: key time \(t) outside 0..duration") }
            if !(t > last) { problem("order: key times must increase") }
            last = t
            let value = k["v"] ?? .array([])
            var parsed: FigureClip.DrawOrder?
            var ok = true
            switch value {
            case .null: parsed = nil
            case .string(let s):
                if let a = FigureClip.Arrangement(rawValue: s) { parsed = .named(a) } else { ok = false }
            case .object:
                if let m = move(value) { parsed = .move(m) } else { ok = false }
            case .array(let items):
                let moves = items.compactMap(move)
                if !items.isEmpty && moves.count == items.count { parsed = .moves(moves) } else { ok = false }
            default: ok = false
            }
            if !ok {
                let names = FigureClip.Arrangement.allCases.map(\.rawValue).joined(separator: ", ")
                problem("order: unknown arrangement (a name: \(names); or { move: [parts], after | before: part })")
                continue
            }
            out.append(FigureClip.OrderKey(t: t, v: parsed))
        }
        return out
    }
}

// MARK: - Sampling (FORMAT.md, "Keys and easing")

extension FigureClip {
    /// A numeric channel at time `t`: the first key's value before it, the last key's after it; between keys, the outgoing
    /// key's easing. A smooth segment uses the keys' own slopes (version 2 `tout` leaving, `tin` arriving) where given.
    /// `seam` (version 4): the clip's cyclic loop (`cyclicSeam`), whose seam keys take their tangent across the wrap.
    /// `weight` (the player's `Options.c2Weights`, for an IK weight or a foot lock): a smooth segment that leaves and arrives
    /// flat is the quintic smoother, C2 at both keys, so a limb blended towards a far target starts and stops without a step in
    /// its acceleration.
    public static func value(of keys: [Key], at t: Double, seam: Loop? = nil, weight: Bool = false) -> Double {
        let n = keys.count
        if t <= keys[0].t { return keys[0].v }
        if t >= keys[n - 1].t { return keys[n - 1].v }
        var lo = 0, hi = n - 1
        while hi - lo > 1 {
            let mid = (lo + hi) >> 1
            if keys[mid].t <= t { lo = mid } else { hi = mid }
        }
        let a = keys[lo], b = keys[lo + 1], h = b.t - a.t, u = (t - a.t) / h
        switch a.ease {
        case .hold:
            return a.v
        case .linear:
            return a.v + (b.v - a.v) * u
        case .smooth:
            let m0 = (a.tout ?? tangent(keys, lo, seam: seam)) * h, m1 = (b.tin ?? tangent(keys, lo + 1, seam: seam)) * h
            if weight && m0 == 0 && m1 == 0 { return a.v + (b.v - a.v) * (u * u * u * (u * (6 * u - 15) + 10)) }
            return RigMath.hermite(a.v, b.v, m0, m1, u)
        case .named(let preset):
            let p = preset.controlPoints
            return a.v + (b.v - a.v) * bezier(p.x1, p.y1, p.x2, p.y2, u)
        case .cubicBezier(let x1, let y1, let x2, let y2):
            return a.v + (b.v - a.v) * bezier(x1, y1, x2, y2, u)
        }
    }

    /// The tangent (value per second) of key `j` for smooth segments: zero at the first and the last key and at turning
    /// points; otherwise the slope between its neighbours, limited to three times the smaller adjacent slope so a segment
    /// never overshoots its keys. `seam` (version 4): a cyclic loop's seam keys take `seamTangent` instead.
    static func tangent(_ keys: [Key], _ j: Int, seam: Loop? = nil) -> Double {
        if let seam, let m = seamTangent(keys, j, seam) { return m }
        if j <= 0 || j >= keys.count - 1 { return 0 }
        let a = keys[j - 1], k = keys[j], b = keys[j + 1]
        let dl = (k.v - a.v) / (k.t - a.t), dr = (b.v - k.v) / (b.t - k.t)
        if dl * dr <= 0 { return 0 }
        let m = (b.v - a.v) / (b.t - a.t), limit = 3 * min(abs(dl), abs(dr))
        return abs(m) > limit ? (m > 0 ? limit : -limit) : m
    }

    /// Version 4: the tangent of a cyclic loop's seam key (the key at `loop.start` or at `loop.end`) (the lab's
    /// `seamTangent`): the automatic rule across the wrap, from the last key before `end` through the seam to the first key
    /// after `start`, so the entry into the loop, the wrap and the exit after `release` pass the seam at one speed. nil when
    /// key `j` is not at the seam or the channel lacks a key at either end.
    static func seamTangent(_ keys: [Key], _ j: Int, _ seam: Loop) -> Double? {
        let t = keys[j].t
        if abs(t - seam.start) > 1e-9 && abs(t - seam.end) > 1e-9 { return nil }
        guard let i0 = keys.firstIndex(where: { abs($0.t - seam.start) <= 1e-9 }),
              let i1 = keys.firstIndex(where: { abs($0.t - seam.end) <= 1e-9 }), i1 > i0 else { return nil }
        let a = keys[i1 - 1], b = keys[i0 + 1], ha = seam.end - a.t, hb = b.t - seam.start
        let dl = (keys[i1].v - a.v) / ha, dr = (b.v - keys[i0].v) / hb
        if dl * dr <= 0 { return 0 }
        let m = (b.v - a.v) / (ha + hb), limit = 3 * min(abs(dl), abs(dr))
        return abs(m) > limit ? (m > 0 ? limit : -limit) : m
    }

    /// A CSS cubic Bézier easing at `u`: solves x(s) = u (up to 8 Newton steps, then 50 bisection steps if Newton strays) and
    /// returns y(s).
    public static func bezier(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ u: Double) -> Double {
        let ax = 1 + 3 * x1 - 3 * x2, bx = 3 * x2 - 6 * x1, cx = 3 * x1
        let ay = 1 + 3 * y1 - 3 * y2, by = 3 * y2 - 6 * y1, cy = 3 * y1
        func x(_ s: Double) -> Double { ((ax * s + bx) * s + cx) * s }
        func dx(_ s: Double) -> Double { (3 * ax * s + 2 * bx) * s + cx }
        var s = u
        for _ in 0..<8 {
            let d = dx(s)
            if abs(d) < 1e-6 { break }
            s = min(1, max(0, s - (x(s) - u) / d))
        }
        if abs(x(s) - u) > 1e-7 {
            var lo = 0.0, hi = 1.0
            s = u
            for _ in 0..<50 {
                if x(s) < u { lo = s } else { hi = s }
                s = (lo + hi) / 2
            }
        }
        return ((ay * s + by) * s + cy) * s
    }

    /// A step track at time `t`: the value of the last key at or before `t`, nil before the first.
    public static func value(of keys: [StepKey], at t: Double) -> String? {
        var v: String?
        for k in keys {
            if k.t <= t { v = k.v } else { break }
        }
        return v
    }

    /// The draw-order track at time `t`, as `value(of:at:)` for step keys.
    public static func value(of keys: [OrderKey], at t: Double) -> DrawOrder? {
        var v: DrawOrder?
        for k in keys {
            if k.t <= t { v = k.v } else { break }
        }
        return v
    }
}
