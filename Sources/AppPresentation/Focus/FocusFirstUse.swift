import FocusSession
import Foundation

/// Focus taught at its first use (UI plan lane 3, U-10; 21 November 2026, Roger: "按你建议"): the tour no longer explains focus;
/// the session entry does, on its reading stretch, until a session's first walk segment has begun once
/// (`AppPreferences.focusIntroduced`). Pure, tested on Linux too.
public enum FocusFirstUse {

    /// The session's first walk segment has begun by `date`, before the session ended: from then on focus has been taught.
    public static func walkHasBegun(_ session: FocusSessionState, at date: Date) -> Bool {
        let until: Date = min(date, session.end ?? date)
        return session.plannedSegments.contains { $0.kind == .walking && $0.start <= until }
    }

    /// The first-use lines show on a reading stretch, until focus has been taught.
    public static func showsLines(introduced: Bool, onReadingStretch: Bool) -> Bool {
        !introduced && onReadingStretch
    }
}
