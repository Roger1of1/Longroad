import Foundation

/// An age a figure is drawn at, youngest first: a body's age in the parts lab (character.json `age`; docs/handoffs/characters.md),
/// and the age level the figure is asked for. Roger, 10 November 2026: the drawn age is the day's age, relative to the person's
/// own normal (a daily score, being designed: `child`, `middle` or `old`), not their real age or their body age against others.
/// `young` is the reference figure's own age (the first PSD's figure, which Roger calls the child): asked for `child`, a family
/// without a child painted draws it, as the nearest age.
public enum FigureAge: String, CaseIterable, Sendable, Comparable {
    case child
    case young
    case middle
    case old

    public static func < (a: FigureAge, b: FigureAge) -> Bool { a.rank < b.rank }

    var rank: Int { Self.allCases.firstIndex(of: self)! }
}

/// The bodies the app can draw, and the rule that picks one for a figure family and an age level: **the seam where the choice of
/// body plugs in.** The person picks the family (sex and look) themselves, in onboarding and later in Settings, its default from
/// Health's biological sex (Roger, 9 November 2026); the age level is the day's (Roger, 10 November 2026; the daily score's lane).
/// Neither is wired yet, so every build draws the reference.
///
/// `resolve(family:age:)` takes the family's body at that age; a family not painted at that age, its nearest painted age on the
/// lab's scale child < young < middle < old (the younger of two as near); a family not painted at all, the reference body. Pure
/// and deterministic.
///
/// ```swift
/// let entry = FigureBodyCatalog.bundled.resolve(family: "first", age: .middle)
/// let body = FigureBody.bundled(entry.id) ?? .reference
/// ```
public struct FigureBodyCatalog: Sendable, Equatable {
    /// A registered body: its id (`FigureBody.id`), its family (`FigureBody.family`) and its age.
    public struct Entry: Sendable, Equatable, Hashable {
        public let id: String
        public let family: String
        public let age: FigureAge

        public init(id: String, family: String, age: FigureAge) {
            self.id = id
            self.family = family
            self.age = age
        }
    }

    /// The reference figure's family: the illustrator's first figure, the young man of the first PSD, and the ages painted after
    /// him (a body whose character.json names no family).
    public static let referenceFamily = "first"

    /// The reference figure's entry.
    public static let referenceEntry = Entry(id: FigureBody.reference.id, family: referenceFamily, age: .young)

    /// The bodies, the reference first; no two with one id.
    public let entries: [Entry]

    /// A catalog of `entries` and the reference (always there, first). A later entry with an id already listed is ignored.
    public init(_ entries: [Entry] = []) {
        var seen: Set<String> = [Self.referenceEntry.id]
        var list = [Self.referenceEntry]
        for entry in entries where seen.insert(entry.id).inserted { list.append(entry) }
        self.entries = list
    }

    /// A catalog of loaded bodies (each with an age the catalog knows; one without is left out) and the reference.
    public init(bodies: [FigureBody]) {
        self.init(bodies.compactMap { body in
            body.age.flatMap(FigureAge.init(rawValue:)).map { Entry(id: body.id, family: body.family, age: $0) }
        })
    }

    /// The reference alone.
    public static let reference = FigureBodyCatalog()

    /// The bodies the app ships (`Resources/figure-bodies.json`, written by tools/figure-rig/gen_art.py from the lab's registry;
    /// TEST-ONLY bodies are never in it) and the reference.
    public static let bundled: FigureBodyCatalog = loadBundled()

    /// Reads the bundled index; the reference alone when it is missing or does not read.
    static func loadBundled() -> FigureBodyCatalog {
        guard let url = Bundle.module.url(forResource: "figure-bodies", withExtension: "json"),
              let data = try? Data(contentsOf: url), let catalog = try? FigureBodyCatalog(json: data)
        else { return .reference }
        return catalog
    }

    /// A catalog file (format `longroad-figure-bodies`, version 1: `bodies`, each `id`, `family`, `age`) and the reference. An
    /// entry with an age the catalog does not know is refused.
    public init(json data: Data) throws {
        struct File: Decodable {
            struct Body: Decodable {
                let id: String
                let family: String?
                let age: String
            }

            let format: String
            let version: Int
            let bodies: [Body]
        }
        let file = try JSONDecoder().decode(File.self, from: data)
        guard file.format == "longroad-figure-bodies", file.version == 1 else {
            throw DecodingError.dataCorrupted(DecodingError.Context(codingPath: [], debugDescription: "not a longroad-figure-bodies file of version 1"))
        }
        let entries = try file.bodies.map { body -> Entry in
            guard let age = FigureAge(rawValue: body.age) else {
                throw DecodingError.dataCorrupted(DecodingError.Context(codingPath: [], debugDescription: "\(body.id): no age \(body.age)"))
            }
            return Entry(id: body.id, family: body.family ?? Self.referenceFamily, age: age)
        }
        self.init(entries)
    }

    /// The body to draw for `family` at `age`: that family's body at that age; else the family's nearest painted age on the scale
    /// child < young < middle < old (the younger of two equally near); else, a family with no body yet, the reference.
    public func resolve(family: String, age: FigureAge) -> Entry {
        let own = entries.filter { $0.family == family }
        guard let first = own.first else { return Self.referenceEntry }
        var best = first
        for entry in own.dropFirst() {
            let d = abs(entry.age.rank - age.rank), bestD = abs(best.age.rank - age.rank)
            if d < bestD || (d == bestD && entry.age < best.age) { best = entry }
        }
        return best
    }
}
