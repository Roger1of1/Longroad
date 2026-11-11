import Foundation
import SceneEngine
import VitalsCore

/// A figure age chosen for one calendar day and drawn instead of the day's recorded one (the daily age's phase 2, 11 November 2026).
/// Pure and inert: only builds that offer a preview make one (the app and widget targets of the Beta and Internal configurations,
/// which store it themselves); every other build draws `SceneParameters.figureAge` as it is. It is never recorded: it changes no
/// snapshot, record or report, only the body Home and the widgets resolve (`drawn(recorded:override:sketched:at:calendar:)`),
/// and it lapses at the end of the day it was chosen on, so the next morning draws the day's own age again.
public struct FigureAgeOverride: Sendable, Hashable, Codable {
    /// The age drawn instead.
    public let level: FigureAgeLevel
    /// The calendar day it was chosen on, year × 10 000 + month × 100 + day, in the chooser's calendar.
    public let day: Int

    public init(level: FigureAgeLevel, day: Int) {
        self.level = level
        self.day = day
    }

    /// Chosen at `date`.
    public init(level: FigureAgeLevel, chosenAt date: Date, calendar: Calendar) {
        self.init(level: level, day: Self.dayKey(date, calendar: calendar))
    }

    /// The day key of `date`.
    public static func dayKey(_ date: Date, calendar: Calendar) -> Int {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return (parts.year ?? 0) * 10_000 + (parts.month ?? 0) * 100 + (parts.day ?? 0)
    }

    /// Whether it still holds at `date` (the same calendar day).
    public func holds(at date: Date, calendar: Calendar) -> Bool {
        day == Self.dayKey(date, calendar: calendar)
    }

    /// The age to draw: the override while it holds, else the recorded one. A sketched figure (the no-data sketch) keeps the
    /// reference whatever is chosen, as it does on any day.
    public static func drawn(
        recorded: FigureAgeLevel?, override: FigureAgeOverride?, sketched: Bool, at date: Date, calendar: Calendar
    ) -> FigureAgeLevel? {
        guard !sketched else { return nil }
        guard let override, override.holds(at: date, calendar: calendar) else { return recorded }
        return override.level
    }

    /// The stored form (sorted-key JSON); nil if it cannot be written.
    public func encoded() -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try? encoder.encode(self)
    }

    /// The stored form read back; nil for nothing stored or anything unreadable (draws the recorded age).
    public static func decoded(_ data: Data?) -> FigureAgeOverride? {
        data.flatMap { try? JSONDecoder().decode(FigureAgeOverride.self, from: $0) }
    }
}
