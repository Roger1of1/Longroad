import AppCore
import AppPresentation
import Foundation
import Ingestion
import Observation

/// 假设置端口：偏好、档案项、通知层都在内存里；每次写入记一条调用（「每个写入恰好调用一次」之类的断言用）。
@Observable @MainActor
final class FakeSettingsPort: SettingsPort {
    var preferences = AppPreferences()
    var profileSettings = ProfileSettings()
    var notificationReadiness = Set(NotificationLayer.allCases)
    var vo2Outcome: VO2CalibrationOutcome = .savedWithoutOffset
    var crossSource: CrossSourceRHRStatus?
    private(set) var calls: [String] = []

    func updatePreferences(_ change: (inout AppPreferences) -> Void) {
        calls.append("updatePreferences")
        change(&preferences)
    }

    func updateProfileSettings(_ settings: ProfileSettings) {
        calls.append("updateProfileSettings")
        profileSettings = settings
    }

    func updateNotificationReadiness(_ layers: Set<NotificationLayer>) {
        calls.append("updateNotificationReadiness")
        notificationReadiness = layers
    }

    func applyVO2Calibration(_ value: Double?) async -> VO2CalibrationOutcome {
        calls.append("applyVO2Calibration")
        return vo2Outcome
    }

    func crossSourceStatus() async -> CrossSourceRHRStatus? {
        calls.append("crossSourceStatus")
        return crossSource
    }
}
