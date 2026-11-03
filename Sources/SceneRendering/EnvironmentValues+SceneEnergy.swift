import SwiftUI

extension EnvironmentValues {
    /// The device's power and heat (`SceneEnergy`), which set how often the app screen's figure moves: 30 frames a second, 15
    /// under Low Power Mode or when seriously hot, a still when critically hot. The app sets it at its root from `ProcessInfo`
    /// (`SceneEnergyObserver`). The default, `.normal`, is Roger's cap: widgets and previews never read the device.
    public var sceneEnergy: SceneEnergy {
        get { self[SceneEnergyKey.self] }
        set { self[SceneEnergyKey.self] = newValue }
    }
}

private struct SceneEnergyKey: EnvironmentKey {
    static let defaultValue: SceneEnergy = .normal
}
