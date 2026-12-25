/// The scene Home's sample days (D-UI-25, 24 December 2026; `docs/plans/2026-12-24-clear-first-minute.md`, sections 3.1 and 3.2),
/// in the order of its choices; the first one opens it. Between them they show three hills, all three skies and all three ages of
/// the person, one story each: whoever has tried them has learned the whole picture. Their values: `ExampleDay+Samples.swift`.
public enum SampleDay: String, Sendable, CaseIterable {
    /// A week of good nights: an easy hill, a clear sky, a child.
    case rested
    /// An ordinary week: a flat road, clouds, the person's usual self.
    case usual
    /// A week of poor recovery: a very steep hill, rain, an old man.
    case wornOut
}
