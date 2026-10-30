import Foundation

/// A keyframed action for the figure: sit down, scratch the head, stretch, … The contract is the parts lab's clip format,
/// version 1 (`examples/character-parts-lab/clips/FORMAT.md`; `parseClip` in `lab/rig.js` is its JavaScript reader), and
/// `FigureActionPlayer` plays it over the walk and the stand.
///
/// Space and units are the lab's: 1 unit = 240 PSD px, x the way the figure faces, y up; degrees; seconds. Every bone channel is
/// absolute in its parent's frame (FORMAT.md, "Skeleton"), so a clip blends with the walk and the stand bone by bone.
///
/// Reading is tolerant of additions within version 1: a key this reader does not know (at any level, including bones,
/// channels and IK effectors it does not know) is skipped, so a 1.x file that only adds keys still reads. Part swaps are kept
/// by slot name as strings, so new slots and attachment names pass through. Another version (2 and later, which may change
/// what existing keys mean, such as key slopes) is refused with a clear `FormatError` rather than read loosely. Everything
/// the reader does read is checked as `parseClip` checks it, and a problem throws `FormatError` listing every problem found.
public struct FigureClip: Sendable, Equatable {
    /// The value of `format`.
    public static let format = "longroad-clip"
    /// The version this reader implements. It reads 1 and any 1.x (`1 ≤ version < 2`) and refuses every other version.
    public static let version = 1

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

    /// What the clip needs from the locomotion before it starts.
    public enum Entry: String, CaseIterable, Sendable {
        /// The player stops the walk on a foot plant first.
        case stand
        /// It may start over the walk.
        case any
    }

    /// The IK effectors, in the order the player solves them (the hip before the forward kinematics, then the feet, then the
    /// hands).
    public enum Effector: String, CaseIterable, Sendable {
        case hip, foot0, foot1, hand0, hand1

        /// The channels its target may key besides `weight`.
        public var channels: [TargetChannel] {
            switch self {
            case .hip, .hand0, .hand1: [.x, .y]
            case .foot0, .foot1: [.x, .y, .roll]
            }
        }

        /// The spaces its target may be given in.
        public var spaces: [Space] {
            switch self {
            case .hand0, .hand1: [.head, .chest, .root, .ground, .seat]
            case .foot0, .foot1: [.ground, .root, .seat]
            case .hip: [.seat, .root, .ground]
            }
        }
    }

    /// An IK target's channels besides its weight.
    public enum TargetChannel: String, CaseIterable, Sendable {
        case x, y, roll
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
    }

    /// A named draw-order arrangement: parts moved to just after another part.
    public enum Arrangement: String, CaseIterable, Sendable {
        /// The near arm (upper arm, forearm, hand) in front of the head: after the hair.
        case nearArmFront
        /// Only the near hand in front of the head (a hand on the head while the arm passes behind it).
        case nearHandFront

        /// The parts it moves, in their new order, and the part they go after.
        public var moved: [FigurePart] {
            switch self {
            case .nearArmFront: [.upperArmNear, .forearmNear, .handNear]
            case .nearHandFront: [.handNear]
            }
        }

        public var after: FigurePart { .hair }
    }

    /// How a channel moves from a key to the next: the outgoing key's easing.
    public enum Ease: Sendable, Equatable {
        /// A monotone cubic through the keys (the default).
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

        public init(t: Double, v: Double, ease: Ease = .smooth) {
            self.t = t
            self.v = v
            self.ease = ease
        }
    }

    /// A key of a step track (part swaps, draw order): the value holds until the next key. nil: the part's own art (swaps)
    /// or the rig's order (draw order).
    public struct StepKey: Sendable, Equatable {
        public var t: Double
        public var v: String?

        public init(t: Double, v: String?) {
            self.t = t
            self.v = v
        }
    }

    /// While the clip is held, its time wraps from `end` to `start`.
    public struct Loop: Sendable, Equatable {
        public var start: Double
        public var end: Double

        public init(start: Double, end: Double) {
            self.start = start
            self.end = end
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

    /// An IK target: its space, its keyed channels (an unkeyed channel is captured from the pose when the target's weight rises
    /// from zero, then held) and its weight (0…1).
    public struct Target: Sendable, Equatable {
        public var space: Space
        public var x: [Key]?
        public var y: [Key]?
        public var roll: [Key]?
        public var weight: [Key]

        public init(space: Space, x: [Key]? = nil, y: [Key]? = nil, roll: [Key]? = nil, weight: [Key]) {
            self.space = space
            self.x = x
            self.y = y
            self.roll = roll
            self.weight = weight
        }

        public func keys(_ channel: TargetChannel) -> [Key]? {
            switch channel {
            case .x: x
            case .y: y
            case .roll: roll
            }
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

    /// The file's `version` (1, or a later 1.x).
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
    /// Crossfade seconds into the clip and out of it.
    public var fadeIn: Double
    public var fadeOut: Double
    public var entry: Entry
    /// The clip that follows (crossfaded with its `fadeIn`), or nil to fade back to the stand.
    public var next: String?
    /// The ground slope (degrees) and the seat (relative to where the clip starts) it was authored on.
    public var stageSlope: Double
    public var stageSeat: Seat?
    /// Bone channels' keys.
    public var bones: [Bone: [Channel: [Key]]]
    public var ik: [Effector: Target]
    /// Part swaps by slot: step keys whose value is an attachment name, "none" (hidden) or nil (the slot's own art). In
    /// version 1 a slot is a part's file name (`FigurePart.rawValue`); other slot names are kept as they are.
    public var swaps: [String: [StepKey]]
    /// Draw-order arrangement keys (`Arrangement` raw values, or nil for the rig's order).
    public var order: [StepKey]
    /// Times not decreasing.
    public var events: [Event]

    public init(
        name: String, duration: Double, title: String? = nil, note: String? = nil, fps: Double = 30, loop: Loop? = nil,
        track: Track = .body, mode: BlendMode = .override, mask: [Bone: Double]? = nil, fadeIn: Double = 0.3,
        fadeOut: Double = 0.3, entry: Entry = .stand, next: String? = nil, stageSlope: Double = 0, stageSeat: Seat? = nil,
        bones: [Bone: [Channel: [Key]]] = [:], ik: [Effector: Target] = [:], swaps: [String: [StepKey]] = [:],
        order: [StepKey] = [], events: [Event] = []
    ) {
        version = Double(Self.version)
        self.name = name
        self.duration = duration
        self.title = title
        self.note = note
        self.fps = fps
        self.loop = loop
        self.track = track
        self.mode = mode
        self.mask = mask ?? Dictionary(uniqueKeysWithValues: bones.keys.map { ($0, 1.0) })
        self.fadeIn = fadeIn
        self.fadeOut = fadeOut
        self.entry = entry
        self.next = next
        self.stageSlope = stageSlope
        self.stageSeat = stageSeat
        self.bones = bones
        self.ik = ik
        self.swaps = swaps
        self.order = order
        self.events = events
    }

    /// Whether any IK target is given in seat space.
    public var usesSeat: Bool { ik.values.contains { $0.space == .seat } }
}

// MARK: - Reading and writing

extension FigureClip: Codable {
    /// Reads a clip file's JSON.
    public init(json data: Data) throws {
        self = try JSONDecoder().decode(FigureClip.self, from: data)
    }

    public init(from decoder: Decoder) throws {
        try self.init(parsing: Value(from: decoder))
    }

    public func encode(to encoder: Encoder) throws {
        try tree.encode(to: encoder)
    }

    /// Reads a clip from its JSON tree, checking it as the lab's `parseClip` does; unknown keys are skipped.
    public init(parsing tree: Value) throws {
        var reader = ClipReader()
        self = try reader.clip(tree)
    }

    /// The clip as the format's JSON tree, every default written out.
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
                return .object(o)
            })
        }
        func steps(_ k: [StepKey]) -> Value {
            .array(k.map { .object(["t": .number($0.t), "v": $0.v.map(Value.string) ?? .null]) })
        }
        var o: [String: Value] = [
            "format": .string(Self.format), "version": .number(version), "name": .string(name),
            "duration": .number(duration), "fps": .number(fps),
            "loop": loop.map { .object(["start": .number($0.start), "end": .number($0.end)]) } ?? .null,
            "layer": .object([
                "track": .string(track.rawValue), "mode": .string(mode.rawValue),
                "mask": .object(Dictionary(uniqueKeysWithValues: mask.map { ($0.key.rawValue, Value.number($0.value)) })),
            ]),
            "fade": .object(["in": .number(fadeIn), "out": .number(fadeOut)]),
            "entry": .object(["locomotion": .string(entry.rawValue)]),
            "exit": .object(["next": next.map(Value.string) ?? .null]),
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
                return (effector.rawValue, Value.object(t))
            })),
            "swaps": .object(Dictionary(uniqueKeysWithValues: swaps.map { ($0.key, steps($0.value)) })),
            "order": steps(order),
            "events": .array(events.map { e in
                var o: [String: Value] = ["t": .number(e.t), "name": .string(e.name)]
                if let data = e.data { o["data"] = data }
                return .object(o)
            }),
        ]
        if let title { o["title"] = .string(title) }
        if let note { o["note"] = .string(note) }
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

    mutating func clip(_ tree: FigureClip.Value) throws -> FigureClip {
        guard let o = tree.object else { throw FigureClip.FormatError(clip: "?", problems: ["not an object"]) }
        let name = o["name"]?.string
        if o["format"]?.string != FigureClip.format { problem("format must be \"\(FigureClip.format)\"") }
        let version = o["version"]?.number ?? .nan
        if !(version >= 1 && version < 2) {
            problem("version \(o["version"]?.number.map { String($0) } ?? "missing") is not 1: this reader reads version 1 (and 1.x)")
        }
        if name.map(Self.isName) != true { problem("name must be lower_snake_case") }
        let duration = o["duration"]?.number ?? .nan
        if !(duration > 0) { problem("duration must be a positive number of seconds") }
        let span = duration.isFinite ? duration : 0
        let fps = number(o["fps"], default: 30, "fps")
        if !(fps > 0) { problem("fps must be positive") }

        var loop: FigureClip.Loop?
        if let l = o["loop"], l != .null {
            let start = l.object?["start"]?.number ?? .nan, end = l.object?["end"]?.number ?? .nan
            if !(start >= 0 && end > start && end <= span + 1e-9) { problem("loop needs 0 <= start < end <= duration") }
            loop = FigureClip.Loop(start: start, end: end)
        }

        let layer = o["layer"]?.object ?? [:]
        let track = choice(layer["track"], default: FigureClip.Track.body, "layer.track")
        let mode = choice(layer["mode"], default: FigureClip.BlendMode.override, "layer.mode")
        let fade = o["fade"]?.object ?? [:]
        let fadeIn = number(fade["in"], default: 0.3, "fade.in"), fadeOut = number(fade["out"], default: 0.3, "fade.out")
        if !(fadeIn >= 0 && fadeOut >= 0) { problem("fade.in and fade.out must be >= 0") }
        let entry = choice(o["entry"]?.object?["locomotion"], default: FigureClip.Entry.stand, "entry.locomotion")
        var next: String?
        if let n = o["exit"]?.object?["next"], n != .null {
            if let s = n.string, Self.isName(s) { next = s } else { problem("exit.next must be a clip name or null") }
        }
        let stage = o["stage"]?.object ?? [:]
        let stageSlope = number(stage["slope"], default: 0, "stage.slope")
        var seat: FigureClip.Seat?
        if let s = stage["seat"], s != .null {
            let x = s.object?["x"]?.number ?? .nan, height = s.object?["height"]?.number ?? .nan, depth = s.object?["depth"]?.number ?? .nan
            if !(x.isFinite && height >= 0 && depth > 0) { problem("stage.seat needs x, height >= 0 and depth > 0") }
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
                let parsed = keys(k, span, "ik.\(key).\(channel.rawValue)")
                switch channel {
                case .x: target.x = parsed
                case .y: target.y = parsed
                case .roll: target.roll = parsed
                }
            }
            ik[effector] = target
        }

        var swaps: [String: [FigureClip.StepKey]] = [:]
        for (slot, value) in o["swaps"]?.object ?? [:] {
            swaps[slot] = steps(value, span, "swaps.\(slot)")
        }
        var order: [FigureClip.StepKey] = []
        if let tree = o["order"], tree != .array([]), tree != .null {
            order = steps(tree, span, "order")
            for k in order where k.v.map({ FigureClip.Arrangement(rawValue: $0) == nil }) == true {
                problem("order: unknown arrangement \"\(k.v!)\"")
            }
        }

        var events: [FigureClip.Event] = []
        var lastEvent = -Double.infinity
        for e in o["events"]?.array ?? [] {
            let t = e.object?["t"]?.number ?? .nan, eventName = e.object?["name"]?.string ?? ""
            if !(t >= 0 && t <= span + 1e-9) { problem("events: time \(t) outside 0..duration") }
            if t < lastEvent { problem("events: times must not decrease") }
            lastEvent = t
            if eventName.isEmpty { problem("events: an event needs a name") }
            events.append(FigureClip.Event(t: t, name: eventName, data: e.object?["data"]))
        }

        if !problems.isEmpty { throw FigureClip.FormatError(clip: name ?? "?", problems: problems) }
        var clip = FigureClip(
            name: name!, duration: duration, title: o["title"]?.string, note: o["note"]?.string, fps: fps, loop: loop,
            track: track, mode: mode, mask: mask, fadeIn: fadeIn, fadeOut: fadeOut, entry: entry, next: next,
            stageSlope: stageSlope, stageSeat: seat, bones: bones, ik: ik, swaps: swaps, order: order, events: events
        )
        clip.version = version
        return clip
    }

    mutating func number(_ value: FigureClip.Value?, default fallback: Double, _ at: String) -> Double {
        guard let value else { return fallback }
        guard let n = value.number else {
            problem("\(at) must be a number")
            return fallback
        }
        return n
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

    /// A numeric channel's keys: at least one, times increasing within 0…duration, finite values, a known easing.
    mutating func keys(_ tree: FigureClip.Value, _ span: Double, _ at: String) -> [FigureClip.Key] {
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
            if !v.isFinite { problem("\(at): key value must be a number") }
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
                if p.count != 4 || a.count != 4 || !(p[0] >= 0 && p[0] <= 1 && p[2] >= 0 && p[2] <= 1) {
                    problem("\(at): a Bézier ease is [x1, y1, x2, y2] with x1, x2 in 0..1")
                } else {
                    ease = .cubicBezier(x1: p[0], y1: p[1], x2: p[2], y2: p[3])
                }
            default: problem("\(at): unknown ease")
            }
            out.append(FigureClip.Key(t: t, v: v, ease: ease))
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
            case .string(let s)?: out.append(FigureClip.StepKey(t: t, v: s))
            case .null?: out.append(FigureClip.StepKey(t: t, v: nil))
            default: problem("\(at): a step value is a name or null")
            }
        }
        return out
    }
}

// MARK: - Sampling (FORMAT.md, "Keys and easing")

extension FigureClip {
    /// A numeric channel at time `t`: the first key's value before it, the last key's after it; between keys, the outgoing
    /// key's easing.
    public static func value(of keys: [Key], at t: Double) -> Double {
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
            return RigMath.hermite(a.v, b.v, tangent(keys, lo) * h, tangent(keys, lo + 1) * h, u)
        case .named(let preset):
            let p = preset.controlPoints
            return a.v + (b.v - a.v) * bezier(p.x1, p.y1, p.x2, p.y2, u)
        case .cubicBezier(let x1, let y1, let x2, let y2):
            return a.v + (b.v - a.v) * bezier(x1, y1, x2, y2, u)
        }
    }

    /// The tangent (value per second) of key `j` for smooth segments: zero at the first and the last key and at turning
    /// points; otherwise the slope between its neighbours, limited to three times the smaller adjacent slope so a segment
    /// never overshoots its keys.
    static func tangent(_ keys: [Key], _ j: Int) -> Double {
        if j <= 0 || j >= keys.count - 1 { return 0 }
        let a = keys[j - 1], k = keys[j], b = keys[j + 1]
        let dl = (k.v - a.v) / (k.t - a.t), dr = (b.v - k.v) / (b.t - k.t)
        if dl * dr <= 0 { return 0 }
        let m = (b.v - a.v) / (b.t - a.t), limit = 3 * min(abs(dl), abs(dr))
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
}
