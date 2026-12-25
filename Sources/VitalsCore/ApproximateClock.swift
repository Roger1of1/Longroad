import Foundation

/// The one rule for a time the app only estimates (D-UI-25, 24 December 2026): it is said to the quarter hour, with "about" in the
/// sentence around it ("until about 2:45 PM"). When energy will rise or fall is an estimate, and "until 2:39 PM" claims a minute
/// nobody knows. Every sentence uses it: Home's answers, Details, the Energy page. A chart's axis and the value under a finger on a
/// chart keep the exact minute, because there the reader asks for it. A focus session's stretch, 25 to 50 minutes long, is said to
/// five minutes: a quarter of an hour would be half of it.
///
/// It returns a `Date`; the caller writes it in its own language and clock style ("2:45 PM", "14:45").
public enum ApproximateClock {

    /// `date` at the nearest quarter hour on the wall clock (halfway goes to the later one). Where that is not later than `now`, the
    /// next quarter after `now`, so that no sentence says "until about" a time that has passed: 2:52 at 2:50 is 3:00, not 2:45.
    /// Of `calendar` only the time zone counts.
    public static func quarterHour(_ date: Date, after now: Date, calendar: Calendar) -> Date {
        nearest(900, to: date, after: now, zone: calendar.timeZone)
    }

    /// The same to five minutes: 10:22 is 10:20, and at 10:21 it is 10:25.
    public static func fiveMinutes(_ date: Date, after now: Date, calendar: Calendar) -> Date {
        nearest(300, to: date, after: now, zone: calendar.timeZone)
    }

    private static func nearest(_ step: TimeInterval, to date: Date, after now: Date, zone: TimeZone) -> Date {
        let nearest: Date = onStep(step, date, in: zone) { steps in (steps + 0.5).rounded(.down) }
        if nearest > now { return nearest }
        return onStep(step, now, in: zone) { steps in steps.rounded(.down) + 1 }
    }

    /// `date` moved to the whole step `chosen` picks from its count of steps. Counted on the zone's own wall clock, so that the
    /// steps are those a clock on the wall shows wherever the phone is.
    private static func onStep(_ step: TimeInterval, _ date: Date, in zone: TimeZone, _ chosen: (Double) -> Double) -> Date {
        let offset = TimeInterval(zone.secondsFromGMT(for: date))
        let steps: Double = (date.timeIntervalSince1970 + offset) / step
        return Date(timeIntervalSince1970: chosen(steps) * step - offset)
    }
}
