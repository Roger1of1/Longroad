import Foundation
import SceneEngine
import VitalsCore

/// "How rested your body is": the one road of the Recovery page's card, which gets steeper from left to right, with today's person standing
/// where today stands on it (`docs/plans/2026-12-25-coast-and-pages.md`, 3.4). Points of a picture `width` by `height`, y from its top; the
/// four levels stand in the middle of its four quarters, over their words. The same numbers are baked into the coast's picture of it
/// (`tools/coast/bake.py`, `coast.json`, `scale`), so a dot or a person placed here stands on that road too.
///
/// It is the page's sentence drawn: the steeper the road, the more rest the body needs. It is no chart, and no reading but the level places
/// him. Pure.
public enum RecoveryScale {
    public static let width: Double = 298
    public static let height: Double = 104

    /// The levels from left to right.
    public static let tiers: [StatusTier] = [.go, .steady, .care, .recover]

    /// Where the road bends; straight between, and rounded over `rounding` points.
    static let bends: [(x: Double, y: Double)] = [(0, 62), (74, 76), (149, 76), (223, 58), (298, 18)]
    static let rounding: Int = 21

    /// How low the road is at `x`.
    public static func ground(at x: Double) -> Double {
        let reach: Int = rounding / 2
        let around: [Double] = (-reach...reach).map { step in straight(at: x + Double(step)) }
        return around.reduce(0, +) / Double(around.count)
    }

    /// Where the person of a day at `tier` stands.
    public static func stand(_ tier: StatusTier) -> (x: Double, y: Double) {
        let place: Int = tiers.firstIndex(of: tier) ?? 0
        let x: Double = (Double(place) + 0.5) * width / Double(tiers.count)
        return (x, ground(at: x))
    }

    /// How tall he stands there: the three of them as in the picture, the child a head shorter than the grown-up.
    public static func personHeight(_ level: FigureAgeLevel) -> Double {
        switch level {
        case .child: 27
        case .middle: 33
        case .old: 31
        }
    }

    /// The road without its rounding; level before its first point and after its last.
    private static func straight(at x: Double) -> Double {
        guard let first = bends.first, let last = bends.last, x > first.x else { return bends.first?.y ?? 0 }
        guard x < last.x, let next = bends.firstIndex(where: { x <= $0.x }), next > 0 else { return last.y }
        let from = bends[next - 1], to = bends[next]
        return from.y + (to.y - from.y) * (x - from.x) / (to.x - from.x)
    }

    /// The Recovery card's tile in Details: a square window on the same picture, as large as on the page, around where he stands.
    public enum Mark {
        public static let side: Double = 56
        public static let scale: Double = 1
        /// Where in the window he stands.
        public static let stand: (x: Double, y: Double) = (28, 41)
    }
}
