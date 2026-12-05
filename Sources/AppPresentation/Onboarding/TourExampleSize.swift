import Foundation

/// The tour's example picture's height (UI plan lane 3, U-10; mock `docs/specs/ui-mocks/first-day/`): the page is one screen,
/// with the title, both rows and Continue on it without scrolling, on the 402 x 874 phone and on the 375 x 667 one. The picture
/// is the part that gives way: its natural height is its width at 386 : 204 (the medium composition's frame), and it takes no
/// more than the page leaves it. When the page cannot leave it `minimumHeight`, the lead gives way first (the picture and the
/// rows say what it says); when even that is not enough (the largest text sizes), the picture keeps its least height and the page
/// scrolls, as every onboarding page does. Pure, tested on Linux too.
public enum TourExampleSize {

    /// The picture's width over its height at its natural size.
    public static let aspect: Double = 386.0 / 204.0
    /// The least height the picture is drawn at: the sun and the slope still read (it was set for their two notes too, which left
    /// the example on 1 December 2026, D-UI-23).
    public static let minimumHeight: Double = 112

    public struct Layout: Sendable, Equatable {
        public let height: Double
        public let showsLead: Bool

        public init(height: Double, showsLead: Bool) {
            self.height = height
            self.showsLead = showsLead
        }
    }

    /// `width`: the picture's width; `visible`: the page's visible height (its scroll view's; 0 while not yet measured);
    /// `rest`: everything else in that height with the lead shown (0 while not yet measured); `lead`: the lead's height with its
    /// spacing.
    public static func layout(width: Double, visible: Double, rest: Double, lead: Double) -> Layout {
        let natural: Double = max(width, 0) / aspect
        guard visible > 0, rest > 0 else { return Layout(height: natural, showsLead: true) }
        let room: Double = visible - rest
        if room >= min(natural, minimumHeight) {
            return Layout(height: min(natural, room), showsLead: true)
        }
        let withoutLead: Double = room + max(lead, 0)
        if withoutLead >= min(natural, minimumHeight) {
            return Layout(height: min(natural, withoutLead), showsLead: false)
        }
        return Layout(height: min(natural, minimumHeight), showsLead: true)
    }
}
