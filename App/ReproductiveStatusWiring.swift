import Foundation
import HealthKitSource
import ModelEngine

/// 生殖健康区间（避孕、妊娠、哺乳）的来源（阶段 7 Task 12，裁定 R-P7-M3；阶段 7 Task 34 接上 HealthKit，裁定 R-P7-I4，撤回 R-P7-G1 的推迟）。
///
/// - 生殖健康三类的读权限**请求过**（`HealthAuthorizing.additionsRequested(sex: .female)`：三类都已决定过）→
///   `.available(读到的全部区间)`：`HealthKitSource.reproductiveStatus(from: .distantPast, to: now)`，读取失败照抛（`EngineService` 沿用上次的模型，
///   与经期同一处理）。HealthKit 不告诉 app 读权限被准还是被拒，被拒读出来是空的——与「没记过」一样按自然周期（区间外的规则），这是 R-P7-I4 接受的口径；
/// - **还没请求过**（升级后还没回过前台、或首启刚读到性别）或查不出来（设备不支持健康数据）→ `.unavailable`：按开放问题 Q2「不同意」分支，
///   宫内节育器规则对所有人。请求过之后下一次引擎运行读到区间，读没读到变了从头重放（`CycleModel.earliestDifference`）。
///
/// **只在锚定相位规则下读与申请**（`isActive`）：旧规则（T12 未采纳时的生产 `.legacyModulo`）用不到区间——引擎只用 `legacyAnchor`；
/// 读了反而让检查点的核对（旧规则要求快照里的模型与新模型相等，快照的旧锚点解读为 `.unavailable`）永远对不上。所以 `MenstrualTuning.production`
/// 还是旧规则时照旧 `.unavailable`、组合根也不补申请（只要用得到的数据），引擎输出与之前逐位相同；T12 采纳（生产改成锚定规则）的同一次改动里自动生效。
///
/// 隐私（R-P7-I4）：区间只进引擎的周期模型（锚定规则下随快照存，快照不导出、不进诊断），不单独落库。
enum ReproductiveStatusWiring {
    /// 生产的月经相位规则用得到生殖健康区间（锚定规则）：读区间、为女性档案补申请三类读权限都看它。
    static var isActive: Bool { MenstrualTuning.production.phaseRule == .anchoredCycle }

    static func reproductiveStatus(
        health: HealthKitSource, authorizer: any HealthAuthorizing, now: Date
    ) async throws -> ReproductiveStatusCoverage {
        guard isActive, await authorizer.additionsRequested(sex: .female) == true else { return .unavailable }
        return .available(try await health.reproductiveStatus(from: .distantPast, to: now))
    }
}
