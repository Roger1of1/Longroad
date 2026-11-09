import Foundation
import SceneRendering
import SwiftUI

/// Hands the device's power and heat to every picture below it (`sceneEnergy`; the policy is SceneRendering's `SceneEnergy`):
/// Low Power Mode and `ProcessInfo.thermalState`, read when the view appears, again on each of their notifications, and each time
/// the app becomes active (a notification coalesced or missed while the app was suspended would otherwise leave the rate stale
/// until the next change). With Low Power Mode on or the device seriously hot the app screen's figure moves at 15 frames a
/// second; critically hot it shows the still; when the conditions clear it returns to Roger's cap of 30. Only an observer: what
/// a reading means is `SceneEnergy(lowPowerMode:systemThermalState:)`, pure and tested.
struct SceneEnergyObserver: ViewModifier {
    @State private var energy: SceneEnergy = .device
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .environment(\.sceneEnergy, energy)
            .task {
                for await _ in NotificationCenter.default.notifications(named: .NSProcessInfoPowerStateDidChange) {
                    energy = .device
                }
            }
            .task {
                for await _ in NotificationCenter.default.notifications(named: ProcessInfo.thermalStateDidChangeNotification) {
                    energy = .device
                }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { energy = .device }
            }
    }
}

extension View {
    /// Follows Low Power Mode and the thermal state for the pictures below (`SceneEnergyObserver`).
    func observesSceneEnergy() -> some View {
        modifier(SceneEnergyObserver())
    }
}

extension SceneEnergy {
    /// The device's conditions now.
    static var device: SceneEnergy {
        let info = ProcessInfo.processInfo
        return SceneEnergy(lowPowerMode: info.isLowPowerModeEnabled, systemThermalState: info.thermalState.rawValue)
    }
}
