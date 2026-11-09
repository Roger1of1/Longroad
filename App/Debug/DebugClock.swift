#if DEBUG
import Foundation

/// DEBUG only: `-DVClock 2026-10-15T10:30:00` (local time, to the second) starts the app's clock at that moment (8 November 2026,
/// UI review U9). The UI tests and the screenshot tour pass it on every launch (`LaunchScenario.clockPin`): Home's text depends on
/// the time of the Mac round (the forecast's "until", the 20:00 subtitle, the report chosen after midnight, the date in the
/// header), so two rounds of the same commit took different screenshots, and a round near midnight or 20:00 took code paths the
/// others did not. The clock runs on from the pinned moment at the device's pace (an offset, not a frozen time), so what waits
/// for time to pass still sees it pass. The composition root's clock (`AppEnvironment.shared()`) and the screens' own reads
/// (`AppClock`) take the same offset; the figure's own animation is pinned apart (`-DVFigureAt`). Release compiles none of it.
enum DebugClock {
    /// The pinned moment less the device's time when the clock was first read (at the composition root's build, before anything
    /// is drawn); nil without `-DVClock` or with a value that does not parse.
    static let offset: TimeInterval? = {
        guard let text = UserDefaults.standard.string(forKey: "DVClock"), let pinned = parse(text) else { return nil }
        return pinned.timeIntervalSince(Date())
    }()

    /// `yyyy-MM-dd'T'HH:mm:ss` in the device's zone, Gregorian, whatever the device's calendar and locale.
    static func parse(_ text: String) -> Date? {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return formatter.date(from: text)
    }
}
#endif
