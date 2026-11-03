import Foundation
import SceneRendering
import SwiftUI

/// Hands the device's power and heat to every picture below it (`sceneEnergy`; the policy is SceneRendering's `SceneEnergy`):
/// Low Power Mode and `ProcessInfo.thermalState`, read when the view appears and again on each of their notifications. With
/// Low Power Mode on or the device seriously hot the app screen's figure moves at 15 frames a second; critically hot it shows
/// the still; when the conditions clear it returns to Roger's cap of 30. Only an observer: it decides nothing.
struct SceneEnergyObserver: ViewModifier {
    @State private var energy: SceneEnergy = .device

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
        return SceneEnergy(lowPowerMode: info.isLowPowerModeEnabled, thermal: Thermal(info.thermalState))
    }
}

extension SceneEnergy.Thermal {
    /// The system's state; one this build does not know counts as serious (reduce, do not stop).
    init(_ state: ProcessInfo.ThermalState) {
        switch state {
        case .nominal: self = .nominal
        case .fair: self = .fair
        case .serious: self = .serious
        case .critical: self = .critical
        @unknown default: self = .serious
        }
    }
}
