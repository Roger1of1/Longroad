import Foundation
import VitalsCore

extension WeatherReadout {

    /// The forecast with the times its sentences give (D-UI-25, 25 December 2026): each change to the quarter hour (`ApproximateClock`),
    /// each later than the one before it. When energy rises or falls is an estimate, so every sentence says "about 2:45 PM", and two
    /// sentences on one screen give the same time. The drawings (the strip, the chart) and the time left until the next change keep the
    /// exact moments: they read the forecast itself.
    public func asSaid(at now: Date, calendar: Calendar) -> WeatherReadout {
        let strip: [Span] = Self.said(self.strip, from: now, calendar: calendar)
        guard case .until(let weather, let date) = title else {
            return WeatherReadout(
                current: current, title: title, remaining: remaining, next: next, strip: strip, stripEnd: stripEnd, forecastAt: forecastAt
            )
        }
        let first: Date = ApproximateClock.quarterHour(date, after: now, calendar: calendar)
        return WeatherReadout(
            current: current, title: .until(weather, first), remaining: remaining, next: Self.said(next, from: first, calendar: calendar),
            strip: strip, stripEnd: stripEnd, forecastAt: forecastAt
        )
    }

    /// The stretches from `start` on, one after another, each ending on a quarter hour after the one before.
    private static func said(_ spans: [Span], from start: Date, calendar: Calendar) -> [Span] {
        var last: Date = start
        return spans.map { span in
            let begins: Date = last
            guard let end = span.end else { return Span(weather: span.weather, start: begins, end: nil) }
            last = ApproximateClock.quarterHour(end, after: begins, calendar: calendar)
            return Span(weather: span.weather, start: begins, end: last)
        }
    }
}
