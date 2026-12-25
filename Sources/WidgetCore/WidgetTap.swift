import Foundation
import SceneEngine

/// Which answer a touch on him gives (25 December 2026, D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`, sections 3.8.2 and
/// 3.12 (a)): the count of the touches that were answered and when the last one was, kept in the App Group
/// (`WidgetCoreConstants.Defaults.tapKey`). `NextFactIntent` writes it in the widget process, the drawn widget's timeline reads it
/// (`SceneWidgetTimeline.withWords`); the app does neither. Device-local: not in backups, and cleared by Delete All Data with the
/// App Group.
///
/// The rule is the one Home has: the first touch answers, the second opens the app.
/// - An answer stands for `answerDuration`, then the line at rest comes back by itself. While it stands there is no control over him,
///   so a touch anywhere opens the app; the touch that reaches the intent all the same (a quick second one, before WidgetKit has
///   drawn the new timeline) changes nothing.
/// - The first touch gives the first of the picture's answers (`WidgetFacts.Words.answers`), each later one the next, round and
///   round. After `roundDuration` without a touch, on another day (04:00 to 04:00) and on the widget's other size the round starts
///   from the first answer again.
public struct WidgetTap: Sendable, Equatable, Codable {

    /// The day the count belongs to, by the local date on which it began at 04:00: "2026-12-25".
    public let day: String
    /// The size of the widget that was touched: "small" or "medium".
    public let size: String
    /// The answered touches of this round, 1 for the first.
    public let count: Int
    /// When the last one was (stored in seconds since 1970).
    public let at: Date
    /// The answered touches of every round and size, counted up to `lessons`.
    public let taught: Int

    /// How long an answer stands: time to read it twice, and to touch again for more.
    public static let answerDuration: TimeInterval = 10
    /// How long the round waits for its next touch.
    public static let roundDuration: TimeInterval = 30 * 60
    /// The answered touches after which the hint under the line ("Tap for why") is not needed any more.
    public static let lessons = 3

    public init(day: String, size: String, count: Int, at: Date, taught: Int) {
        self.day = day
        self.size = size
        self.count = count
        self.at = at
        self.taught = taught
    }

    // MARK: - What stands, and what comes next

    /// The number of the answer that stands at `date` on the widget of `size`; nil: the line at rest does.
    public func standing(at date: Date, size: String, calendar: Calendar) -> Int? {
        guard isRound(at: date, size: size, calendar: calendar), date < at.addingTimeInterval(Self.answerDuration) else { return nil }
        return count
    }

    /// The number of the answer a touch at `date` gives on the widget of `size`.
    public static func next(after tap: WidgetTap?, at date: Date, size: String, calendar: Calendar) -> Int {
        guard let tap, tap.isRound(at: date, size: size, calendar: calendar) else { return 1 }
        return tap.count + 1
    }

    /// Whether the hint still belongs under the line.
    public static func teaches(_ tap: WidgetTap?) -> Bool {
        (tap?.taught ?? 0) < lessons
    }

    /// The state a touch at `now` leaves on the widget of `size`; nil: an answer stands, and nothing changes. `turn` is the number of
    /// the answer the control under the finger promised (`WidgetLine.Touch.turn`), so the words that come with the touch and the words
    /// of the timeline after it are always the same ones, however late WidgetKit drew the entry he was touched on.
    public static func touched(_ tap: WidgetTap?, turn: Int, size: String, at now: Date, calendar: Calendar) -> WidgetTap? {
        if tap?.standing(at: now, size: size, calendar: calendar) != nil { return nil }
        return WidgetTap(
            day: day(of: now, calendar: calendar), size: size, count: max(turn, 1), at: now,
            taught: min((tap?.taught ?? 0) + 1, lessons)
        )
    }

    /// Whether `date` is still in this round. A touch later than `date` counts as none: the phone's clock was set back.
    private func isRound(at date: Date, size: String, calendar: Calendar) -> Bool {
        self.size == size && day == Self.day(of: date, calendar: calendar) && at <= date
            && date < at.addingTimeInterval(Self.roundDuration)
    }

    static func day(of date: Date, calendar: Calendar) -> String {
        let start: Date = SceneHorizon.dayStart(containing: date, calendar: calendar)
        let parts = calendar.dateComponents([.year, .month, .day], from: start)
        func digits(_ value: Int?, _ count: Int) -> String {
            let text = String(value ?? 0)
            return String(repeating: "0", count: max(count - text.count, 0)) + text
        }
        return digits(parts.year, 4) + "-" + digits(parts.month, 2) + "-" + digits(parts.day, 2)
    }

    // MARK: - In the App Group

    /// The stored state; nil when there is none, or when what is there cannot be read: the round then starts from the first answer.
    public static func stored(in defaults: UserDefaults) -> WidgetTap? {
        decoded(defaults.data(forKey: WidgetCoreConstants.Defaults.tapKey))
    }

    /// What `NextFactIntent` does.
    public static func touch(turn: Int, size: String, at now: Date, calendar: Calendar, in defaults: UserDefaults) {
        guard let tap = touched(stored(in: defaults), turn: turn, size: size, at: now, calendar: calendar), let data = tap.encoded() else {
            return
        }
        defaults.set(data, forKey: WidgetCoreConstants.Defaults.tapKey)
    }

    static func decoded(_ data: Data?) -> WidgetTap? {
        guard let data else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(WidgetTap.self, from: data)
    }

    func encoded() -> Data? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = .sortedKeys
        return try? encoder.encode(self)
    }
}
