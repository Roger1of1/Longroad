import Foundation
import VitalsCore

/// What a tester has picked in the Internal build's Settings, "Widget clip (beta)", and the simulator's check after them
/// (tools/widget-sim-check.sh): somebody doing one thing all the time, whatever the day; one going and another coming; or a layer of the picture left
/// out, to see on a phone what it costs. The app writes `rawValue` into the App Group, the widget reads it; nothing there: the day as it is.
public enum DrawnFilmPick: Sendable, Equatable {
    public enum Layer: String, Sendable, CaseIterable {
        /// The ground stands still under his steps.
        case ground
        case coast, strokes
        /// What keeps his face straight on a hill (SceneRendering's `SceneFigureBend`): without it he is slanted from his soles to his hair.
        case straightFace
        /// Everybody: the road alone, which the check holds its films of somebody against.
        case people
        /// The colour of the letters, which have pictures of their own colours in them: clear, and not the system's black. Are they drawn all the
        /// same, a clear letter is the safer one: should the system ever be without one of the fonts, nobody would see a digit.
        case ink
    }

    /// `middle.walkTired`
    case doing(DrawnFilmMood)
    /// `old.child`: the old one leaves and the child comes, in a little while and once, and is out walking then.
    case change(from: FigureAgeLevel, to: FigureAgeLevel)
    /// `off.coast`
    case without(Layer)
    /// `try.rates`: no picture at all. Texts that change by themselves stand in its place, and the simulator's check counts how often the system draws each
    /// (the widget's `TextRates`, 2 January 2027).
    case rates

    private static let triesRates = "try.rates"

    /// nil for a pick of another build: the day as it is.
    public init?(rawValue: String) {
        if rawValue == Self.triesRates {
            self = .rates
            return
        }
        let parts: [String] = rawValue.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2 else { return nil }
        if parts[0] == "off" {
            guard let layer = Layer(rawValue: parts[1]) else { return nil }
            self = .without(layer)
            return
        }
        guard let age = FigureAgeLevel(rawValue: parts[0]) else { return nil }
        if let doing = DrawnFilmDoing(rawValue: parts[1]) {
            self = .doing(DrawnFilmMood(age: age, doing: doing))
        } else if let next = FigureAgeLevel(rawValue: parts[1]), next != age {
            self = .change(from: age, to: next)
        } else {
            return nil
        }
    }

    public var rawValue: String {
        switch self {
        case .doing(let mood): mood.age.rawValue + "." + mood.doing.rawValue
        case .change(let one, let next): one.rawValue + "." + next.rawValue
        case .without(let layer): "off." + layer.rawValue
        case .rates: Self.triesRates
        }
    }

    public func leavesOut(_ layer: Layer) -> Bool { self == .without(layer) }

    /// Who does what all the time, and after a change of the person from then on; nil: the day says it.
    public var mood: DrawnFilmMood? {
        switch self {
        case .doing(let mood): mood
        case .change(_, let next): DrawnFilmMood(age: next, doing: .walk)
        case .without, .rates: nil
        }
    }

    /// Who leaves in it; nil: nobody does.
    public var leaves: FigureAgeLevel? {
        if case .change(let one, _) = self { return one }
        return nil
    }
}
