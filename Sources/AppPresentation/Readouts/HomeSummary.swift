import Foundation
import SceneEngine
import VitalsCore

/// The classic Home's summary line under the day's sentence (D-UI-14: that Home shows little, and the readouts with their numbers are
/// one tap deeper, under "Notes"): the person, the week's recovery, the energy now and today's steps, "Your usual self today · Normal
/// recovery · High energy · 6,240 steps". Pure; the app turns each part into words (`HomeSummaryLine`).
///
/// - Each part comes from the readout it sums up, so the line never says more than Notes does: a readout that waits leaves its part
///   out, and so does one whose entry Notes does not list at the moment (a focus session lists fewer, `HomeLayout.entries`; the
///   person is not listed while body age is off). With all of them waiting the line is empty and Home does not draw it.
/// - Empty until Home's readouts have been read once (`isLoaded`), while the entitlement is pending and when the app is locked:
///   until then every readout would say "Not yet" (R-P6-23), and a locked Home shows no readouts at all (R-P5-B6).
/// - Until 25 December 2026 the line named the picture's parts ("Flat · Clear · 62% of today's road"), which said what is drawn and not
///   what it means (D-UI-25).
public struct HomeSummary: Sendable, Equatable {

    /// One part of the line, in the order Home prints them.
    public enum Part: Sendable, Equatable {
        /// How the person looks today ("Looking old today").
        case person(FigureAgeLevel)
        /// The week's recovery, as the slope draws it ("Normal recovery").
        case recovery(SlopeTier)
        /// The energy now, as the sky draws it ("High energy").
        case energy(Weather)
        /// Today's steps so far ("6,240 steps").
        case steps(Int)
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
            parts.append(.person(readout.level))
        }
        if entries.contains(.slope), case .reading(let readout) = slope {
            parts.append(.recovery(readout.slope))
        }
        if entries.contains(.weather), case .forecast(let readout) = weather {
            parts.append(.energy(readout.current))
        }
        if entries.contains(.road), case .reading(let readout) = road {
            parts.append(.steps(readout.steps))
        }
        return HomeSummary(parts: parts)
    }
}
