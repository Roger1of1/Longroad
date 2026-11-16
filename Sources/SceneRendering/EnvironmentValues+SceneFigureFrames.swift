import SwiftUI

extension EnvironmentValues {
    /// Whether the moving figure is drawn from drawn frames where the bank has them (D-UI-21's prototype, 16 November 2026; default
    /// false): while the child's stage plays the ground seat's clips (`sit_ground_down`, `sit_ground_idle`, `sit_ground_up`), the
    /// drawing the bank holds for that moment (`DrawnFrameBank`, `FigureFrameSchedule`) is drawn at the figure's place instead of
    /// the rig's parts; everywhere else, and whenever the bank has nothing or cannot be read, the rig draws, as with it off.
    ///
    /// Only the app sets it: the beta builds' "Drawn figure (beta)" setting (on by default in Beta and Internal; Release has none),
    /// DEBUG's `-DVFigureFrames on`. Package code never reads a build flag (`BuildVariantGuardTests`).
    public var sceneFigureFrames: Bool {
        get { self[SceneFigureFramesKey.self] }
        set { self[SceneFigureFramesKey.self] = newValue }
    }
}

private struct SceneFigureFramesKey: EnvironmentKey {
    static let defaultValue: Bool = false
}
