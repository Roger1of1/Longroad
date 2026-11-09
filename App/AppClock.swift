import Foundation

/// The time as the app's screens read it themselves (a `TimelineView`'s dates, the few views that ask for the date): the
/// device's. Only in DEBUG under `-DVClock` (`DebugClock`, the UI tests and the screenshot tour since 8 November 2026, UI review
/// U9) is it shifted to the pinned moment, as the composition root's clock is, so that the screens and the data they show agree
/// and two rounds of the same commit draw the same text ("Clear until 2:44 PM", the date, the trial's day). Release reads the
/// device's clock unchanged.
enum AppClock {
    /// Now, on the app's clock.
    static func now() -> Date {
        shown(Date())
    }

    /// `date`, a moment of the device's clock (a `TimelineView` context's), on the app's clock.
    static func shown(_ date: Date) -> Date {
        #if DEBUG
        DebugClock.offset.map { date.addingTimeInterval($0) } ?? date
        #else
        date
        #endif
    }
}
