import Foundation
import SceneEngine

/// The last touch on the Home Screen widget that was answered (25 December 2026, D-UI-25;
/// `docs/plans/2026-12-24-clear-first-minute.md`, section 3.13 (b) to (d)), kept in the App Group
/// (`WidgetCoreConstants.Defaults.tapKey`). `PictureWordsIntent` writes it in the widget process, the drawn widget's timeline reads it
/// (`SceneWidgetTimeline.withWords`); the app does neither. Device-local: not in backups, and cleared by Delete All Data with the
/// App Group.
///
/// The rule is the one Home has: the first touch answers, the second opens the app. The words stand for `answerDuration`, then the line
/// at rest comes back by itself. While they stand there is no control on the widget, so a touch anywhere opens the app; one that
/// reaches the intent all the same (a quick second touch, before WidgetKit has drawn the new timeline) changes nothing.
public struct WidgetTap: Sendable, Equatable, Codable {

    /// The size of the widget that was touched: "small" or "medium". The other one keeps its line.
    public let size: String
    /// When (stored in seconds since 1970).
    public let at: Date
    /// The touches answered so far on either size, counted up to `lessons`.
    public let taught: Int

    /// How long the words stand: time to read them twice, and to touch again for more.
    public static let answerDuration: TimeInterval = 10
    /// The answered touches after which the hint under the line ("Tap for more") is not needed any more.
    public static let lessons = 3

    public init(size: String, at: Date, taught: Int) {
        self.size = size
        self.at = at
        self.taught = taught
    }

    /// Whether its words stand at `date` on the widget of `size`. A touch later than `date` counts as none: the phone's clock was set
    /// back.
    public func stands(at date: Date, size: String) -> Bool {
        self.size == size && at <= date && date < at.addingTimeInterval(Self.answerDuration)
    }

    /// Whether the hint still belongs under the line.
    public static func teaches(_ tap: WidgetTap?) -> Bool {
        (tap?.taught ?? 0) < lessons
    }

    /// The state a touch at `now` leaves on the widget of `size`; nil: the words stand there, and nothing changes.
    public static func touched(_ tap: WidgetTap?, size: String, at now: Date) -> WidgetTap? {
        if tap?.stands(at: now, size: size) == true { return nil }
        return WidgetTap(size: size, at: now, taught: min((tap?.taught ?? 0) + 1, lessons))
    }

    // MARK: - In the App Group

    /// The stored state; nil when there is none, or when what is there cannot be read: nobody has touched it yet, then.
    public static func stored(in defaults: UserDefaults) -> WidgetTap? {
        decoded(defaults.data(forKey: WidgetCoreConstants.Defaults.tapKey))
    }

    /// What `PictureWordsIntent` does.
    public static func touch(size: String, at now: Date, in defaults: UserDefaults) {
        guard let tap = touched(stored(in: defaults), size: size, at: now), let data = tap.encoded() else { return }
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
