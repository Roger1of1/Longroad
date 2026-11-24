import Foundation

extension NotebookMotion.Opening {
    /// Whether the scene Home's picture blooms now (UI plan lane 3 part 2, 24 November 2026; docs/specs/notebook-motion.md, "The
    /// opening"): on the first day the page shows the sketch on paper, and the settlement's first painted picture arrives while
    /// the person looks at it. It then blooms as the opening's picture does, over the paper, the sketch fading under the wash.
    ///
    /// Only that direction and only in session: the picture painted nothing when last seen (`wasPainting` false; nil: nothing
    /// seen yet, so a page's first picture never blooms) and paints now; the app is active; the cold launch's own opening is
    /// over (`openingEndsAt`; nil: not begun, which is the opening's own business); and the app has been active for at least
    /// `longestWait`, the opening's patience for first data, so what was read on a return from the background is simply there.
    /// From a painted picture to a sketch nothing moves. The motion mode (still, Reduce Motion) is the caller's.
    public static func paintBlooms(
        wasPainting: Bool?, paints: Bool, isActive: Bool, openingEndsAt: Date?, activeSince: Date?, now: Date
    ) -> Bool {
        guard wasPainting == false, paints, isActive else { return false }
        guard let openingEndsAt, now >= openingEndsAt else { return false }
        guard let activeSince, now.timeIntervalSince(activeSince) >= longestWait else { return false }
        return true
    }
}
