import Foundation
import SceneEngine
import VitalsCore

/// What the scene Home says (product v3, 13 November 2026), as data: the why line under the verdict and the four annotations on the
/// picture. The words themselves are the app's (`SceneHomeWords` in the catalog); this decides which are there and what each holds,
/// from the same readouts the classic Home's summary and entries read (`HomeSummary`, `SlopeReadout`, `WeatherReadout`,
/// `RoadReadout`, `FigureAgeReadout`).
///
/// - **The why line** is recovery's lead ("You are fully recovered", "Recovery is steady", "Your body is a bit strained", "Your body
///   is under strain", by the slope's tier) and the energy clause from the weather ("and your energy is clear until 2:39 PM",
///   "…is fading through the afternoon", "…is low for the rest of today"). A part with no reading is left out.
/// - **The annotations**, in the order Energy, You today, Recovery, Day so far, each by the entry it opens
///   (`HomeLayout.Entry`: weather, figureAge, slope, road) and only when Home shows that entry; "You, today" only when the age is
///   read (it is absent when Home shows no age line).
public struct SceneHomeWords: Sendable, Equatable {

    /// Recovery in words, by the slope's tier.
    public enum Recovery: String, Sendable, Equatable, CaseIterable {
        case fullyRecovered
        case steady
        case strained
        case underStrain

        public init(_ slope: SlopeTier) {
            switch slope {
            case .flat: self = .fullyRecovered
            case .gentle: self = .steady
            case .uphill: self = .strained
            case .steep: self = .underStrain
            }
        }
    }

    /// What the sky says about energy.
    public enum Energy: Sendable, Equatable {
        case clearUntil(Date)
        case clear
        /// Cloudy: fading; `afternoon` says "through the afternoon" (the clock is between noon and 6 PM).
        case fading(afternoon: Bool)
        case low
    }

    public struct Why: Sendable, Equatable {
        public let recovery: Recovery?
        public let energy: Energy?
        public var isEmpty: Bool { recovery == nil && energy == nil }
    }

    /// One annotation: the entry it opens, its value, and its note line.
    public struct Annotation: Sendable, Equatable {
        public enum Value: Sendable, Equatable {
            /// No reading yet.
            case pending
            case weather(WeatherReadout.Title)
            case age(FigureAgeLevel)
            case recovery(Recovery)
            case road(percent: Int)
        }

        public enum Note: Sendable, Equatable {
            /// Energy: the clear stretch left, in seconds; cloudy and rain have a word each.
            case focusLeft(TimeInterval)
            case lightWork
            case restOrEasy
            /// Recovery: the seven-night average in ms, against the person's usual (nil: no band to say it against).
            case milliseconds(Int, SlopeReadout.BandWord?)
            case steps(Int)
        }

        public let kind: Kind
        public let value: Value
        public let note: Note?

        /// The four annotations, by what they name.
        public enum Kind: String, Sendable, Equatable, CaseIterable {
            case energy
            case you
            case recovery
            case road

            /// The detail page it opens.
            public var entry: HomeLayout.Entry {
                switch self {
                case .energy: .weather
                case .you: .figureAge
                case .recovery: .slope
                case .road: .road
                }
            }
        }
    }

    public let why: Why
    public let annotations: [Annotation]

    public static let empty = SceneHomeWords(why: Why(recovery: nil, energy: nil), annotations: [])

    /// - Parameter entries: the entries Home shows now (`HomeLayout.Layout.entries`); during a focus session fewer.
    public static func make(
        slope: SlopeReadout.State, weather: WeatherReadout.State, road: RoadReadout.State, figureAge: FigureAgeReadout.State,
        entries: [HomeLayout.Entry], now: Date, calendar: Calendar
    ) -> SceneHomeWords {
        var recovery: Recovery?
        if case .reading(let readout) = slope { recovery = Recovery(readout.slope) }
        var energy: Energy?
        if case .forecast(let readout) = weather { energy = Self.energy(readout, now: now, calendar: calendar) }
        var annotations: [Annotation] = []
        if entries.contains(.weather) { annotations.append(energyAnnotation(weather)) }
        if entries.contains(.figureAge), case .reading(let readout) = figureAge {
            annotations.append(Annotation(kind: .you, value: .age(readout.level), note: nil))
        }
        if entries.contains(.slope) { annotations.append(recoveryAnnotation(slope)) }
        if entries.contains(.road) { annotations.append(roadAnnotation(road)) }
        return SceneHomeWords(why: Why(recovery: recovery, energy: energy), annotations: annotations)
    }

    // MARK: - Parts

    static func energy(_ readout: WeatherReadout, now: Date, calendar: Calendar) -> Energy {
        switch readout.current {
        case .clear:
            if case .until(_, let end) = readout.title { return .clearUntil(end) }
            return .clear
        case .cloudy:
            let hour: Int = calendar.component(.hour, from: now)
            return .fading(afternoon: hour >= 12 && hour < 18)
        case .rain:
            return .low
        }
    }

    private static func energyAnnotation(_ state: WeatherReadout.State) -> Annotation {
        guard case .forecast(let readout) = state else { return Annotation(kind: .energy, value: .pending, note: nil) }
        let note: Annotation.Note?
        switch readout.current {
        case .clear: note = readout.remaining.map { Annotation.Note.focusLeft($0) }
        case .cloudy: note = .lightWork
        case .rain: note = .restOrEasy
        }
        return Annotation(kind: .energy, value: .weather(readout.title), note: note)
    }

    private static func recoveryAnnotation(_ state: SlopeReadout.State) -> Annotation {
        guard case .reading(let readout) = state else { return Annotation(kind: .recovery, value: .pending, note: nil) }
        let note: Annotation.Note? = readout.milliseconds.map { Annotation.Note.milliseconds(Int($0.rounded()), readout.bandWord) }
        return Annotation(kind: .recovery, value: .recovery(Recovery(readout.slope)), note: note)
    }

    private static func roadAnnotation(_ state: RoadReadout.State) -> Annotation {
        guard case .reading(let readout) = state else { return Annotation(kind: .road, value: .pending, note: nil) }
        return Annotation(kind: .road, value: .road(percent: readout.percent), note: readout.steps.map { Annotation.Note.steps($0) })
    }
}
