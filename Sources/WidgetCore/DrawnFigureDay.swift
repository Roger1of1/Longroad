import Foundation

// His day's hours and the rule of a touch, as the film's table has them (`DrawnFilm.day`, `DrawnFilm.touch`).

/// The hours of his day, local: he sits by the road from `evening` (from an hour before the usual bedtime where that is known) and sleeps from `night`
/// (from that bedtime). When he gets up no table says (`DrawnFigureDayClock`).
public struct DrawnFigureDay: Sendable, Equatable, Decodable {
    public let evening: Int
    public let night: Int

    public init(evening: Int = 20, night: Int = 23) {
        self.evening = evening
        self.night = night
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
    /// Which of the table's answers (`DrawnFilm.Answer.order`) the first, second, third and fourth touch in a row get, one order for each row of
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

/// When he sits down in the evening, when he sleeps and when he gets up, by the clock where the phone is.
///
/// **He is up when the owner is** (2 January 2027, D-UI-36; docs/plans/2027-01-01-acts-by-reason.md, section 4). From the usual bedtime he sleeps until the
/// picture of the new day is there, which the app makes out of the night's record, minutes after the phone is first unlocked. (Until then he had been
/// out walking from six on, whatever the owner did.)
///
/// **He does not sleep on beside somebody who is awake.** A widget that hardly moves while its owner looks at it is what this film is there to end. So he
/// waits for that picture only half an hour longer than the owner slept last, by the clock, or until seven where nobody knows when that was (whoever has
/// no nights has no record to wait for). If the owner sleeps longer, nobody sees him walk; if the record is late, he is up all the same, and whom it makes
/// of him comes when it does. And whoever has the phone in hand in the last two hours before that is up, and so is he: after a finger on him, when somebody
/// says in the app how they feel, or puts the widget on the Home Screen.
struct DrawnFigureDayClock {
    /// One of his nights. In the hour before it he sits and his head is heavy.
    struct Night: Sendable, Equatable {
        let evening: Date
        let begins: Date
        let ends: Date
    }

    private let calendar: Calendar
    private let day: DrawnFigureDay
    private let person: SceneWidgetPersonDay
    /// When the widget came to the Home Screen, or this build of it; nil: long ago.
    private let since: Date?
    /// When a finger was on him last.
    private let touched: Date?

    /// How long before the usual bedtime he sits down.
    private static let beforeBed: TimeInterval = 3_600
    /// How many minutes later than the owner did last he gets up by himself, and at which minute of the day where nobody knows that.
    private static let later = 30
    private static let byHimself = 7 * 60
    /// How long before that somebody with the phone in hand is up. (Earlier than that they are awake in the middle of the night, and he only opens his eyes.)
    private static let inHand: TimeInterval = 2 * 3_600
    /// The minutes of the day at which a night is over. (Whoever works at night and sleeps by day has got up at another hour, and it says nothing of his;
    /// the picture knows no bedtime then either, `SceneWidgetPlanner.bedtime(of:calendar:)`.)
    private static let mornings: Range<Int> = WidgetCoreConstants.horizonHour * 60..<14 * 60

    init(person: SceneWidgetPersonDay, day: DrawnFigureDay, calendar: Calendar, since: Date? = nil, touched: Date? = nil) {
        self.person = person
        self.day = day
        self.calendar = calendar
        self.since = since
        self.touched = touched
    }

    /// Whether the widget has only just come, and until when it has (`DrawnFilmLife.newFor`).
    func isNew(_ date: Date) -> Bool { newUntil.map { date < $0 } ?? false }
    private var newUntil: Date? { since?.addingTimeInterval(DrawnFilmLife.newFor) }

    /// The nights of which something lies between the two dates, in order, each with the evening before it.
    func nights(from start: Date, until end: Date) -> [Night] {
        var found: [Night] = []
        // (From the night on that began yesterday, and with the one after midnight whose evening is today's.)
        var midnight: Date? = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: start))
        while let day = midnight, day < end.addingTimeInterval(Self.beforeBed) {
            if let night = night(on: day), night.ends > start, night.evening < end { found.append(night) }
            midnight = calendar.date(byAdding: .day, value: 1, to: day)
        }
        return found
    }

    /// The moments between the two dates at which one of these changes; `nights`: those between them.
    func changes(from start: Date, until end: Date, _ nights: [Night]) -> [Date] {
        (nights.flatMap { [$0.evening, $0.begins, $0.ends] } + [newUntil].compactMap { $0 }).filter { $0 > start && $0 < end }
    }

    /// The night that begins on the day of `midnight`.
    private func night(on midnight: Date) -> Night? {
        let bedtime: Int? = person.bedtime.map(minute)
        guard let begins = time(bedtime ?? day.night * 60, on: midnight), let next = calendar.date(byAdding: .day, value: 1, to: midnight)
        else { return nil }
        /// The first moment after he has gone to sleep at which a clock shows that minute of a day.
        func first(_ minute: Int) -> Date? { [midnight, next].compactMap { time(minute, on: $0) }.first { $0 > begins } }
        let evening: Date? = bedtime == nil ? time(day.evening * 60, on: midnight) : begins.addingTimeInterval(-Self.beforeBed)
        let last: Int? = person.wokeAt.map(minute).flatMap { Self.mornings.contains($0) ? $0 : nil }
        guard let dawn = first(Self.mornings.lowerBound), let byHimself = first(last.map { $0 + Self.later } ?? Self.byHimself) else { return nil }
        // The owner is up where a picture knows of this very night. (One that is made before four, when a picture's day ends, knows of the last one.)
        let night: [Date] = [person.settledAt, person.wokeAt].compactMap { $0 }.filter { $0 >= dawn }
        let hand: [Date] = [person.saidAt, since, touched].compactMap { $0 }.filter { $0 >= max(dawn, byHimself.addingTimeInterval(-Self.inHand)) }
        let isUp: Date? = (night + hand).filter { $0 < byHimself }.min()
        return Night(evening: min(evening ?? begins, begins), begins: begins, ends: isUp ?? byHimself)
    }

    /// The minute of its day a date lies in, and the date at which a clock shows that on the day of `midnight`.
    private func minute(_ date: Date) -> Int {
        let time: DateComponents = calendar.dateComponents([.hour, .minute], from: date)
        return (time.hour ?? 0) * 60 + (time.minute ?? 0)
    }

    private func time(_ minute: Int, on midnight: Date) -> Date? {
        calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: midnight)
    }
}
