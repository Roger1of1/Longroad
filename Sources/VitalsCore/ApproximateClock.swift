import Foundation

/// The one rule for a time the app only estimates (D-UI-25, 24 December 2026): it is said to the quarter hour, with "about" in the
/// sentence around it ("until about 2:45 PM"). When energy will rise or fall is an estimate, and "until 2:39 PM" claims a minute
/// nobody knows. Every sentence uses it: Home's answers, Details, the Energy page. A chart's axis and the value under a finger on a
/// chart keep the exact minute, because there the reader asks for it. A focus session's stretch, 25 to 50 minutes long, is said to
/// five minutes: a quarter of an hour would be half of it.
///
/// It returns a `Date`; the caller writes it in its own language and clock style ("2:45 PM", "14:45").
public enum ApproximateClock {

    /// The quarter hour `date` falls on, or the next one, on the wall clock: 2:39 is 2:45, and 2:50 is 3:00. Where that is not later
    /// than `now`, the next quarter after `now`. So no sentence names a time that has passed, Home's, which follow the clock, and the
    /// Home Screen widget's, which stands as it is until the change itself comes; and the two name the same time all along (until later
    /// on 25 December 2026 it was the nearest quarter, and the widget said "until 2:45 PM" at 2:49). Of `calendar` only the time zone
    /// counts.
    public static func quarterHour(_ date: Date, after now: Date, calendar: Calendar) -> Date {
        said(date, after: now, step: 15, zone: calendar.timeZone) { steps in steps.rounded(.up) }
    }

    /// To the nearest five minutes: 10:22 is 10:20, and at 10:21 it is 10:25.
    public static func fiveMinutes(_ date: Date, after now: Date, calendar: Calendar) -> Date {
        said(date, after: now, step: 5, zone: calendar.timeZone) { steps in (steps + 0.5).rounded(.down) }
    }

    private static func said(
        _ date: Date, after now: Date, step: Double, zone: TimeZone, rounded: (Double) -> Double
    ) -> Date {
        let shown: Date = onStep(step, date, in: zone, rounded)
        if shown > now { return shown }
        return onStep(step, now, in: zone) { steps in steps.rounded(.down) + 1 }
    }

    /// `date` moved to the whole step of `minutes` minutes that `chosen` picks from its count of steps. Counted on the zone's own wall
    /// clock, so that the steps are those a clock on the wall shows wherever the phone is, and from the minute it shows then: a change
    /// a few seconds after three is at three.
    private static func onStep(_ minutes: Double, _ date: Date, in zone: TimeZone, _ chosen: (Double) -> Double) -> Date {
        let offset = TimeInterval(zone.secondsFromGMT(for: date))
        let minute: Double = ((date.timeIntervalSince1970 + offset) / 60).rounded(.down)
        return Date(timeIntervalSince1970: chosen(minute / minutes) * minutes * 60 - offset)
    }
}
