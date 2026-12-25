import Foundation

/// Why the figure has the age it is drawn at today: the reason the morning's record gives for its level
/// (`Insights.DailyFigureAge.Reason`, whose raw values these are; `DailyFigureAge.Reason.cause` maps them case by case).
///
/// It travels with the picture (`SceneParameters.figureAgeCause`, since SceneEngine 3.15.0) so that the widget can say why without
/// opening the records: level and cause come from the same record, and a reason can never be another day's (D-UI-25,
/// `docs/plans/2026-12-24-clear-first-minute.md`, section 3.8.2). In VitalsCore for the reason `FigureAgeLevel` is: Insights
/// produces it, the widget process does not link Insights.
///
/// **Encoding.** By name (`rawValue`); a later reason is a new case, and no stored value changes meaning.
public enum FigureAgeCause: String, Sendable, Hashable, Codable, CaseIterable {
    /// The night's heart ran calmer than usual (a child's day) or above usual (an old-timer's).
    case nightHeart
    /// Slept longer (a child's day) or shorter (an old-timer's) than usual.
    case sleepLength
    /// Went to bed later than usual (an old-timer's day only).
    case lateBedtime
    /// Moved more (a child's day) or less (an old-timer's) than usual yesterday.
    case movement
    /// An ordinary day, or no part that stands out in the level's direction.
    case usual
    /// The nights of the last week were hard (an acute yellow night, or a red one within seven).
    case strain
    /// The person said they feel unwell.
    case unwell
    /// Travelling.
    case travel
}
