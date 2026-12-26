import Foundation

/// The light the picture is painted in at a local time of day (UI decision D-UI-17, Roger, 9 November 2026: "按真实时间，现在这个
/// 完全没有体验感，我想看看真实用起来的感觉"). In both appearances a painted picture shows the real time of day: the day's painting
/// in the daytime, a dusk and a night as it gets dark; the appearance only colours the page and the cards around it.
///
/// Five shares, each from fixed civil hours on the local clock (`SceneRenderingConstants.Daylight`; the app knows no location):
/// - `night`: how much of the night painting shows (the art's `-dark` files, what the dark appearance drew before), 0 by day.
/// - `glow`: the twilight's warmth over the sky and the hill, 0 outside the twilights; `isDawn` says which twilight (a dawn is
///   paler and pinker than a dusk).
/// - `sun`, `moon`: how visible each is; never both at once.
///
/// Two moments with the same light are equal whatever their clock time, so every daytime minute is `SceneDaylight.day`: a
/// picture that is redrawn each minute changes nothing by day. Pure; the renderers read it, the widget planner places its
/// timeline entries by it. Where no clock is given (previews, the onboarding example) the picture is drawn at `.day`.
public struct SceneDaylight: Sendable, Equatable, Hashable {
    public let night: Double
    public let glow: Double
    /// Whether the glow is the morning's (only while `glow` is above 0; false otherwise, so equal lights compare equal).
    public let isDawn: Bool
    public let sun: Double
    public let moon: Double

    private init(night: Double, glow: Double, isDawn: Bool, sun: Double, moon: Double) {
        self.night = night
        self.glow = glow
        self.isDawn = isDawn
        self.sun = sun
        self.moon = moon
    }

    /// The day: the painting as it is, no night, no glow, the sun and no moon.
    public static let day = SceneDaylight(night: 0, glow: 0, isDawn: false, sun: 1, moon: 0)

    /// The light at `minuteOfDay` minutes after local midnight (wrapped into one day).
    public init(minuteOfDay: Double) {
        typealias Hours = SceneRenderingConstants.Daylight
        let day: Double = 1_440
        let raw: Double = minuteOfDay.isFinite ? minuteOfDay.truncatingRemainder(dividingBy: day) : 720
        let minute: Double = raw < 0 ? raw + day : raw
        let night: Double = 1 - Self.ramp(minute, Hours.nightEnds) + Self.ramp(minute, Hours.nightBegins)
        let dawn: Double = Hours.dawnGlowPeak * Self.ramp(minute, Hours.dawnGlowRises)
            * (1 - Self.ramp(minute, Hours.dawnGlowFades))
        let dusk: Double = Self.ramp(minute, Hours.duskGlowRises) * (1 - Self.ramp(minute, Hours.duskGlowFades))
        let glow: Double = dawn + dusk
        self.init(
            night: night,
            glow: glow,
            isDawn: glow > 0 && minute < day / 2,
            sun: Self.ramp(minute, Hours.sunRises) * (1 - Self.ramp(minute, Hours.sunSets)),
            moon: 1 - Self.ramp(minute, Hours.moonSets) + Self.ramp(minute, Hours.moonRises)
        )
    }

    /// The light at `date` on `calendar`'s local clock (the device's for the app and the widget).
    public init(at date: Date, calendar: Calendar) {
        let parts: DateComponents = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: date)
        let seconds: Double = Double(parts.second ?? 0) + Double(parts.nanosecond ?? 0) / 1e9
        self.init(minuteOfDay: Double(parts.hour ?? 12) * 60 + Double(parts.minute ?? 0) + seconds / 60)
    }

    /// How long before the night begins to fall, or to lift, the pictures of the light to come are got ready (minutes).
    static let notice: Double = 5

    /// Whether the night begins to fall or to lift within `notice`. Told by the shares, as everything here is: the evening's glow is all but
    /// full, or the moon has begun to set and the dawn has not come.
    var changesSoon: Bool {
        typealias Hours = SceneRenderingConstants.Daylight
        if night == 0 {
            return !isDawn && glow >= Self.ramp(Hours.nightBegins.lowerBound - Self.notice, Hours.duskGlowRises)
        }
        return night == 1 && glow == 0 && moon <= 1 - Self.ramp(Hours.nightEnds.lowerBound - Self.notice, Hours.moonSets)
    }

    /// The share of the night's colours in the lines (`SceneRenderingConstants.Daylight.inkShare`): 0 by day, 1 by night, eased
    /// across the middle of the twilight.
    public var inkShare: Double {
        Self.ramp(night, SceneRenderingConstants.Daylight.inkShare)
    }

    /// Whether a picture that cannot let the night fall is painted with the night's art (the drawn widget's light one,
    /// `SceneDrawnLightView`): from the middle of dusk to the middle of dawn.
    public var paintsNight: Bool { night >= 0.5 }

    /// The night painting's opacity from the top of the sky to the horizon, as gradient stops (location 0 the picture's top, 1
    /// the horizon; flat from the last stop down): a ramp `nightBand` wide whose lower end moves from the top to the horizon and
    /// past it as `night` grows, so the zenith darkens first. At `night` 0 every stop is 0, at 1 every stop is 1.
    public var nightStops: [(location: Double, opacity: Double)] {
        nightStops(band: SceneRenderingConstants.Daylight.nightBand)
    }

    /// `nightStops` with a softer or a harder edge: a ramp `band` wide.
    func nightStops(band: Double) -> [(location: Double, opacity: Double)] {
        let reach: Double = night * (1 + band)
        let corners: Set<Double> = [0, 1, min(max(reach - band, 0), 1), min(max(reach, 0), 1)]
        return corners.sorted().map { (location: $0, opacity: night(at: $0, band: band)) }
    }

    /// How much of the night's painting shows at `location` (0 the picture's top, 1 the horizon and everything under it), with an edge
    /// `band` wide: a cloud is lit by it as the sky it stands in is.
    func night(at location: Double, band: Double) -> Double {
        let reach: Double = night * (1 + band)
        return min(max((reach - min(max(location, 0), 1)) / band, 0), 1)
    }

    /// The moments in `(start, end)` (both excluded) at which a widget should draw again for the light: the local half hours
    /// (`widgetStepMinutes`) whose light differs from the half hour before, ascending. Empty when the range holds no twilight.
    public static func moments(after start: Date, before end: Date, calendar: Calendar) -> [Date] {
        guard end > start else { return [] }
        let step: Int = SceneRenderingConstants.Daylight.widgetStepMinutes
        var moments: [Date] = []
        var day: Date = calendar.startOfDay(for: start)
        while day < end {
            for slot in 0..<(1_440 / step) {
                let minute: Int = slot * step
                guard let time = calendar.date(byAdding: .minute, value: minute, to: day), time > start else { continue }
                guard time < end else { return moments }
                let now = SceneDaylight(at: time, calendar: calendar)
                let before = SceneDaylight(at: time.addingTimeInterval(-Double(step) * 60), calendar: calendar)
                if now != before { moments.append(time) }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day), next > day else { break }
            day = next
        }
        return moments
    }

    /// 0 before `range`, 1 after it, eased (smoothstep) across it.
    static func ramp(_ value: Double, _ range: ClosedRange<Double>) -> Double {
        guard range.upperBound > range.lowerBound else { return value >= range.upperBound ? 1 : 0 }
        let x: Double = min(max((value - range.lowerBound) / (range.upperBound - range.lowerBound), 0), 1)
        return x * x * (3 - 2 * x)
    }
}
