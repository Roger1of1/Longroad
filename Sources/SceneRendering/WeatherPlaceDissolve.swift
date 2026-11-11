import Foundation

/// How the sky's piece changes sides (picture 2, 10 November 2026): the sun, the moon, the cloud and the rain keep to the half
/// of the sky the figure is not in (`PlaceholderLayout.weatherPlace(figureAt:)`), so when the figure's position crosses the
/// middle of the road the piece has to move to the other half. It never jumps: the old place fades out while the new one fades
/// in, a soft watercolor cross-dissolve of `duration` seconds, eased.
///
/// The state is `blend`, a number from 1 (the weather place, the right) to −1 (its mirror image, the left): the figure's light
/// (`FigureGroundShadow.Light.side`) takes it as it is, so the pool under the figure turns away from the piece as softly as the
/// piece fades. The piece itself is drawn at each place with the share of paint `share(at:)` (right) and `1 - share` (left).
///
/// Pure arithmetic on dates, so it is checked off the Mac (`WeatherPlaceDissolveTests`). The SwiftUI side
/// (`WeatherPlaceClock`) draws frames only while `isMoving(at:)`, at the picture's own frame rate, and never otherwise.
struct WeatherPlaceDissolve: Sendable, Equatable {
    /// A whole change of sides takes this long (s). A change that turns back part-way takes the share of it still to travel.
    /// Ruling value for picture 2 (the brief asked for 1.2–2 s): long enough to read as the light changing, short enough to be
    /// over before the eye follows it.
    static let duration: TimeInterval = 1.6

    /// The side the piece is going to (1 or −1).
    private(set) var target: Double
    /// The blend when the change began.
    private var from: Double
    /// When it began; nil when the piece has always been at `target`.
    private var start: Date?
    /// How long this change takes.
    private var length: TimeInterval

    /// A piece at rest on `side` (any value below 0 is the mirror image).
    init(side: Double) {
        let settled: Double = side < 0 ? -1 : 1
        target = settled
        from = settled
        start = nil
        length = 0
    }

    /// The eased share of a change: 0 to 1, with no speed at either end.
    static func ease(_ t: Double) -> Double {
        guard t.isFinite else { return 1 }
        let x: Double = min(max(t, 0), 1)
        return x * x * x * (x * (6 * x - 15) + 10)
    }

    /// When the change ends (nil at rest).
    var end: Date? { start.map { $0.addingTimeInterval(length) } }

    /// The blend at `date`: from the old side to `target`, eased.
    func blend(at date: Date) -> Double {
        guard let start, let end, date < end else { return target }
        return from + (target - from) * Self.ease(date.timeIntervalSince(start) / length)
    }

    /// The share of the piece's paint at the weather place (the right) at `date`, 0...1; the mirror image has the rest.
    func share(at date: Date) -> Double { (blend(at: date) + 1) / 2 }

    /// Whether the piece is between sides at `date`.
    func isMoving(at date: Date) -> Bool {
        guard let end else { return false }
        return date < end
    }

    /// The piece's side is now `side`, as of `date`. The same side changes nothing. A change while another is under way turns
    /// from where the piece is, so it never jumps back either. `animated: false` (a widget, Reduce Motion, a still) just moves it.
    mutating func retarget(to side: Double, at date: Date, animated: Bool) {
        let side: Double = side < 0 ? -1 : 1
        guard side != target else { return }
        let now: Double = blend(at: date)
        target = side
        guard animated else {
            from = side
            start = nil
            length = 0
            return
        }
        from = now
        start = date
        length = Self.duration * abs(side - now) / 2
    }

    /// The dates the clock draws a frame at while the change runs, from `date` on: one every `interval` seconds at most from
    /// where the change began, and the end itself last, so the last frame is exactly the place at rest. Empty at rest. A rate of
    /// 30 frames a second is the most the picture is ever drawn at (`SceneEnergy`), 15 under Low Power Mode or heat.
    func frames(from date: Date, interval: TimeInterval) -> [Date] {
        guard let start, let end, date < end, interval > 0, interval.isFinite else { return [] }
        let first: Int = max(Int((date.timeIntervalSince(start) / interval).rounded(.up)), 0)
        var dates: [Date] = []
        var index: Int = first
        while true {
            let frame = start.addingTimeInterval(Double(index) * interval)
            guard frame < end else { break }
            dates.append(frame)
            index += 1
        }
        dates.append(end)
        return dates
    }
}
