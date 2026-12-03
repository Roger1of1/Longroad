import Foundation
import SceneEngine
import VitalsCore

/// An action a drawn pack shows (28 November 2026): the name of what the figure does in a clip of the loops' table under `ages`
/// (`DrawnFigureLoops.ages`, keyed by `FigureAgeLevel`'s raw value, then by this raw value). **Open on purpose** (Roger, 28
/// November 2026, docs/handoffs/drawn-ages.md: the actions and the ages are packs to combine, never a set fixed once drawn): any
/// name the table carries is kept and can play, so a pack drawn tomorrow (`"old": {"tell": …}`) decodes and plays with no change
/// here; which state plays it is one line of `DrawnFigurePlays`. The constants are the names in use or already planned (the
/// action-packs matrix, docs/plans/2026-11-24-action-packs-matrix.md, section 8).
public struct DrawnFigureAction: RawRepresentable, Hashable, Sendable, Comparable, CustomStringConvertible {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public var description: String { rawValue }

    public static func < (lhs: DrawnFigureAction, rhs: DrawnFigureAction) -> Bool { lhs.rawValue < rhs.rawValue }

    /// Walking (and running, where the age has no run). Baked 28 November 2026 for the grown-up; the older man's walk is still
    /// being drawn and joins the table when it passes review (until then his walking day plays the child's drawings).
    public static let walk = DrawnFigureAction(rawValue: "walk")
    /// Standing. Baked 28 November 2026 for the grown-up and the older man.
    public static let stand = DrawnFigureAction(rawValue: "stand")
    /// Sitting (resting, reading). Baked 28 November 2026 for the grown-up and the older man.
    public static let seat = DrawnFigureAction(rawValue: "seat")
    /// Running. Baked 28 November 2026 for the child and the grown-up (the older man has none).
    public static let run = DrawnFigureAction(rawValue: "run")
    /// The age's tell, tired, standing or walking (the matrix's step 3: the grown-up's hand on his lower back, the older man's
    /// hands folded on the cane). Not drawn yet.
    public static let tell = DrawnFigureAction(rawValue: "tell")
    /// The tired seat (the matrix's step 4). Not drawn yet.
    public static let tiredSeat = DrawnFigureAction(rawValue: "tiredSeat")
    /// Recovering after a workout (the matrix's step 5). Not drawn yet.
    public static let recover = DrawnFigureAction(rawValue: "recover")
    /// The idle seat (2 December 2026, a cycle: `DrawnFigureCycle`): seated and fine, resting most of each period and acting now
    /// and then (Roger's plan: stand up, scratch the back of the head, a few slow steps, sit back down). Not drawn yet.
    public static let idleSeat = DrawnFigureAction(rawValue: "idleSeat")
    /// The idle stand (a cycle): standing, resting most of each period and acting now and then. Not drawn yet.
    public static let idleStand = DrawnFigureAction(rawValue: "idleStand")
    /// The tired idle seat (a cycle): seated and tired, resting most of each period and showing the tiredness now and then.
    /// Baked for the child (2 December 2026: his seat held, his seated yawn now and then; composed from the moves table since
    /// that evening); a yawn says tired, so the fine seat never plays it.
    public static let idleTiredSeat = DrawnFigureAction(rawValue: "idleTiredSeat")
    /// The tired idle stand (a cycle). Not drawn yet.
    public static let idleTiredStand = DrawnFigureAction(rawValue: "idleTiredStand")

    /// The names above, in the order the preview lists an age's packs and cycles; a name not here comes after them, sorted.
    public static let known: [DrawnFigureAction] = [
        .walk, .stand, .seat, .run, .tell, .tiredSeat, .recover, .idleSeat, .idleStand, .idleTiredSeat, .idleTiredStand,
    ]
}

/// A drawn pack: one action drawn for one age (`middle.walk`), a clip of the table's `ages`, or since 2 December 2026 a cycle of
/// its `cycles` (`child.idleTiredSeat`, `DrawnFigureCycle`): one namespace, a name is a pack's or a cycle's, never both. Its raw
/// value, `<age>.<action>`, is how the beta builds' clip preview stores it in the App Group (the widget and the app read the same
/// string).
public struct DrawnFigurePack: Sendable, Hashable, Comparable, CustomStringConvertible {
    public let age: FigureAgeLevel
    public let action: DrawnFigureAction

    public init(_ age: FigureAgeLevel, _ action: DrawnFigureAction) {
        self.age = age
        self.action = action
    }

    /// `<age>.<action>` (`middle.walk`).
    public var rawValue: String { age.rawValue + "." + action.rawValue }

    public var description: String { rawValue }

    /// The pack a raw value names: a known age, a dot, a non-empty action name (any: actions are open); nil for anything else.
    public init?(rawValue: String) {
        guard let dot = rawValue.firstIndex(of: "."), let age = FigureAgeLevel(rawValue: String(rawValue[..<dot])) else { return nil }
        let action: String = String(rawValue[rawValue.index(after: dot)...])
        guard !action.isEmpty else { return nil }
        self.init(age, DrawnFigureAction(rawValue: action))
    }

    /// Youngest age first; within an age the known actions in `DrawnFigureAction.known`'s order, then any other by name.
    public static func < (lhs: DrawnFigurePack, rhs: DrawnFigurePack) -> Bool {
        if lhs.age != rhs.age { return lhs.age < rhs.age }
        let known: [DrawnFigureAction] = DrawnFigureAction.known
        let left: Int = known.firstIndex(of: lhs.action) ?? known.count
        let right: Int = known.firstIndex(of: rhs.action) ?? known.count
        return left != right ? left < right : lhs.action < rhs.action
    }
}

extension DrawnFigureMotion {

    /// The decision for a pack the table holds (`DrawnFigurePlays.play`): the environment's still where it keeps one (as for a
    /// drawing, in the same order), else the pack; then `resolve(_:packAvailability:)` asks the bundle.
    public static func decide(pack: DrawnFigurePack, environment: Environment) -> Decision {
        if let still = environmentStill(environment) { return .still(still) }
        return .playPack(pack)
    }

    /// `decision` with what the bundle holds for the pack it plays: a pack that cannot play becomes the still, saying why. A
    /// still stays as it is.
    public static func resolve(_ decision: Decision, packAvailability availability: Availability) -> Decision {
        guard case .playPack(let pack) = decision else { return decision }
        switch availability {
        case .ready: return decision
        case .noTable: return .still(.noTable)
        case .notInTable: return .still(.noPack(pack))
        case .fontsMissing(let count): return .still(.packFontsMissing(pack, count: count))
        }
    }
}

extension DrawnFigureLoops {

    /// The pack `pack`'s clip, when the table is readable and the clip usable; nil otherwise (today's choice plays).
    public func clip(_ pack: DrawnFigurePack) -> Clip? {
        guard isReadable, let found = ages?[pack.age]?[pack.action], found.isUsable else { return nil }
        return found
    }

    /// The clip a cold start's first frame is drawn from for the pack `pack` (28 November 2026; `DrawnFigureStartFrame`, as
    /// `startClip(for:)` is for a drawing): the pack's own clip, from this table alone, no font asked about; nil where the table
    /// holds no usable clip for it. Its frame due at the moving entry's date is `Clip.startFrame(at:)`, for a clip of any period
    /// (the text's seconds pair, "00", is 0 mod 2 and 0 mod 3 alike).
    public func startClip(for pack: DrawnFigurePack) -> Clip? {
        clip(pack)
    }

    /// Every pack the table holds usable, sorted (`DrawnFigurePack`'s order): what the beta builds' preview offers.
    public var packs: [DrawnFigurePack] {
        guard isReadable, let ages else { return [] }
        var found: [DrawnFigurePack] = []
        for (age, actions) in ages {
            for (action, clip) in actions where clip.isUsable {
                found.append(DrawnFigurePack(age, action))
            }
        }
        return found.sorted()
    }

    /// Whether the pack `pack` can play from this table (as `availability(_:sampled:isRegistered:)` for a loop).
    public func availability(
        _ pack: DrawnFigurePack, sampled: Bool = false, isRegistered: (String) -> Bool
    ) -> DrawnFigureMotion.Availability {
        guard isReadable else { return .noTable }
        return Self.availability(of: clip(pack), sampled: sampled, isRegistered: isRegistered)
    }

    /// Every PostScript name the pack `pack` plays with, its pulse shutter's last.
    public func fontNames(_ pack: DrawnFigurePack) -> [String] {
        clip(pack)?.fontNames ?? []
    }

    /// An object of the table's JSON keyed by age, then by action name (`ages`, and since 2 December 2026 `cycles`), read
    /// leniently: every action name is kept (actions are open, `DrawnFigureAction`); an age this reader does not know is left out
    /// (no day is drawn at it); an entry that cannot be read is left out and named in `unreadable` (`<age>.<action>`, or `<age>`
    /// for an age that is not an object; the table prefixes the key); an object that is not one reads as none. Nothing in it can
    /// fail the table.
    struct ByAgeEntry<Value: Decodable>: Decodable {
        let clips: [FigureAgeLevel: [DrawnFigureAction: Value]]
        let unreadable: [String]

        init(from decoder: any Decoder) throws {
            let raw: [String: LenientActions<Value>] = (try? [String: LenientActions<Value>](from: decoder)) ?? [:]
            var clips: [FigureAgeLevel: [DrawnFigureAction: Value]] = [:]
            var bad: [String] = []
            for (ageName, entry) in raw {
                guard let age = FigureAgeLevel(rawValue: ageName) else { continue }
                guard let actions = entry.actions else {
                    bad.append(ageName)
                    continue
                }
                var known: [DrawnFigureAction: Value] = [:]
                for (actionName, actionEntry) in actions where !actionName.isEmpty {
                    if let clip = actionEntry.value {
                        known[DrawnFigureAction(rawValue: actionName)] = clip
                    } else {
                        bad.append(ageName + "." + actionName)
                    }
                }
                if !known.isEmpty { clips[age] = known }
            }
            self.clips = clips
            self.unreadable = bad
        }
    }

    /// One age's object, nil where it is not an object (named in `unreadable` as `<age>`).
    struct LenientActions<Value: Decodable>: Decodable {
        let actions: [String: Lenient<Value>]?

        init(from decoder: any Decoder) throws {
            actions = try? [String: Lenient<Value>](from: decoder)
        }
    }

    /// One entry, nil where it cannot be read.
    struct Lenient<Value: Decodable>: Decodable {
        let value: Value?

        init(from decoder: any Decoder) throws {
            value = try? Value(from: decoder)
        }
    }
}
