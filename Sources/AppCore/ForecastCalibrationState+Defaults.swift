import Foundation
import os
import SceneEngine
import VitalsCore

/// 精神预报个人参数在 App Group defaults 里的存取（阶段 4 Task 11；键 `"forecast.calibration"`）。
///
/// 写方只有周任务（`ForecastCalibrationJob`）；读方是场景服务（组合根注入的 `forecastParameters`，每次刷新读一次）。
/// 编码只经 `CanonicalJSON`，同一状态两次存入逐字节相同。widget 不读它：天气时刻表由 app 预算进快照。
extension ForecastCalibrationState {
    private static let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "forecast")

    /// 没存过 → 初值（规格初值、从没跑过）。存的内容解不开 → 初值并记错误日志（与 `ExperimentLifecycleState.load` 同一取舍）：
    /// 这份状态只有本 app 写，解不开只可能是跨不兼容版本；此时退回规格初值，下一次校准从初值重新攒。
    public static func load(from defaults: SharedDefaults) -> ForecastCalibrationState {
        guard let data = defaults.data(forKey: AppCoreConstants.ForecastCalibration.defaultsKey) else { return .initial }
        do {
            return try CanonicalJSON.decode(ForecastCalibrationState.self, from: data)
        } catch {
            logger.error("精神预报个人参数解不开，按规格初值：\(String(describing: error), privacy: .public)")
            return .initial
        }
    }

    /// 存入；编码失败抛出（周任务据此按失败处理、下次补跑）。
    public func save(to defaults: SharedDefaults) throws {
        defaults.set(try CanonicalJSON.encode(self), forKey: AppCoreConstants.ForecastCalibration.defaultsKey)
    }
}
