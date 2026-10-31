import Foundation

/// A keyframed action for the figure (sit down, scratch the head, stretch, …), format `longroad-clip` version 1: the parts
/// lab's `clips/*.json`, whose contract is `examples/character-parts-lab/clips/FORMAT.md` (and `clip.schema.json`). The lab's
/// `parseClip` in `lab/rig.js` is the reference reader; this one accepts the same files and refuses the same mistakes: unknown
/// keys, a wrong format or version, key times outside the clip or not increasing, weights outside 0…1, an unknown bone, part,
/// ease, space, arrangement or event. It also refuses what would only break the maths: a number that is not finite or larger
/// than `maxMagnitude`.
///
/// Geometry stays in the lab's units (1 = 240 PSD px, y up; angles in degrees), as the file has it.
///
/// ```swift
/// let clip = try FigureClip(json: data)        // or JSONDecoder().decode(FigureClip.self, from: data)
/// ```
public struct FigureClip: Sendable, Equatable {
    /// The format's name and the one version this reader reads.
    public static let format = "longroad-clip"
    public static let version = 1
    /// The largest number a clip may hold (seconds, lab units, degrees): far beyond any pose, small enough that nothing
    /// overflows.
    public static let maxMagnitude = 1e6
    /// The swap value that hides a part.
    public static let hidden = "none"

    /// The clip's track: `body` composites over the walk or stand, `gesture` over the body track.
    public enum Track: String, Sendable, CaseIterable {
        case body, gesture
    }

    /// `override` replaces the channels it keys (blended by the mask), `additive` adds to them.
    public enum Mode: String, Sendable {
        case override, additive
    }

    /// `stand`: the player stops the walk on a foot plant before the clip starts; `any`: it may start over the walk.
    public enum Entry: String, Sendable {
        case stand, any
    }

    /// While held, the clip's time wraps from `end` back to `start` (s).
    public struct Loop: Sendable, Equatable {
        public let start: Double
        public let end: Double
    }

    /// An event at a time of the clip: `footPlant`, `loopStart`, `canInterrupt`, `contact`, or a custom name starting with x.
    public struct Event: Sendable, Equatable {
        public let time: Double
        public let name: String
        public let data: ClipValue?
    }

    public let name: String
    /// For people (Chinese), and a note for the next animator.
    public let title: String?
    public let note: String?
    /// Seconds.
    public let duration: Double
    /// The authoring grid; sampling is continuous.
    public let fps: Double
    public let loop: Loop?
    public let track: Track
    public let mode: Mode
    /// Crossfade seconds into the clip and out of it.
    public let fadeIn: Double
    public let fadeOut: Double
    public let entry: Entry
    /// The clip that follows, crossfaded with its `fadeIn`; nil fades back to the stand.
    public let next: String?
    /// The ground the clip was authored on, degrees.
    public let stageSlope: Double
    public let events: [Event]

    /// The seat the clip was authored with, relative to where it starts (lab units).
    let stageSeat: ClipSeat?
    /// Per bone (`ClipBone.rawValue`), its mask weight; 0 where the clip does not own the bone.
    let mask: [Double]
    /// Per bone, whether the mask lists it (a listed bone at weight 0 still counts as owned at 0).
    let maskListed: [Bool]
    /// Per channel (`ClipChannel.rawValue`), its keys, or nil.
    let channels: [ClipKeys?]
    /// Per effector (`ClipEffector.rawValue`), its target, or nil.
    let targets: [ClipTarget?]
    /// Part swaps: step keys whose values are attachment names, `hidden`, or nil (the part's own art).
    let swaps: [FigurePart: [ClipStepKey]]
    /// The draw-order arrangement's step keys (empty: the rig's order).
    let order: [ClipStepKey]

    /// Whether the clip has `canInterrupt` events (a new clip on its track then waits for the first).
    var interruptTimes: [Double] { events.filter { $0.name == "canInterrupt" }.map(\.time) }
    /// Whether an IK target is given in seat space.
    var usesSeat: Bool { targets.contains { $0?.space == .seat } }
    /// The clip's own root.x keys, when its mask owns the root.
    var rootX: ClipKeys? { channels[ClipChannel.rootX.rawValue] }
}

/// A clip that breaks the format: every problem found, as the lab's `parseClip` lists them.
public struct FigureClipError: Error, Sendable, Equatable, CustomStringConvertible {
    public let clip: String
    public let problems: [String]

    public var description: String { "clip \(clip): \(problems.joined(separator: "; "))" }
}

/// A JSON value, kept as the file had it (an event's `data`).
public enum ClipValue: Sendable, Equatable, Decodable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([ClipValue])
    case object([String: ClipValue])

    public init(from decoder: Decoder) throws {
        if var list = try? decoder.unkeyedContainer() {
            var items: [ClipValue] = []
            while !list.isAtEnd { items.append(try list.decode(ClipValue.self)) }
            self = .array(items)
            return
        }
        if let keyed = try? decoder.container(keyedBy: AnyKey.self) {
            var members: [String: ClipValue] = [:]
            for key in keyed.allKeys { members[key.stringValue] = try keyed.decode(ClipValue.self, forKey: key) }
            self = .object(members)
            return
        }
        let single = try decoder.singleValueContainer()
        if single.decodeNil() {
            self = .null
        } else if let value = try? single.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? single.decode(Double.self) {
            self = .number(value)
        } else {
            self = .string(try single.decode(String.self))
        }
    }

    /// Any string as a coding key.
    struct AnyKey: CodingKey {
        let stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }
}

// MARK: - The skeleton's channels (FORMAT.md, "Skeleton: bones and channels")

/// The bones as clips name them; 0 is the near side (towards the viewer), 1 the far side.
enum ClipBone: Int, CaseIterable, Sendable {
    case root, hip, pelvis, chest, neck, head, shoulder0, uarm0, farm0, hand0, shoulder1, uarm1, farm1, hand1
    case thigh0, shin0, foot0, toe0, thigh1, shin1, foot1, toe1

    var name: String { String(describing: self) }

    static let byName: [String: ClipBone] = Dictionary(uniqueKeysWithValues: allCases.map { ($0.name, $0) })

    /// Root, hip and the shoulders move (`x`, `y`); the others turn (`rot`).
    var moves: Bool { self == .root || self == .hip || self == .shoulder0 || self == .shoulder1 }

    static func shoulder(_ side: Int) -> ClipBone { side == 0 ? .shoulder0 : .shoulder1 }
    static func uarm(_ side: Int) -> ClipBone { side == 0 ? .uarm0 : .uarm1 }
    static func hand(_ side: Int) -> ClipBone { side == 0 ? .hand0 : .hand1 }
    static func thigh(_ side: Int) -> ClipBone { side == 0 ? .thigh0 : .thigh1 }
    static func shin(_ side: Int) -> ClipBone { side == 0 ? .shin0 : .shin1 }
}

/// A pose's channels, in the lab's order (`RIG_CHANNELS`): root and hip translation, the shoulders' offsets, one rotation per
/// other bone (degrees).
enum ClipChannel: Int, CaseIterable, Sendable {
    case rootX, rootY, hipX, hipY, pelvis, chest, neck, head
    case shoulder0X, shoulder0Y, uarm0, farm0, hand0, shoulder1X, shoulder1Y, uarm1, farm1, hand1
    case thigh0, shin0, foot0, toe0, thigh1, shin1, foot1, toe1

    static let count = allCases.count

    var bone: ClipBone {
        switch self {
        case .rootX, .rootY: .root
        case .hipX, .hipY: .hip
        case .pelvis: .pelvis
        case .chest: .chest
        case .neck: .neck
        case .head: .head
        case .shoulder0X, .shoulder0Y: .shoulder0
        case .uarm0: .uarm0
        case .farm0: .farm0
        case .hand0: .hand0
        case .shoulder1X, .shoulder1Y: .shoulder1
        case .uarm1: .uarm1
        case .farm1: .farm1
        case .hand1: .hand1
        case .thigh0: .thigh0
        case .shin0: .shin0
        case .foot0: .foot0
        case .toe0: .toe0
        case .thigh1: .thigh1
        case .shin1: .shin1
        case .foot1: .foot1
        case .toe1: .toe1
        }
    }

    /// The bone's channel by its name in a clip (`x`, `y`, `rot`).
    static func of(_ bone: ClipBone, _ name: String) -> ClipChannel? {
        allCases.first { $0.bone == bone && $0.key == name }
    }

    var key: String {
        switch self {
        case .rootX, .hipX, .shoulder0X, .shoulder1X: "x"
        case .rootY, .hipY, .shoulder0Y, .shoulder1Y: "y"
        default: "rot"
        }
    }

    static func shoulderX(_ side: Int) -> ClipChannel { side == 0 ? .shoulder0X : .shoulder1X }
    static func shoulderY(_ side: Int) -> ClipChannel { side == 0 ? .shoulder0Y : .shoulder1Y }
    static func uarm(_ side: Int) -> ClipChannel { side == 0 ? .uarm0 : .uarm1 }
    static func farm(_ side: Int) -> ClipChannel { side == 0 ? .farm0 : .farm1 }
    static func hand(_ side: Int) -> ClipChannel { side == 0 ? .hand0 : .hand1 }
    static func thigh(_ side: Int) -> ClipChannel { side == 0 ? .thigh0 : .thigh1 }
    static func shin(_ side: Int) -> ClipChannel { side == 0 ? .shin0 : .shin1 }
    static func foot(_ side: Int) -> ClipChannel { side == 0 ? .foot0 : .foot1 }
    static func toe(_ side: Int) -> ClipChannel { side == 0 ? .toe0 : .toe1 }
}

/// IK effectors, in the order the player applies them within each kind (hip before FK, then the feet, then the hands).
enum ClipEffector: Int, CaseIterable, Sendable {
    case hip, foot0, foot1, hand0, hand1

    var name: String { String(describing: self) }

    var spaces: [ClipSpace] {
        switch self {
        case .hand0, .hand1: [.head, .chest, .root, .ground, .seat]
        case .foot0, .foot1: [.ground, .root, .seat]
        case .hip: [.seat, .root, .ground]
        }
    }

    var hasRoll: Bool { self == .foot0 || self == .foot1 }
    var side: Int { self == .foot1 || self == .hand1 ? 1 : 0 }
    var isFoot: Bool { self == .foot0 || self == .foot1 }
    var isHand: Bool { self == .hand0 || self == .hand1 }
}

/// The spaces IK targets are given in (FORMAT.md, "IK targets").
enum ClipSpace: String, Sendable {
    case ground, root, seat, head, chest
}

/// A clip's seat: x of its front top corner from where the clip starts, its height and depth (lab units).
struct ClipSeat: Sendable, Equatable {
    var x: Double
    var height: Double
    var depth: Double
}

/// An IK target's spec: its space and key tracks. A channel without keys is captured from the pose (a pin).
struct ClipTarget: Sendable, Equatable {
    let space: ClipSpace
    let x: ClipKeys?
    let y: ClipKeys?
    let roll: ClipKeys?
    let weight: ClipKeys
}

/// A step key of a swap or the draw order: the value from `time` on (nil: the part's own art or the rig's order).
struct ClipStepKey: Sendable, Equatable {
    let time: Double
    let value: String?
}

/// The draw-order arrangements a clip may switch to: parts moved to just after another part.
enum ClipArrangement: String, Sendable, CaseIterable {
    case nearArmFront, nearHandFront

    var moved: [FigurePart] {
        switch self {
        case .nearArmFront: [.upperArmNear, .forearmNear, .handNear]
        case .nearHandFront: [.handNear]
        }
    }

    var after: FigurePart { .hair }

    /// The parts back to front with the arrangement applied to `order` (the lab's `orderFor`).
    func apply(to order: [FigurePart]) -> [FigurePart] {
        let rest = order.filter { !moved.contains($0) }
        let at = (rest.firstIndex(of: after) ?? -1) + 1
        return Array(rest[..<at]) + moved.filter { order.contains($0) } + Array(rest[at...])
    }
}

// MARK: - Reading a file (the lab's parseClip)

extension FigureClip: Decodable {
    /// Reads and checks a clip file.
    public init(json data: Data) throws {
        self = try JSONDecoder().decode(FigureClip.self, from: data)
    }

    public init(from decoder: Decoder) throws {
        var reader = ClipReader(try ClipValue(from: decoder))
        self = try reader.read()
    }
}

/// Checks a clip's JSON against the format and fills in the defaults, collecting every problem.
private struct ClipReader {
    let root: ClipValue
    var problems: [String] = []

    init(_ root: ClipValue) {
        self.root = root
    }

    private static let topKeys: Set<String> = [
        "$schema", "format", "version", "name", "title", "note", "duration", "fps", "loop", "layer", "fade", "entry", "exit",
        "stage", "bones", "ik", "swaps", "order", "events",
    ]
    private static let eventNames: Set<String> = ["footPlant", "loopStart", "canInterrupt", "contact"]
    private static let namedEases: [String: ClipEase] = [
        "smooth": .smooth, "linear": .linear, "hold": .hold,
        "in": .bezier(0.42, 0, 1, 1), "out": .bezier(0, 0, 0.58, 1), "inOut": .bezier(0.42, 0, 0.58, 1),
        "backIn": .bezier(0.36, 0, 0.66, -0.56), "backOut": .bezier(0.34, 1.56, 0.64, 1), "backInOut": .bezier(0.68, -0.6, 0.32, 1.6),
    ]

    mutating func read() throws -> FigureClip {
        guard case .object(let c) = root else { throw FigureClipError(clip: "?", problems: ["not an object"]) }
        known(c, Self.topKeys, "clip")
        let name = string(c["name"])
        if c["format"] != .string(FigureClip.format) { problems.append("format must be \"\(FigureClip.format)\"") }
        if c["version"] != .number(Double(FigureClip.version)) {
            problems.append("version must be \(FigureClip.version) (this player reads version \(FigureClip.version))")
        }
        if name.map(Self.isIdentifier) != true { problems.append("name must be lower_snake_case") }
        let title = optionalString(c["title"], "title"), note = optionalString(c["note"], "note")
        if c["$schema"] != nil, string(c["$schema"]) == nil { problems.append("$schema must be a string") }
        let duration = number(c["duration"]) ?? 0
        if !(duration > 0) { problems.append("duration must be a positive number of seconds") }
        let fps = c["fps"] == nil ? 30 : (number(c["fps"]) ?? 0)
        if !(fps > 0) { problems.append("fps must be positive") }

        var loop: FigureClip.Loop?
        if let value = c["loop"], value != .null {
            let l = object(value, "loop")
            known(l, ["start", "end"], "loop")
            if let start = number(l["start"]), let end = number(l["end"]), start >= 0, end > start, end <= duration + 1e-9 {
                loop = FigureClip.Loop(start: start, end: end)
            } else {
                problems.append("loop needs 0 <= start < end <= duration")
            }
        }

        let layer = object(c["layer"] ?? .object([:]), "layer")
        known(layer, ["track", "mode", "mask"], "layer")
        let track = layer["track"] == nil ? FigureClip.Track.body : string(layer["track"]).flatMap(FigureClip.Track.init(rawValue:))
        if track == nil { problems.append("layer.track must be one of body, gesture") }
        let mode = layer["mode"] == nil ? FigureClip.Mode.override : string(layer["mode"]).flatMap(FigureClip.Mode.init(rawValue:))
        if mode == nil { problems.append("layer.mode must be override or additive") }

        let fade = object(c["fade"] ?? .object([:]), "fade")
        known(fade, ["in", "out"], "fade")
        let fadeIn = fade["in"] == nil ? 0.3 : (number(fade["in"]) ?? -1), fadeOut = fade["out"] == nil ? 0.3 : (number(fade["out"]) ?? -1)
        if fadeIn < 0 || fadeOut < 0 { problems.append("fade.in and fade.out must be >= 0") }

        let entryObject = object(c["entry"] ?? .object([:]), "entry")
        known(entryObject, ["locomotion"], "entry")
        let entry = entryObject["locomotion"] == nil ? FigureClip.Entry.stand
            : string(entryObject["locomotion"]).flatMap(FigureClip.Entry.init(rawValue:))
        if entry == nil { problems.append("entry.locomotion must be stand or any") }

        let exit = object(c["exit"] ?? .object([:]), "exit")
        known(exit, ["next"], "exit")
        var next: String?
        if let value = exit["next"], value != .null {
            if let n = string(value), Self.isIdentifier(n) { next = n } else { problems.append("exit.next must be a clip name or null") }
        }

        let stage = object(c["stage"] ?? .object([:]), "stage")
        known(stage, ["slope", "seat"], "stage")
        let stageSlope = stage["slope"] == nil ? 0 : (number(stage["slope"]) ?? .nan)
        if !(abs(stageSlope) < 90) { problems.append("stage.slope must be a number of degrees between -90 and 90") }
        var seat: ClipSeat?
        if let value = stage["seat"], value != .null {
            let s = object(value, "stage.seat")
            known(s, ["x", "height", "depth"], "stage.seat")
            if let x = number(s["x"]), let height = number(s["height"]), let depth = number(s["depth"]), height >= 0, depth > 0 {
                seat = ClipSeat(x: x, height: height, depth: depth)
            } else {
                problems.append("stage.seat needs x, height >= 0 and depth > 0")
            }
        }

        var channels = [ClipKeys?](repeating: nil, count: ClipChannel.count)
        let bones = object(c["bones"] ?? .object([:]), "bones")
        for (boneName, value) in bones.sorted(by: { $0.key < $1.key }) {
            guard let bone = ClipBone.byName[boneName] else { problems.append("bones: unknown bone \"\(boneName)\""); continue }
            let chans = object(value, "bones.\(boneName)")
            if chans.isEmpty { problems.append("bones.\(boneName): needs a channel (\(bone.moves ? "x, y" : "rot"))") }
            if !bone.moves && !chans.isEmpty && chans["rot"] == nil { problems.append("bones.\(boneName): needs rot") }
            for (key, keys) in chans.sorted(by: { $0.key < $1.key }) {
                guard let channel = ClipChannel.of(bone, key) else {
                    problems.append("bones.\(boneName): unknown channel \"\(key)\" (has \(bone.moves ? "x, y" : "rot"))")
                    continue
                }
                channels[channel.rawValue] = self.keys(keys, "bones.\(boneName).\(key)", duration: duration)
            }
        }

        var mask = [Double](repeating: 0, count: ClipBone.allCases.count)
        var maskListed = [Bool](repeating: false, count: ClipBone.allCases.count)
        if let value = layer["mask"] {
            for (boneName, weight) in object(value, "layer.mask").sorted(by: { $0.key < $1.key }) {
                let w = number(weight)
                if w == nil || w! < 0 || w! > 1 { problems.append("layer.mask.\(boneName): weight must be 0..1") }
                guard let bone = ClipBone.byName[boneName] else { problems.append("layer.mask: unknown bone \"\(boneName)\""); continue }
                mask[bone.rawValue] = w ?? 0
                maskListed[bone.rawValue] = true
            }
        } else {
            for boneName in bones.keys {
                if let bone = ClipBone.byName[boneName] {
                    mask[bone.rawValue] = 1
                    maskListed[bone.rawValue] = true
                }
            }
        }

        var targets = [ClipTarget?](repeating: nil, count: ClipEffector.allCases.count)
        let ik = object(c["ik"] ?? .object([:]), "ik")
        for (effectorName, value) in ik.sorted(by: { $0.key < $1.key }) {
            guard let effector = ClipEffector.allCases.first(where: { $0.name == effectorName }) else {
                problems.append("ik: unknown effector \"\(effectorName)\"")
                continue
            }
            let spec = object(value, "ik.\(effectorName)")
            let channelNames: Set<String> = effector.hasRoll ? ["x", "y", "roll", "weight"] : ["x", "y", "weight"]
            known(spec, channelNames.union(["space"]), "ik.\(effectorName)")
            let space = string(spec["space"]).flatMap(ClipSpace.init(rawValue:))
            if space == nil || !effector.spaces.contains(space!) {
                problems.append("ik.\(effectorName).space must be one of \(effector.spaces.map(\.rawValue).joined(separator: ", "))")
            }
            func track(_ key: String) -> ClipKeys? {
                spec[key].flatMap { self.keys($0, "ik.\(effectorName).\(key)", duration: duration) }
            }
            let weight = track("weight")
            if spec["weight"] == nil { problems.append("ik.\(effectorName): needs weight keys") }
            if let weight, weight.keys.contains(where: { $0.value < 0 || $0.value > 1 }) {
                problems.append("ik.\(effectorName).weight: values must be 0..1")
            }
            if let space, let weight {
                targets[effector.rawValue] = ClipTarget(space: space, x: track("x"), y: track("y"), roll: effector.hasRoll ? track("roll") : nil,
                                                        weight: weight)
            }
        }

        var swaps: [FigurePart: [ClipStepKey]] = [:]
        for (partName, value) in object(c["swaps"] ?? .object([:]), "swaps") {
            guard let part = FigurePart(rawValue: partName) else { problems.append("swaps: unknown part \"\(partName)\""); continue }
            swaps[part] = stepKeys(value, "swaps.\(partName)", duration: duration)
        }
        var order: [ClipStepKey] = []
        switch c["order"] {
        case nil: break
        case .array(let items)? where items.isEmpty: break
        case .array?:
            order = stepKeys(c["order"]!, "order", duration: duration)
            for key in order {
                if let value = key.value, ClipArrangement(rawValue: value) == nil {
                    problems.append("order: unknown arrangement \"\(value)\" (\(ClipArrangement.allCases.map(\.rawValue).joined(separator: ", ")))")
                }
            }
        default:
            problems.append("order must be a list of step keys")
        }

        var events: [FigureClip.Event] = []
        var lastEvent = -Double.infinity
        for value in list(c["events"], "events") {
            let e = object(value, "events")
            known(e, ["t", "name", "data"], "events")
            let t = number(e["t"])
            if t == nil || t! < 0 || t! > duration + 1e-9 { problems.append("events: time \(t.map { "\($0)" } ?? "?") outside 0..duration") }
            if let t, t < lastEvent { problems.append("events: times must not decrease") }
            lastEvent = t ?? lastEvent
            let eventName = string(e["name"]) ?? ""
            if !Self.eventNames.contains(eventName) && !Self.isCustomEvent(eventName) {
                problems.append("events: unknown event \"\(eventName)\" (custom events start with x, as xSound)")
            }
            switch e["data"] {
            case nil, .object?: break
            default: problems.append("events: data must be an object")
            }
            events.append(FigureClip.Event(time: t ?? 0, name: eventName, data: e["data"]))
        }

        if !problems.isEmpty { throw FigureClipError(clip: name ?? "?", problems: problems) }
        return FigureClip(
            name: name!, title: title, note: note, duration: duration, fps: fps, loop: loop, track: track!, mode: mode!,
            fadeIn: fadeIn, fadeOut: fadeOut, entry: entry!, next: next, stageSlope: stageSlope, events: events, stageSeat: seat,
            mask: mask, maskListed: maskListed, channels: channels, targets: targets, swaps: swaps, order: order
        )
    }

    // MARK: Pieces

    /// A numeric key track: at least one key, times in 0…duration and increasing, finite values, known eases.
    private mutating func keys(_ value: ClipValue, _ at: String, duration: Double) -> ClipKeys? {
        let items = list(value, at)
        if items.isEmpty { problems.append("\(at): needs at least one key"); return nil }
        var keys: [ClipKey] = []
        var last = -Double.infinity, ok = true
        for item in items {
            let k = object(item, at)
            known(k, ["t", "v", "ease"], at)
            let t = number(k["t"]), v = number(k["v"])
            if t == nil || t! < 0 || t! > duration + 1e-9 { problems.append("\(at): key time \(t.map { "\($0)" } ?? "?") outside 0..duration"); ok = false }
            if let t, !(t > last) { problems.append("\(at): key times must increase"); ok = false }
            last = t ?? last
            if v == nil { problems.append("\(at): key value must be a number"); ok = false }
            var ease = ClipEase.smooth
            switch k["ease"] {
            case nil: break
            case .string(let name)?:
                if let named = Self.namedEases[name] { ease = named } else { problems.append("\(at): unknown ease \"\(name)\""); ok = false }
            case .array(let list)?:
                let n = list.compactMap { number($0) }
                if list.count == 4, n.count == 4, (0...1).contains(n[0]), (0...1).contains(n[2]) {
                    ease = .bezier(n[0], n[1], n[2], n[3])
                } else {
                    problems.append("\(at): a Bézier ease is [x1, y1, x2, y2] with x1, x2 in 0..1")
                    ok = false
                }
            default:
                problems.append("\(at): an ease is a name or [x1, y1, x2, y2]")
                ok = false
            }
            keys.append(ClipKey(time: t ?? 0, value: v ?? 0, ease: ease))
        }
        return ok ? ClipKeys(keys) : nil
    }

    /// A step track: at least one key `{ t, v }`, times in 0…duration and increasing, values strings or null.
    private mutating func stepKeys(_ value: ClipValue, _ at: String, duration: Double) -> [ClipStepKey] {
        let items = list(value, at)
        if items.isEmpty { problems.append("\(at): needs at least one key") }
        var keys: [ClipStepKey] = []
        var last = -Double.infinity
        for item in items {
            let k = object(item, at)
            known(k, ["t", "v"], at)
            let t = number(k["t"])
            if t == nil || t! < 0 || t! > duration + 1e-9 { problems.append("\(at): key time \(t.map { "\($0)" } ?? "?") outside 0..duration") }
            if let t, !(t > last) { problems.append("\(at): key times must increase") }
            last = t ?? last
            switch k["v"] {
            case .string(let s)?: keys.append(ClipStepKey(time: t ?? 0, value: s))
            case .null?: keys.append(ClipStepKey(time: t ?? 0, value: nil))
            default: problems.append("\(at): a swap value is an attachment name or null")
            }
        }
        return keys
    }

    private mutating func known(_ object: [String: ClipValue], _ keys: Set<String>, _ at: String) {
        for key in object.keys.sorted() where !keys.contains(key) { problems.append("\(at): unknown key \"\(key)\"") }
    }

    private mutating func object(_ value: ClipValue?, _ at: String) -> [String: ClipValue] {
        if case .object(let o)? = value { return o }
        problems.append("\(at) must be an object")
        return [:]
    }

    private mutating func list(_ value: ClipValue?, _ at: String) -> [ClipValue] {
        switch value {
        case nil: return []
        case .array(let items)?: return items
        default:
            problems.append("\(at) must be a list")
            return []
        }
    }

    private mutating func optionalString(_ value: ClipValue?, _ at: String) -> String? {
        guard let value else { return nil }
        if case .string(let s) = value { return s }
        problems.append("\(at) must be a string")
        return nil
    }

    private func string(_ value: ClipValue?) -> String? {
        if case .string(let s)? = value { return s }
        return nil
    }

    /// A finite number no larger than `maxMagnitude`.
    private func number(_ value: ClipValue?) -> Double? {
        if case .number(let x)? = value, x.isFinite, abs(x) <= FigureClip.maxMagnitude { return x }
        return nil
    }

    static func isIdentifier(_ s: String) -> Bool {
        guard let first = s.unicodeScalars.first, ("a"..."z").contains(first) else { return false }
        return s.unicodeScalars.allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "_" }
    }

    /// x, a capital, then letters and digits (the schema's `x[A-Z][A-Za-z0-9]*`).
    static func isCustomEvent(_ s: String) -> Bool {
        let u = Array(s.unicodeScalars)
        guard u.count >= 2, u[0] == "x", ("A"..."Z").contains(u[1]) else { return false }
        return u.dropFirst(2).allSatisfy { ("a"..."z").contains($0) || ("A"..."Z").contains($0) || ("0"..."9").contains($0) }
    }
}
