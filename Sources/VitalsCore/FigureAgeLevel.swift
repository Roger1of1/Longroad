import Foundation

/// The figure's age on a day: how today compares with the person's own recent days, never their real age, their body age or
/// other people (Roger, 10 November 2026; design note `docs/plans/2026-11-10-figure-daily-age-design.md`, adopted that day; spec
/// §10.2). Insights decides it each morning (`DailyFigureAge`); phase 2 hands it, with the person's chosen figure family, to the
/// figure resolver (`FigureRig.FigureBodyCatalog.resolve(family:age:)`), which draws the family's painting at that age.
///
/// In VitalsCore because Insights produces it and SceneEngine, SceneRendering, WidgetCore and Storage will read it, and the widget
/// process does not link Insights (the same reason `StatusTier` lives here).
///
/// **Encoding.** By name (`rawValue`: `child`, `middle`, `old`), never by rank, so a later level (a teenager between child and
/// middle, a very old person) is a new case and a new split of the percentile, and no stored value changes meaning. `ageRank`
/// orders the levels youngest first, as `FigureRig.FigureAge` does; it is never encoded.
public enum FigureAgeLevel: String, Sendable, Hashable, Codable, CaseIterable, Comparable {
    /// The best quarter of the person's own recent days ("a child's day").
    case child
    /// The middle half ("a grown-up's day"), and the level of travel days.
    case middle
    /// The hardest quarter, and strain or "feeling unwell" mornings ("an old-timer's day").
    case old

    /// Youngest first: child 0, middle 1, old 2. For ordering only; never encoded.
    public var ageRank: Int {
        switch self {
        case .child: 0
        case .middle: 1
        case .old: 2
        }
    }

    public static func < (lhs: FigureAgeLevel, rhs: FigureAgeLevel) -> Bool { lhs.ageRank < rhs.ageRank }
}
