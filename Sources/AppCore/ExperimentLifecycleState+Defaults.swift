import Experiment
import Foundation
import os

/// 实验生命周期状态在 App Group defaults 里的存取（阶段 4 Task 10；键 `"experiment.lifecycle"`）。
///
/// 写方只有周任务（`ExperimentAnalysisJob`）；读方是组合根的节奏解析（`PersonalRhythm.resolve` 的 `modes`）与实验计划
///（`ExperimentUnitService.lifecycle`）。编码只经 `ExperimentCodec`（规范 JSON），同一状态两次存入逐字节相同。
extension ExperimentLifecycleState {
    private static let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "experiment")

    /// 没存过 → 初值（两个因子都随机）。存的内容解不开 → 初值并记错误日志（与 `AppPreferences.load` 同一取舍）：
    /// 这份状态只有本 app 写，解不开只可能是跨不兼容版本；此时退回随机化，下一次周任务照常推进并覆盖写回。
    public static func load(from defaults: SharedDefaults) -> ExperimentLifecycleState {
        guard let data = defaults.data(forKey: AppCoreConstants.ExperimentData.lifecycleDefaultsKey) else { return .initial }
        do {
            return try ExperimentCodec.decode(ExperimentLifecycleState.self, from: data)
        } catch {
            logger.error("实验生命周期状态解不开，按初值（两个因子都随机）：\(String(describing: error), privacy: .public)")
            return .initial
        }
    }

    /// 存入；编码失败抛出（周任务据此按失败处理、下次补跑，不留半截状态）。
    public func save(to defaults: SharedDefaults) throws {
        defaults.set(try ExperimentCodec.encode(self), forKey: AppCoreConstants.ExperimentData.lifecycleDefaultsKey)
    }
}
