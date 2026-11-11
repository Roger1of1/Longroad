import Foundation
import SceneEngine
import VitalsCore

/// Home's summary line under the verdict (D-UI-14: Home shows little, and the readouts with their numbers are one tap deeper,
/// under "Notes"): the slope, the sky and today's road in plain words, "Gentle slope · Clear · 62% of today's road" (Chinese
/// "缓坡 · 晴 · 今天的路走了 62%"). Pure; the app turns each part into catalog words (`scene.summary.*`).
///
/// - Since the daily age's phase 2 (11 November 2026) the line leads with today's age in words ("A child's day · Gentle slope ·
///   Clear · 62% of today's road"), while the "Today's age" readout has a level and Notes lists it (not while body age is off).
/// - Each part comes from the readout it sums up, so the line never says more than Notes does: the slope while the slope readout
///   has a reading (its `SlopeTier`, the slope the picture draws), the sky while the weather readout has a forecast (the weather
///   now), today's road while it has a reading (its percent). A readout that waits leaves its part out; with all three waiting
///   the line is empty and Home does not draw it. A readout whose entry Notes does not list at the moment (a focus session
///   lists fewer, `HomeLayout.entries`) leaves its part out too.
/// - Empty until Home's readouts have been read once (`isLoaded`), while the entitlement is pending and when the app is locked:
///   until then every readout would say "Not yet" (R-P6-23), and a locked Home shows no readouts at all (R-P5-B6).
public struct HomeSummary: Sendable, Equatable {

    /// One part of the line, in the order Home prints them.
    public enum Part: Sendable, Equatable {
        /// Today's age, first (the daily age's phase 2, 11 November 2026): "A child's day", "A grown-up's day", "An old-timer's day".
        case age(FigureAgeLevel)
        /// The slope ("Gentle slope").
        case slope(SlopeTier)
        /// The sky now ("Clear").
        case sky(Weather)
        /// How far along today's road the figure is ("62% of today's road"), 0…100.
        case road(percent: Int)
    }

    public let parts: [Part]

    public init(parts: [Part]) {
        self.parts = parts
    }

    /// No line.
    public static let empty = HomeSummary(parts: [])

    public var isEmpty: Bool { parts.isEmpty }

    /// The line for Home's readouts now. `access` is Home's (`HomeLayout.Access`); `isLoaded` is `HomeReadoutsModel.isLoaded`;
    /// `entries` are the entries Notes lists now (`HomeLayout.Layout.entries`).
    public static func make(
        access: HomeLayout.Access, isLoaded: Bool, slope: SlopeReadout.State, weather: WeatherReadout.State, road: RoadReadout.State,
        entries: [HomeLayout.Entry] = HomeLayout.Entry.allCases, figureAge: FigureAgeReadout.State = .waiting
    ) -> HomeSummary {
        guard access == .open, isLoaded else { return .empty }
        var parts: [Part] = []
        if entries.contains(.figureAge), case .reading(let readout) = figureAge {
            parts.append(.age(readout.level))
        }
        if entries.contains(.slope), case .reading(let readout) = slope {
            parts.append(.slope(readout.slope))
        }
        if entries.contains(.weather), case .forecast(let readout) = weather {
            parts.append(.sky(readout.current))
        }
        if entries.contains(.road), case .reading(let readout) = road {
            parts.append(.road(percent: readout.percent))
        }
        return HomeSummary(parts: parts)
    }
}
