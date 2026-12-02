import Foundation
import SceneEngine
import VitalsCore

/// The words of the scene Home's notes (product v3, 13 November 2026), as data: what each note named, the page it opened, and what
/// it held. The words themselves are the app's (`SceneHomeText` in the catalog).
///
/// Since 1 December 2026 the scene Home draws no notes: Roger, on the Beta, "人上面有那个 energy you today recovery 那些东西，完全就是
/// 就是一个累赘，完全就是遮住的，一点用都没有。那一块要整个去掉" (the Energy, You today, Recovery and Day so far notes over the figure are
/// a burden and cover it; remove that whole block; D-UI-23). The same readings are the Notebook's Today cards. What is left here
/// is what the onboarding tour's example still shows in Home's words (`TourExampleNotes`: Energy beside the sun, Recovery under the
/// slope).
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

    /// One note: what it names and its value (one line).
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

        /// The four notes, by what they name.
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
}
