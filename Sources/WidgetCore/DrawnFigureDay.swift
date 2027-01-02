import Foundation

// His day's hours and the rule of a touch: what the clips' engine (`DrawnFigureLife`) and the film's have in common.

/// The hours of his day, local: he sits by the road from `evening` (from an hour before the usual bedtime where that is known), sleeps from
/// `night` (from that bedtime) and is up again at `morning`.
public struct DrawnFigureDay: Sendable, Equatable, Decodable {
    public let evening: Int
    public let night: Int
    public let morning: Int

    public init(evening: Int = 20, night: Int = 23, morning: Int = 6) {
        self.evening = evening
        self.night = night
        self.morning = morning
    }
}

/// How a touch is answered, in tenths of a second: at the first join at least `soonest` after it and at least `margin` after the timeline that
/// answers it was made; after an answer he waits `wait` for another one; after `peace` without one the count begins again.
///
/// **Why the margin:** the system has still to draw that timeline before anyone sees it. An answer that began the moment the timeline was made
/// would be under way, or over, when it comes on the screen. The strokes over him cover the wait. How long the drawing takes only a phone can
/// say: its first touch test sets this number (`life.json`, `touch.margin`).
///
/// **Why `orders`:** a person who greets you the same way every time is a button. Every row of touches takes the next order of the table's answers.
public struct DrawnFigureTouchRule: Sendable, Equatable, Decodable {
    public let soonest: Int
    public let margin: Int
    public let wait: Int
    public let peace: Int
    /// Which of the table's answers (`DrawnFigureAnswer.touch`) the first, second, third and fourth touch in a row get, one order for each row of
    /// touches, round and round. Empty: every row begins with the first and goes on in the table's order.
    public let orders: [[Int]]

    public init(soonest: Int = 6, margin: Int = 15, wait: Int = 40, peace: Int = 600, orders: [[Int]] = []) {
        self.soonest = soonest
        self.margin = margin
        self.wait = wait
        self.peace = peace
        self.orders = orders
    }

    /// The table's answer for the `row`th touch in a row, after `earlier` rows of touches; the last of an order holds for all that follow.
    func answer(row: Int, earlier: Int) -> Int {
        guard !orders.isEmpty else { return row }
        let order: [Int] = orders[max(earlier, 0) % orders.count]
        return order.indices.contains(row - 1) ? order[row - 1] : order.last ?? row
    }

    /// The first tenth at which the answer to a finger at `touched` may begin in a timeline made at `now`.
    func earliest(touched: Int, now: Int) -> Int { max(touched + soonest, now + margin) }
}

/// When it is evening and when he sleeps, by the clock where the phone is.
struct DrawnFigureDayClock {
    let calendar: Calendar
    private let day: DrawnFigureDay
    private let bedtime: Date?
    private let settled: Date?
    private let newUntil: Date?

    init(timeline: SceneWidgetTimeline, day: DrawnFigureDay, calendar: Calendar, newUntil: Date? = nil) {
        self.calendar = calendar
        self.newUntil = newUntil
        self.day = day
        self.bedtime = timeline.bedtime
        self.settled = timeline.settledAt
    }

    /// Whether the widget has only just come (`DrawnFigureLife.newFor`).
    func isNew(_ date: Date) -> Bool { newUntil.map { date < $0 } ?? false }

    /// From an hour before the usual bedtime where the picture knows it, else from `evening` on, until it is morning.
    func isEvening(_ date: Date) -> Bool {
        let hour: Int = calendar.component(.hour, from: date)
        guard let bedtime else { return hour >= day.evening || hour < day.morning }
        return hour < day.morning || isSince(bedtime.addingTimeInterval(-Self.beforeBed), date)
    }

    /// From the usual bedtime where the picture knows it, else from `night`, until `morning`, or until the day's new picture is there, if that
    /// is earlier (from the hour on at which the old one ends).
    func isAsleep(_ date: Date) -> Bool {
        let hour: Int = calendar.component(.hour, from: date)
        if hour < day.morning, let settled, settled <= date, calendar.isDate(settled, inSameDayAs: date),
           calendar.component(.hour, from: settled) >= WidgetCoreConstants.horizonHour {
            return false
        }
        guard let bedtime else { return hour >= day.night || hour < day.morning }
        return isSince(bedtime, date)
    }

    /// Whether the last of the days' `moment`s has gone by at `date`, and he has not got up since.
    private func isSince(_ moment: Date, _ date: Date) -> Bool {
        let since: TimeInterval = date.timeIntervalSince(moment)
        let last: Date = date.addingTimeInterval((since / Self.day).rounded(.down) * Self.day - since)
        guard let morning = calendar.date(bySettingHour: day.morning, minute: 0, second: 0, of: date) else { return false }
        let woke: Date = calendar.component(.hour, from: date) < day.morning ? morning.addingTimeInterval(-Self.day) : morning
        return last > woke
    }

    private static let day: TimeInterval = 86_400
    /// How long before the usual bedtime he sits down.
    private static let beforeBed: TimeInterval = 3_600

    /// The moments between the two dates at which one of these may change.
    func changes(from start: Date, until end: Date) -> [Date] {
        var found: [Date] = [newUntil].compactMap { $0 }
        for moment in bedtime.map({ [$0.addingTimeInterval(-Self.beforeBed), $0] }) ?? [] {
            let days: Double = (start.timeIntervalSince(moment) / Self.day).rounded(.up)
            found.append(moment.addingTimeInterval(days * Self.day))
        }
        var midnight: Date = calendar.startOfDay(for: start)
        while midnight < end {
            for hour in [day.morning, day.evening, day.night] {
                if let date = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: midnight) { found.append(date) }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: midnight), next > midnight else { break }
            midnight = next
        }
        return found.filter { $0 > start && $0 < end }
    }
}
