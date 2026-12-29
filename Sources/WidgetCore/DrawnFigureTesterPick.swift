import Foundation
import VitalsCore

/// What a tester has picked in the Internal build's Settings, "Widget clip (beta)" (26 December 2026, D-UI-31): something he does, all the
/// time, or a layer of the picture left out, to see on a phone what it costs. The app writes `rawValue` into the App Group, the widget reads
/// it; nothing there: his day as it is.
public enum DrawnFigureTesterPick: Sendable, Equatable {
    public enum Layer: String, Sendable, CaseIterable {
        case scenes, blinks, coast, strokes
        /// What keeps his face straight on a hill (SceneRendering's `SceneFigureBend`): without it he is slanted from his soles to his hair.
        case straightFace
        /// His look at a finger in the same moment (`DrawnFigureLooks`); or that of the walk alone, so that no timer counts in the state a
        /// touch brings.
        case looks, walkingLook
    }

    /// Always in this posture: `middle.walk`.
    case held(FigureAgeLevel, DrawnFigurePosture)
    /// This scene every three minutes: `middle.stretch`.
    case scene(FigureAgeLevel, String)
    /// His day without this layer: `off.coast`.
    case without(Layer)

    public init?(rawValue: String) {
        let parts: [Substring] = rawValue.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[1].isEmpty else { return nil }
        let name = String(parts[1])
        if parts[0] == "off" {
            guard let layer = Layer(rawValue: name) else { return nil }
            self = .without(layer)
            return
        }
        guard let age = FigureAgeLevel(rawValue: String(parts[0])) else { return nil }
        self = DrawnFigurePosture(rawValue: name).map { .held(age, $0) } ?? .scene(age, name)
    }

    public var rawValue: String {
        switch self {
        case .held(let age, let posture): age.rawValue + "." + posture.rawValue
        case .scene(let age, let name): age.rawValue + "." + name
        case .without(let layer): "off." + layer.rawValue
        }
    }

    /// Whether `layer` is left out.
    public func leavesOut(_ layer: Layer) -> Bool { self == .without(layer) }

    /// What his life is made with; his day as it is for a posture or a scene the table does not have (a pick of another build).
    public func choice(in clips: DrawnFigureClips) -> DrawnFigureLife.Choice {
        switch self {
        case .held(let age, let posture):
            guard clips.held(age, posture) != nil, !clips.isLook(posture) else { return DrawnFigureLife.Choice() }
            return DrawnFigureLife.Choice(mood: DrawnFigureMood(age: age, posture: posture))
        case .scene(let age, let name):
            guard let scene = clips.scenes.first(where: { $0.name == name && $0.ages.contains(age) && clips.plays($0.steps, age) }) else {
                return DrawnFigureLife.Choice()
            }
            return DrawnFigureLife.Choice(mood: DrawnFigureMood(age: age, posture: scene.on), scene: name)
        case .without(let layer):
            return DrawnFigureLife.Choice(
                hasScenes: layer != .scenes, hasBlinks: layer != .blinks, looks: layer == .looks ? .none : layer == .walkingLook ? .still : .all
            )
        }
    }
}
