import Foundation

/// `AppStateBackup.restore` 的结果：备份 App Group 段里每一项落到哪个结局（阶段 4 收口「备份覆盖面」）。
/// 组合根据此决定要不要重读设置、重建引擎一侧；设置页据此告诉用户恢复了几项。
public struct AppStateRestore: Sendable, Equatable {
    /// 一项的结局。
    public enum Outcome: String, Sendable, Equatable {
        /// 备份里没有这一项（加这一段之前的旧备份，或源设备上从没存过）：本地不动。
        case absent
        /// 解不开（或解开后写不回）：本地不动，记日志。正常不会发生——整份载荷过了 AES-GCM 认证，这些字节是源设备上的 app 自己写的。
        case invalid
        /// 与本地相同：不写。
        case unchanged
        /// 按备份写回了 App Group。
        case restored
        /// 备份与本地是同一条历史而本地更新：保留本地（只有实验生命周期会这样，见 `AppStateBackup`「写回」）。
        case keptLocal
    }

    public let engineSeed: Outcome
    public let profileSettings: Outcome
    public let preferences: Outcome
    public let experimentLifecycle: Outcome
    public let forecastCalibration: Outcome
    public let notificationReadiness: Outcome

    public init(
        engineSeed: Outcome, profileSettings: Outcome, preferences: Outcome,
        experimentLifecycle: Outcome, forecastCalibration: Outcome, notificationReadiness: Outcome
    ) {
        self.engineSeed = engineSeed
        self.profileSettings = profileSettings
        self.preferences = preferences
        self.experimentLifecycle = experimentLifecycle
        self.forecastCalibration = forecastCalibration
        self.notificationReadiness = notificationReadiness
    }

    /// 六项按固定顺序（设置页与日志用）。
    public var outcomes: [Outcome] {
        [engineSeed, profileSettings, preferences, experimentLifecycle, forecastCalibration, notificationReadiness]
    }

    /// 写回了几项。
    public var restoredCount: Int {
        outcomes.filter { $0 == .restored }.count
    }

    /// 引擎一侧要按写回后的状态重建：种子或档案项变了。`EngineService` 的 `seed` / `profile`、假日表、换设备日期与年龄服务的设置
    /// 都在组合根重建时读一次（`AppEnvironment.apply`），不重建就一直用旧值。其余几项每次用时现读 App Group，写回即生效。
    public var requiresEngineRebuild: Bool {
        engineSeed == .restored || profileSettings == .restored
    }
}
