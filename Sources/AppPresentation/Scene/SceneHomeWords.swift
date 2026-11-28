import Foundation
import SceneEngine
import VitalsCore

/// What the scene Home says (product v3, 13 November 2026), as data: the four annotations on the picture. The words themselves are
/// the app's (`SceneHomeText` in the catalog); this decides which are there and what each holds, from the same readouts the
/// classic Home's summary and entries read (`SlopeReadout`, `WeatherReadout`, `RoadReadout`, `FigureAgeReadout`).
///
/// - **The annotations**, in the order Energy, You today, Recovery, Day so far, each by the entry it opens
///   (`HomeLayout.Entry`: weather, figureAge, slope, road) and only when Home shows that entry; "You, today" only when the age is
///   read (it is absent when Home shows no age line).
/// - **No why line** (Roger, 28 November 2026, after the before and after mockups of the UI text audit, L1): the line under the
///   verdict ("Recovery is steady, and your energy is clear until 2:39 PM.") said again what the Recovery and Energy notes say
///   on the same screen, so it is gone; the notes, tied to the picture, are the "why" (D-UI-19 item 2, D-UI-22).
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

    /// One note: the entry it opens and its value (one line, since notes v3.1: nothing under it).
    public struct Annotation: Sendable, Equatable {
        public enum Value: Sendable, Equatable {
            /// No reading yet.
            case pending
            case weather(WeatherReadout.Title)
            case age(FigureAgeLevel)
            case recovery(Recovery)
            case road(percent: Int)
        }

        public let kind: Kind
        public let value: Value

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

    public let annotations: [Annotation]

    public static let empty = SceneHomeWords(annotations: [])

    /// - Parameter entries: the entries Home shows now (`HomeLayout.Layout.entries`); during a focus session fewer.
    public static func make(
        slope: SlopeReadout.State, weather: WeatherReadout.State, road: RoadReadout.State, figureAge: FigureAgeReadout.State,
        entries: [HomeLayout.Entry]
    ) -> SceneHomeWords {
        var annotations: [Annotation] = []
        if entries.contains(.weather) { annotations.append(energyAnnotation(weather)) }
        if entries.contains(.figureAge), case .reading(let readout) = figureAge {
            annotations.append(Annotation(kind: .you, value: .age(readout.level)))
        }
        if entries.contains(.slope) { annotations.append(recoveryAnnotation(slope)) }
        if entries.contains(.road) { annotations.append(roadAnnotation(road)) }
        return SceneHomeWords(annotations: annotations)
    }

    // MARK: - Parts

    private static func energyAnnotation(_ state: WeatherReadout.State) -> Annotation {
        guard case .forecast(let readout) = state else { return Annotation(kind: .energy, value: .pending) }
        return Annotation(kind: .energy, value: .weather(readout.title))
    }

    private static func recoveryAnnotation(_ state: SlopeReadout.State) -> Annotation {
        guard case .reading(let readout) = state else { return Annotation(kind: .recovery, value: .pending) }
        return Annotation(kind: .recovery, value: .recovery(Recovery(readout.slope)))
    }

    private static func roadAnnotation(_ state: RoadReadout.State) -> Annotation {
        guard case .reading(let readout) = state else { return Annotation(kind: .road, value: .pending) }
        return Annotation(kind: .road, value: .road(percent: readout.percent))
    }
}
