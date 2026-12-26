import Foundation
import SceneEngine
import VitalsCore

/// The page behind the sky (`docs/plans/2026-12-25-coast-and-pages.md`, 4.2, Energy). Pure.
public enum EnergyPage {

    /// `sky`: the forecast as the picture has it, its exact moments; every time said here is `WeatherReadout.asSaid`'s. `spirit`: where the
    /// person's own answer is kept, the only reading there is on a morning without a forecast. `call`: what the day asks for.
    ///
    /// With a forecast nothing stands under the headline: when the energy turns is in the header (`stretches`) and in the box, and a third
    /// time was one too many for the first people who read the page (25 December 2026). Only where the person has said something else than the
    /// sky shows (`ownWord`) does the page say theirs, and which of the two the sky is.
    public static func answer(
        sky: WeatherReadout.State, spirit: SpiritReadout.State, call: DayCall, at now: Date, calendar: Calendar
    ) -> PageAnswer {
        guard case .forecast(let forecast) = sky else { return withoutForecast(spirit, call: call).yielding(to: call) }
        if let own = ownWord(sky: sky, spirit: spirit) {
            return answered(own, under: EnergyWord(forecast.current), call: call).yielding(to: call)
        }
        let said: WeatherReadout = forecast.asSaid(at: now, calendar: calendar)
        let energy = EnergyWord(said.current)
        let next: Next? = switch said.title {
        case .restOfDay: nil
        case .until(_, let end): said.next.first.map { Next(energy: EnergyWord($0.weather), at: end) }
        }
        return PageAnswer(headline: headline(energy), advice: advice(energy, next: next, call: call)).yielding(to: call)
    }

    public static func headline(_ energy: EnergyWord) -> CatalogLine {
        switch energy {
        case .high: CatalogLine("detail.energy.answer.high")
        case .medium: CatalogLine("detail.energy.answer.medium")
        case .low: CatalogLine("detail.energy.answer.low")
        }
    }

    /// The person's own answer, while it counts and says another word than the forecast. They know best: the page and its card say theirs, and
    /// call the sky a guess. Nil: the forecast speaks, or there is none.
    public static func ownWord(sky: WeatherReadout.State, spirit: SpiritReadout.State) -> SpiritReadout? {
        guard case .forecast(let forecast) = sky, case .reading(let own) = spirit, case .reported(_, _?) = own.source,
              EnergyWord(own.band) != EnergyWord(forecast.current) else { return nil }
        return own
    }

    /// The page by the person's own answer, `sky` the word of a forecast that says something else. When the forecast turns has no place in the
    /// box then: it is not their energy's turn.
    private static func answered(_ own: SpiritReadout, under sky: EnergyWord?, call: DayCall) -> PageAnswer {
        let energy = EnergyWord(own.band)
        return PageAnswer(headline: headline(energy), line: line(own, under: sky), advice: advice(energy, next: nil, call: call))
    }

    private static func line(_ own: SpiritReadout, under sky: EnergyWord?) -> CatalogLine {
        guard case .reported(_, let observedAt?) = own.source else { return CatalogLine("detail.energy.lead.estimated") }
        // On a day of strain "medium" is not what they said, but what a very low recovery leaves of it.
        if own.heldBack { return CatalogLine("detail.energy.lead.heldBack") }
        let key: String = switch sky {
        case nil: "detail.energy.line.said \(CatalogLine.text)"
        case .high: "detail.energy.line.said.high \(CatalogLine.text)"
        case .medium: "detail.energy.line.said.medium \(CatalogLine.text)"
        case .low: "detail.energy.line.said.low \(CatalogLine.text)"
        }
        return CatalogLine(key, .time(observedAt))
    }

    /// No forecast this morning: what the person said, while it counts, or what is missing and how to fill it in.
    private static func withoutForecast(_ spirit: SpiritReadout.State, call: DayCall) -> PageAnswer {
        switch spirit {
        case .reading(let reading):
            return answered(reading, under: nil, call: call)
        case .unknown(let lastAnswerAt?):
            return unknown(CatalogLine("detail.energy.lead.expired \(CatalogLine.text)", .time(lastAnswerAt)))
        case .unknown(nil), .waiting:
            return unknown(CatalogLine("detail.energy.lead.unknown"))
        }
    }

    private static func unknown(_ line: CatalogLine) -> PageAnswer {
        PageAnswer(headline: CatalogLine("detail.energy.answer.unknown"), line: line, advice: CatalogLine("detail.energy.do.answer"))
    }

    /// There is nothing to go by but the person's own answer, and the line asks for it: then "How do you feel?" itself stands under the box.
    public static func asksForAnswer(sky: WeatherReadout.State, spirit: SpiritReadout.State) -> Bool {
        switch (sky, spirit) {
        case (.forecast, _), (_, .reading): false
        case (.waiting, .unknown), (.waiting, .waiting): true
        }
    }

    // MARK: What to do with it

    /// What the energy turns to, and when.
    private struct Next {
        let energy: EnergyWord
        let at: Date
    }

    /// The day's hardest thing goes where the energy is: before it falls, or after it rises. Low energy keeps its own advice, unless it
    /// turns high later. On an easy day the hardest thing is none of today's business: only what matters is placed.
    private static func advice(_ energy: EnergyWord, next: Next?, call: DayCall) -> CatalogLine {
        if let bedtime = call.bedSentence { return bedtime }
        if case .easy = call { return easy(energy, next: next) }
        switch (energy, next?.energy) {
        case (.high, nil), (.high, .high): return CatalogLine("detail.energy.do.high")
        case (.high, _): return timed("detail.energy.do.high.until \(CatalogLine.text)", next)
        case (.medium, .high), (.low, .high): return timed("detail.energy.do.rises \(CatalogLine.text)", next)
        case (.medium, .low): return timed("detail.energy.do.falls \(CatalogLine.text)", next)
        case (.medium, _): return CatalogLine("detail.energy.do.medium")
        case (.low, nil), (.low, .low): return CatalogLine("detail.energy.do.low")
        case (.low, .medium): return timed("detail.energy.do.low.until \(CatalogLine.text)", next)
        }
    }

    private static func easy(_ energy: EnergyWord, next: Next?) -> CatalogLine {
        switch (energy, next?.energy) {
        case (.medium, .high), (.low, .high): timed("detail.energy.easy.after \(CatalogLine.text)", next)
        case (.low, .medium): timed("detail.energy.do.low.until \(CatalogLine.text)", next)
        case (.low, _): CatalogLine("detail.energy.do.low")
        case (.high, .medium), (.high, .low), (.medium, .low): timed("detail.energy.easy.before \(CatalogLine.text)", next)
        case (.high, _), (.medium, _): CatalogLine("detail.energy.easy")
        }
    }

    private static func timed(_ key: String, _ next: Next?) -> CatalogLine {
        CatalogLine(key, .time(next?.at ?? .distantPast))
    }

    // MARK: What it is

    /// The sentence under the box: that it is a forecast, and the two things every reader can check it against, how long they slept and when
    /// they woke, each only where it is known. Without a forecast it says what is missing, and nothing where the line above has said it; under
    /// the person's own word the line has said what the forecast is.
    public static func whatItIs(
        sky: WeatherReadout.State, spirit: SpiritReadout.State, slept: DurationParts?, awakeSince: Date?
    ) -> CatalogLine? {
        guard case .forecast = sky else {
            guard case .reading = spirit else { return nil }
            return CatalogLine("detail.energy.is.missing")
        }
        guard ownWord(sky: sky, spirit: spirit) == nil else { return nil }
        switch (slept, awakeSince) {
        case (let slept?, let woke?):
            return CatalogLine("detail.energy.is.both \(CatalogLine.text) \(CatalogLine.text)", .length(slept), .time(woke))
        case (let slept?, nil): return CatalogLine("detail.energy.is.slept \(CatalogLine.text)", .length(slept))
        case (nil, let woke?): return CatalogLine("detail.energy.is.awake \(CatalogLine.text)", .time(woke))
        case (nil, nil): return CatalogLine("detail.energy.is")
        }
    }

    // MARK: The header

    /// One stretch of the rest of the day in the header, in its own light.
    public struct Stretch: Sendable, Equatable {
        public let weather: Weather
        /// When it begins, as every sentence says it; nil: now.
        public let from: Date?

        public init(weather: Weather, from: Date?) {
            self.weather = weather
            self.from = from
        }

        public var energy: EnergyWord { EnergyWord(weather) }
    }

    /// What stands under the word on its card in Details: what comes next ("Low from about 5:00 PM"), or that the rest of the day stays as it
    /// is; where the word is the person's own, without a forecast or against it (`ownWord`), when they said so, or that a day of strain holds
    /// it back. Nil where neither is known.
    public static func cardLine(sky: WeatherReadout.State, spirit: SpiritReadout.State, at now: Date, calendar: Calendar) -> CatalogLine? {
        let day: [Stretch] = stretches(sky, at: now, calendar: calendar)
        guard !day.isEmpty, ownWord(sky: sky, spirit: spirit) == nil else {
            guard case .reading(let own) = spirit, case .reported(_, let observedAt?) = own.source else { return nil }
            return own.heldBack ? CatalogLine("home.energy.heldBack") : CatalogLine("detail.energy.line.said \(CatalogLine.text)", .time(observedAt))
        }
        guard day.count > 1, let from = day[1].from else { return CatalogLine("home.energy.restOfDay") }
        return switch day[1].energy {
        case .high: CatalogLine("home.energy.next.high \(CatalogLine.text)", .time(from))
        case .medium: CatalogLine("home.energy.next.medium \(CatalogLine.text)", .time(from))
        case .low: CatalogLine("home.energy.next.low \(CatalogLine.text)", .time(from))
        }
    }

    /// Now and the next two changes; empty without a forecast.
    public static func stretches(_ sky: WeatherReadout.State, at now: Date, calendar: Calendar) -> [Stretch] {
        guard case .forecast(let forecast) = sky else { return [] }
        let said: WeatherReadout = forecast.asSaid(at: now, calendar: calendar)
        return [Stretch(weather: said.current, from: nil)] + said.next.map { Stretch(weather: $0.weather, from: $0.start) }
    }
}
