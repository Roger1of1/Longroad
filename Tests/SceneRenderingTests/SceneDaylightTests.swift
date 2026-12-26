import Foundation
import Testing
@testable import SceneRendering

/// The picture's light by the local time of day (UI decision D-UI-17, 9 November 2026). Foundation only: this file also runs on
/// Linux (`tools/linux-check/Package.swift.linux` builds `SceneDaylight` and its constants alone).
@Suite("The picture's light through the day")
struct SceneDaylightTests {

    /// A fixed +8 h calendar and 2026-03-01T00:00+08:00, as the widget tests use.
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3_600) ?? .current
        return calendar
    }()
    private static let day0 = Date(timeIntervalSince1970: 1_772_294_400)

    private static func at(day: Int = 0, hour: Double) -> Date {
        day0.addingTimeInterval(Double(day) * 86_400 + hour * 3_600)
    }

    private static func light(_ hour: Double) -> SceneDaylight {
        SceneDaylight(minuteOfDay: hour * 60)
    }

    @Test("Daytime is the painting as painted; night is the night painting with the moon; every daytime minute is the same light")
    func dayAndNight() {
        for hour in stride(from: 7.5, through: 16.5, by: 0.25) {
            #expect(Self.light(hour) == .day, "\(hour)")
        }
        let night = Self.light(22)
        #expect(night.night == 1 && night.glow == 0 && night.sun == 0 && night.moon == 1)
        #expect(night.inkShare == 1)
        for hour in [19.75, 21, 23.5, 0, 2, 4.5] {
            #expect(Self.light(hour) == night, "\(hour)")
        }
        #expect(SceneDaylight.day.inkShare == 0)
    }

    /// From 26 December 2026, and only then, Home has the pictures of the light to come decoded (`SceneCoast.pictures`). Until then it did all
    /// through the twilights, an hour and more before they were needed and half an hour after.
    @Test("The light changes soon in the last five minutes before the night falls or lifts, and at no other minute of the day")
    func changesSoon() {
        let soon: [Int] = (0..<1_440).filter { SceneDaylight(minuteOfDay: Double($0)).changesSoon }
        #expect(soon == Array(295...300) + Array(1_075...1_080))
        #expect([295, 1_075].allSatisfy { SceneDaylight(minuteOfDay: $0 + 5.1).changesSoon == false }, "then both show")
    }

    @Test("The three times Roger's screenshots show: 09:00 day, 18:00 sunset (no night yet, full glow, the sun), 22:00 night")
    func screenshotTimes() {
        #expect(Self.light(9) == .day)
        let sunset = Self.light(18)
        #expect(sunset.night == 0 && sunset.glow == 1 && sunset.sun == 1 && sunset.moon == 0 && !sunset.isDawn)
        #expect(Self.light(22).night == 1)
    }

    @Test("The sun and the moon never share the sky, and the dawn's glow is paler than the dusk's")
    func sunAndMoon() {
        var minute: Double = 0
        var dawnPeak: Double = 0
        var duskPeak: Double = 0
        while minute < 1_440 {
            let light = SceneDaylight(minuteOfDay: minute)
            #expect(light.sun == 0 || light.moon == 0, "\(minute)")
            if light.glow > 0 { #expect(light.isDawn == (minute < 720), "\(minute)") }
            if minute < 720 { dawnPeak = max(dawnPeak, light.glow) } else { duskPeak = max(duskPeak, light.glow) }
            minute += 1
        }
        #expect(abs(dawnPeak - SceneRenderingConstants.Daylight.dawnGlowPeak) < 0.01)
        #expect(abs(duskPeak - 1) < 0.01)
    }

    /// The fastest are the lines (`inkShare`, eased over the middle of the night's ramp: 6.25 % a minute at most) and the sun
    /// and moon (45-minute ramps: 3.3 %).
    @Test("No step: from one minute to the next every share moves by at most 7 %, around the whole clock")
    func gentle() {
        var previous = SceneDaylight(minuteOfDay: 0)
        for minute in 1...1_440 {
            let light = SceneDaylight(minuteOfDay: Double(minute))
            for (a, b) in [(light.night, previous.night), (light.glow, previous.glow), (light.sun, previous.sun),
                           (light.moon, previous.moon), (light.inkShare, previous.inkShare)] {
                #expect(abs(a - b) <= 0.07, "\(minute)")
            }
            previous = light
        }
        #expect(SceneDaylight(minuteOfDay: 1_440) == SceneDaylight(minuteOfDay: 0), "the day wraps")
        #expect(SceneDaylight(minuteOfDay: -60) == SceneDaylight(minuteOfDay: 1_380))
    }

    @Test("The night falls from the top down: the zenith darkens first, the horizon last")
    func nightFallsFromTheTop() {
        #expect(SceneDaylight.day.nightStops.allSatisfy { $0.opacity == 0 })
        #expect(Self.light(22).nightStops.allSatisfy { $0.opacity == 1 })
        let dusk = Self.light(18.75)
        let stops = dusk.nightStops
        #expect(stops.first?.location == 0 && stops.last?.location == 1)
        #expect(zip(stops, stops.dropFirst()).allSatisfy { $0.location <= $1.location && $0.opacity >= $1.opacity })
        #expect((stops.first?.opacity ?? 0) > 0.9, "the zenith is nearly night")
        #expect((stops.last?.opacity ?? 1) < 0.1, "the horizon keeps the day's warmth")
    }

    @Test("With a softer edge the night comes over the whole height at once, the top a little ahead; the day and the night are the same")
    func nightFallsSoftly() {
        #expect(SceneDaylight.day.nightStops(band: 1.5).allSatisfy { $0.opacity == 0 })
        #expect(Self.light(22).nightStops(band: 1.5).allSatisfy { $0.opacity == 1 })
        // Half of the night: from 0.83 at the top to 0.17 at the foot.
        let stops = Self.light(18.75).nightStops(band: 1.5)
        #expect(stops.first?.location == 0 && stops.last?.location == 1)
        #expect(abs((stops.first?.opacity ?? 0) - 1.25 / 1.5) < 1e-9 && abs((stops.last?.opacity ?? 0) - 0.25 / 1.5) < 1e-9)
    }

    @Test("A cloud's share of the night is the sky's at its height: none while its sky is light, all of it once it is dark, the stops' in between")
    func nightAtAHeight() {
        for hour in stride(from: 16.0, through: 31, by: 0.25) {
            let light = Self.light(hour)
            for band in [SceneRenderingConstants.Daylight.nightBand, 1.5] {
                let stops = light.nightStops(band: band)
                for stop in stops { #expect(abs(light.night(at: stop.location, band: band) - stop.opacity) < 1e-9, "\(hour)") }
                for (a, b) in zip(stops, stops.dropFirst()) {
                    // The gradient draws a straight line from one stop to the next.
                    let middle = light.night(at: (a.location + b.location) / 2, band: band)
                    #expect(abs(middle - (a.opacity + b.opacity) / 2) < 1e-9, "\(hour), \(a.location) to \(b.location)")
                }
                #expect(light.night(at: 1.4, band: band) == light.night(at: 1, band: band), "flat under the horizon")
            }
        }
        // Half of the night by the clock: high in the classic picture the sky is dark, at the height of the coast's piece it is light yet.
        let dusk = Self.light(18.75)
        #expect(dusk.night > 0.4 && dusk.night < 0.6)
        #expect(dusk.night(at: 0.2, band: SceneRenderingConstants.Daylight.nightBand) > 0.9)
        #expect(dusk.night(at: 0.75, band: SceneRenderingConstants.Daylight.nightBand) < 0.1)
    }

    @Test("The light at a date reads the calendar's local clock")
    func localClock() {
        #expect(SceneDaylight(at: Self.at(hour: 9), calendar: Self.calendar) == .day)
        #expect(SceneDaylight(at: Self.at(hour: 22), calendar: Self.calendar) == Self.light(22))
        #expect(SceneDaylight(at: Self.at(hour: 18.5), calendar: Self.calendar) == Self.light(18.5))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        // 22:00 at +8 h is 14:00 UTC: day in London's winter.
        #expect(SceneDaylight(at: Self.at(hour: 22), calendar: utc) == .day)
    }

    @Test("Widgets redraw on the twilights' half hours only: 7 in the evening, 6 in the morning, none by day or by night")
    func moments() {
        let evening = SceneDaylight.moments(after: Self.at(hour: 10), before: Self.at(day: 1, hour: 4), calendar: Self.calendar)
        #expect(evening == stride(from: 17.0, through: 20.0, by: 0.5).map { Self.at(hour: $0) })
        let morning = SceneDaylight.moments(after: Self.at(day: 1, hour: 4), before: Self.at(day: 1, hour: 12), calendar: Self.calendar)
        #expect(morning == stride(from: 5.0, through: 7.5, by: 0.5).map { Self.at(day: 1, hour: $0) })
        #expect(SceneDaylight.moments(after: Self.at(hour: 8), before: Self.at(hour: 16.5), calendar: Self.calendar).isEmpty)
        #expect(SceneDaylight.moments(after: Self.at(hour: 20), before: Self.at(day: 1, hour: 4), calendar: Self.calendar).isEmpty)
        #expect(SceneDaylight.moments(after: Self.at(hour: 18), before: Self.at(hour: 18), calendar: Self.calendar).isEmpty)
        // Both ends excluded.
        let inside = SceneDaylight.moments(after: Self.at(hour: 17.5), before: Self.at(hour: 19), calendar: Self.calendar)
        #expect(inside == [18, 18.5].map { Self.at(hour: $0) })
        // Each moment's light differs from the half hour before; two days hold two evenings and a morning.
        let twoDays = SceneDaylight.moments(after: Self.at(hour: 0), before: Self.at(day: 2, hour: 0), calendar: Self.calendar)
        #expect(twoDays.count == 2 * (7 + 6))
    }
}
