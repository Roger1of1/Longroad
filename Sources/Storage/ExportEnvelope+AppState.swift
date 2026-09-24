import Foundation

extension ExportEnvelope {
    /// 备份里 App Group `UserDefaults` 那一段（阶段 4 收口「备份覆盖面」）：不在 SwiftData 库里、又从原始观测重放不出来的持久状态。
    /// 没有这一段时，卸载重装再导入会丢掉引擎种子、档案项（含换设备日期）、实验生命周期、精神预报个人参数等。
    ///
    /// Storage 不读写 UserDefaults，也不认识这些值的类型（它们分属 Ingestion / Experiment / SceneEngine / AppCore）：每一项都是
    /// **原样搬运的字节**，与 `ExperimentUnit.payload` 同一做法。哪些键进备份、导出时怎么取、导入时怎么写回（字段级取舍、
    /// 「同一场实验只进不退」）由 AppCore 的 `AppStateBackup` 决定，本类型只定归档格式。
    ///
    /// 每一项都可选：nil = 源设备上从没存过这个键（或存的内容本 app 自己也解不开），导入时这一项不动本地。
    /// 整段缺省（`ExportEnvelope.appState == nil`）是加这一段之前的旧备份。解码对缺键宽容（合成的 `Decodable` 对可选属性
    /// 用 `decodeIfPresent`）：以后加项，旧 app 解新备份时忽略认不出的键，新 app 解旧备份时缺的项为 nil。
    public struct AppState: Sendable, Codable, Equatable {
        /// 引擎种子（`Ingestion.EngineSeed`，App Group 键 `"engine.seed"`）：`UInt64` 的十进制字符串，与 App Group 里存的一致
        ///（整数走 JSON 数字在别的解析器里会丢 2⁵³ 以上的精度，字符串对全域无损）。CUSUM 的 AR(1) 校准模拟用它：
        /// 换了种子，同一份观测重放出的校准阈值就不再逐位相同。
        public let engineSeed: String?
        /// 设置页的档案项（`Ingestion.ProfileSettings` 的 JSON，键 `"profile.settings"`）：训练者、寿命表 / 假日地区、VO2 max 校准值
        /// 与偏置、睡眠 RHR 参照、WHOOP 换设备时刻。
        public let profileSettings: Data?
        /// 设置页偏好（`AppCore.AppPreferences` 的 JSON，键 `"app.preferences"`）。整份带上；导入只取其中与本机安装无关的几项。
        public let preferences: Data?
        /// 实验生命周期（`Experiment.ExperimentLifecycleState`，`ExperimentCodec` 编码，键 `"experiment.lifecycle"`）。
        public let experimentLifecycle: Data?
        /// 精神预报个人参数与校准节拍（`SceneEngine.ForecastCalibrationState`，`CanonicalJSON` 编码，键 `"forecast.calibration"`）。
        public let forecastCalibration: Data?
        /// 可以推送的检测器通知层（`AppCore.NotificationReadiness`：层名升序数组的 JSON，键 `"notification.readiness"`）。
        public let notificationReadiness: Data?

        public init(
            engineSeed: String? = nil,
            profileSettings: Data? = nil,
            preferences: Data? = nil,
            experimentLifecycle: Data? = nil,
            forecastCalibration: Data? = nil,
            notificationReadiness: Data? = nil
        ) {
            self.engineSeed = engineSeed
            self.profileSettings = profileSettings
            self.preferences = preferences
            self.experimentLifecycle = experimentLifecycle
            self.forecastCalibration = forecastCalibration
            self.notificationReadiness = notificationReadiness
        }
    }
}
