import Foundation
import VitalsCore

/// What a tester has picked in the Internal build's Settings, "Widget clip (beta)": somebody doing one thing all the time, whatever the day, or a
/// layer of the picture left out, to see on a phone what it costs. The app writes `rawValue` into the App Group, the widget reads it; nothing there:
/// the day as it is.
public enum DrawnFilmPick: Sendable, Equatable {
    public enum Layer: String, Sendable, CaseIterable {
        /// The ground stands still under his steps.
        case ground
        case coast, strokes
        /// What keeps his face straight on a hill (SceneRendering's `SceneFigureBend`): without it he is slanted from his soles to his hair.
        case straightFace
    }

    /// `middle.walkTired`
    case doing(DrawnFilmMood)
    /// `off.coast`
    case without(Layer)

    /// nil for a pick of another build: the day as it is.
    public init?(rawValue: String) {
        let parts: [String] = rawValue.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2 else { return nil }
        if parts[0] == "off" {
            guard let layer = Layer(rawValue: parts[1]) else { return nil }
            self = .without(layer)
            return
        }
        guard let age = FigureAgeLevel(rawValue: parts[0]), let doing = DrawnFilmDoing(rawValue: parts[1]) else { return nil }
        self = .doing(DrawnFilmMood(age: age, doing: doing))
    }

    public var rawValue: String {
        switch self {
        case .doing(let mood): mood.age.rawValue + "." + mood.doing.rawValue
        case .without(let layer): "off." + layer.rawValue
        }
    }

    public func leavesOut(_ layer: Layer) -> Bool { self == .without(layer) }

    /// Who does what all the time; nil: the day says it.
    public var mood: DrawnFilmMood? {
        if case .doing(let mood) = self { return mood }
        return nil
    }
}
