import Foundation

/// The last touch on him in the Home Screen widget of one kind and size (26 December 2026, D-UI-31;
/// docs/plans/2026-12-26-picture-alone-and-living-widget.md, 4.4), kept in the App Group (`WidgetCoreConstants.Defaults.touchKey`).
/// `TouchHimIntent` writes it in the widget's process and the timeline asked for right after it reads it (`DrawnFigureLife`); the app does
/// neither. Device-local: not in backups, and cleared by Delete All Data with the App Group.
public struct WidgetTouch: Sendable, Equatable, Codable {
    /// When (stored in seconds since 1970).
    public let at: Date
    /// How many touches in a row this one makes: his answers grow with it.
    public let row: Int
    /// How many rows of touches came before this one: what he answers first goes round with it (`DrawnFigureTouchRule.answer`). 0 in a record
    /// from before it was kept.
    public let earlier: Int

    public init(at: Date, row: Int, earlier: Int = 0) {
        self.at = at
        self.row = row
        self.earlier = earlier
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        at = try values.decode(Date.self, forKey: .at)
        row = try values.decode(Int.self, forKey: .row)
        earlier = try values.decodeIfPresent(Int.self, forKey: .earlier) ?? 0
    }

    /// The touch at `now` after `last`: one more in the row, or after `peace` (seconds) without one the first of a new row. A last touch later
    /// than `now` counts as none: the phone's clock was set back.
    public static func after(_ last: WidgetTouch?, at now: Date, peace: TimeInterval) -> WidgetTouch {
        guard let last else { return WidgetTouch(at: now, row: 1) }
        guard last.at <= now, now < last.at.addingTimeInterval(peace) else { return WidgetTouch(at: now, row: 1, earlier: last.earlier + 1) }
        return WidgetTouch(at: now, row: last.row + 1, earlier: last.earlier)
    }

    // MARK: - In the App Group

    /// The last touch on the widget named `widget` (its kind and size); nil: none, or what is there cannot be read.
    public static func stored(widget: String, in defaults: UserDefaults) -> WidgetTouch? {
        all(in: defaults)[widget]
    }

    /// What `TouchHimIntent` does.
    public static func touch(widget: String, at now: Date, peace: TimeInterval, in defaults: UserDefaults) {
        var touches: [String: WidgetTouch] = all(in: defaults)
        touches[widget] = after(touches[widget], at: now, peace: peace)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        guard let data = try? encoder.encode(touches) else { return }
        defaults.set(data, forKey: WidgetCoreConstants.Defaults.touchKey)
    }

    private static func all(in defaults: UserDefaults) -> [String: WidgetTouch] {
        guard let data = defaults.data(forKey: WidgetCoreConstants.Defaults.touchKey) else { return [:] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return (try? decoder.decode([String: WidgetTouch].self, from: data)) ?? [:]
    }
}
