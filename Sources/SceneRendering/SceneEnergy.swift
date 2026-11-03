import Foundation

/// The device's power and heat, and how often they let the app screen's figure move.
///
/// The app reads Low Power Mode and the thermal state from `ProcessInfo`, follows their notifications and passes the result down
/// the environment (`sceneEnergy`; the app's `SceneEnergyObserver`). SceneRendering only applies the policy (`frameRate`):
/// - **Full rate:** Roger's cap of 30 frames a second (D-UI-16), whenever there is nothing to save.
/// - **Reduced rate:** 15 frames a second while Low Power Mode is on or the device is seriously hot. The clock's minimum interval
///   doubles (`SceneRenderingConstants.Animation.reducedFrameInterval`). Every pose is the same function of time as before, so
///   the figure moves the same way, sampled half as often.
/// - **Still:** no animation while the device is critically hot. The context turns the clock off as Reduce Motion does
///   (`SceneRenderContext.resolved(reduceMotion:energy:)`): the settled still, drawn once.
///
/// When the conditions clear, the figure returns to full rate from the clock's time. Widgets, Reduce Motion and stills are
/// unaffected (they never move). The thresholds follow Apple's guidance for `ProcessInfo.ThermalState`: reduce work at
/// `serious`, and do the minimum at `critical`. Pure, so it is tested without the system (`SceneEnergyTests`, and
/// `tools/figure-rig/app-probe/run.sh check`).
public struct SceneEnergy: Sendable, Equatable {

    /// The device's thermal state, in `ProcessInfo.ThermalState`'s order.
    public enum Thermal: Int, Sendable, Comparable, CaseIterable {
        case nominal, fair, serious, critical

        public static func < (a: Thermal, b: Thermal) -> Bool { a.rawValue < b.rawValue }
    }

    /// How often the moving figure is drawn.
    public enum FrameRate: Sendable, Equatable, CaseIterable {
        /// Roger's cap: 30 frames a second at most.
        case full
        /// Half the cap: 15 frames a second at most.
        case reduced
        /// No animation: the settled still.
        case still

        /// The clock's shortest interval between two frames (s); nil for the still.
        public var minimumInterval: Double? {
            switch self {
            case .full: SceneRenderingConstants.Animation.minimumFrameInterval
            case .reduced: SceneRenderingConstants.Animation.reducedFrameInterval
            case .still: nil
            }
        }

        /// Whether the figure moves at all.
        public var animates: Bool { self != .still }
    }

    /// Low Power Mode is on (`ProcessInfo.isLowPowerModeEnabled`).
    public var lowPowerMode: Bool
    /// The thermal state (`ProcessInfo.thermalState`).
    public var thermal: Thermal

    public init(lowPowerMode: Bool = false, thermal: Thermal = .nominal) {
        self.lowPowerMode = lowPowerMode
        self.thermal = thermal
    }

    /// Nothing to save: the environment's default (widgets, previews, tests, and the app until it has read the device).
    public static let normal = SceneEnergy()

    /// The policy: the still when critically hot; the reduced rate under Low Power Mode or when seriously hot; else Roger's cap.
    public var frameRate: FrameRate {
        if thermal >= .critical { return .still }
        if lowPowerMode || thermal >= .serious { return .reduced }
        return .full
    }
}
