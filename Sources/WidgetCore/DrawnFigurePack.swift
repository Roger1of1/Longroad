import Foundation
import VitalsCore

/// What he does in a clip of the drawn figure: a name in the table of his life (`DrawnFigureClips`), `walk`, `stop`, `sit`, `waveWalk`. **Open on
/// purpose** (Roger, 28 November 2026: the actions and the ages are packs to combine, never a set fixed once drawn): any name the
/// table carries can play, so an action drawn tomorrow is an entry of the table and no line here.
public struct DrawnFigureAction: RawRepresentable, Hashable, Sendable, Comparable, CustomStringConvertible {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public var description: String { rawValue }

    public static func < (lhs: DrawnFigureAction, rhs: DrawnFigureAction) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// One action drawn for one age: a clip of the table, by its name there, `<age>.<action>` (`middle.walk`).
public struct DrawnFigurePack: Sendable, Hashable, Comparable, CustomStringConvertible {
    public let age: FigureAgeLevel
    public let action: DrawnFigureAction

    public init(_ age: FigureAgeLevel, _ action: DrawnFigureAction) {
        self.age = age
        self.action = action
    }

    public var rawValue: String { age.rawValue + "." + action.rawValue }

    public var description: String { rawValue }

    /// The pack a raw value names: a known age, a dot, a non-empty action; nil for anything else.
    public init?(rawValue: String) {
        guard let dot = rawValue.firstIndex(of: "."), let age = FigureAgeLevel(rawValue: String(rawValue[..<dot])) else { return nil }
        let action: String = String(rawValue[rawValue.index(after: dot)...])
        guard !action.isEmpty else { return nil }
        self.init(age, DrawnFigureAction(rawValue: action))
    }

    /// Youngest age first, then by name.
    public static func < (lhs: DrawnFigurePack, rhs: DrawnFigurePack) -> Bool {
        lhs.age != rhs.age ? lhs.age < rhs.age : lhs.action < rhs.action
    }
}
