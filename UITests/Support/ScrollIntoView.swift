import CoreGraphics
import XCTest

/// Scrolls the page under an element until the element lies within an area of the window, by slow drags of measured length
/// rather than swipes: a swipe flings the page by an amount the test does not control, so it can carry the element past the
/// area, or other elements off screen (Mac close-out of 23 October 2026: after the audit's pixel re-check swiped for a row in
/// the bottom strip, the rows measured after it came back as black shots).
@MainActor
enum ScrollIntoView {
    /// Drags until `element` lies within `area` (window coordinates; one taller than the area gets its top to the area's top),
    /// at most `maximumDrags` times; stops early when the element is there, gone, or no longer moves (a pinned footer's
    /// button, a screen that does not scroll). Each drag runs near the
    /// window's right edge, in the trailing gutter where no control sits, and ends with a short hold so the page does not
    /// coast on. One up starts at the area's foot; one down runs about the area's middle, where the page lies: begun at the area's top it
    /// was over a sheet's header, or above the sheet, and moved nothing (the Mac's round of 29 December 2026).
    static func reveal(_ element: XCUIElement, in app: XCUIApplication, area: CGRect) {
        let window: CGRect = app.frame
        let longest: CGFloat = max(area.height - 2 * margin, margin)
        for _ in 0..<maximumDrags {
            guard element.exists else { return }
            let frame: CGRect = element.frame
            let wanted: CGFloat
            if frame.height > longest {
                // Taller than the area: bring its top to the area's top.
                wanted = frame.minY - (area.minY + margin)
                guard abs(wanted) >= 1 else { return }
            } else if frame.maxY > area.maxY {
                wanted = frame.maxY - area.maxY + margin
            } else if frame.minY < area.minY {
                wanted = -(area.minY - frame.minY + margin)
            } else {
                return
            }
            let distance: CGFloat = max(-longest, min(longest, wanted))
            let x: CGFloat = window.maxX - gutterInset
            let startY: CGFloat = distance > 0 ? area.maxY - margin / 2 : area.midY + distance / 2
            let origin: XCUICoordinate = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
            let start: XCUICoordinate = origin.withOffset(CGVector(dx: x, dy: startY))
            let end: XCUICoordinate = origin.withOffset(CGVector(dx: x, dy: startY - distance))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
            AppLaunch.settle(0.5)
            if element.frame == frame { return }
        }
    }

    /// The most drags for one element.
    private static let maximumDrags = 8
    /// How far inside the area the element is brought (points), and how far from the area's edge a drag starts at the least.
    private static let margin: CGFloat = 16
    /// How far from the window's right edge the drags run (points): inside the trailing gutter.
    private static let gutterInset: CGFloat = 8
}
