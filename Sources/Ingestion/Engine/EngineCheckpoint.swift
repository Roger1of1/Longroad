import Foundation
import ModelEngine

/// 一份引擎检查点（审查第三步 S1 第 1 条）：第 `snapshot.lastDayIndex` 天处理完时的快照，加算它时 `rows[0...lastDayIndex]`
/// 的前缀摘要（`FeatureRowDigest`）。存在 `EngineStateRecord` 的 `"_checkpoint.<下标>"` 行里（`EngineCheckpointPolicy`），
/// `payload` = 本类型的 JSON（`.sortedKeys`），`engineVersion` = `ModelEngine.version`，`updatedAt` = 它最后处理的周期开始时刻。
///
/// 只在**纯**的运行里顺路记下：全量重放，或从一份自证成立的检查点续跑。增量路径（`advance`）不记——它的起点（上次的
/// `_snapshot`）是否等于对当前库的全量重放，服务自己证明不了：前置条件 (iii) 靠调用方报告；在那上面记下的检查点会让之后的续跑把这种偏差
/// 一直带下去，而原来每天的全量重放会把它洗掉。（阶段 7 Task 12 之前还有一条：锚点变化按设计不触发重放；现在锚点变化从最早受影响夜之前的
/// 检查点续跑，`EngineService` 类型注释「月经周期」。）Since 30 October 2026 the service checks the processed rows' observations
/// against the snapshot's digest before advancing, but that digest leaves labels out (the legacy anchor still advances only), so
/// the increment still records no checkpoint.
///
/// 快照里带着算它时用的月经周期模型（`anchor` / `cycleModel`）：续跑时不要求它与新模型相等，只要求两者在 `rows[0...lastDayIndex]` 上没有不同的输入
///（`EngineService.earliestAffectedDay`，裁定 R-P7-21）。
struct EngineCheckpoint: Sendable, Codable {
    let snapshot: EngineSnapshot
    /// `rows[0...snapshot.lastDayIndex]` 的 `FeatureRowDigest`（小写十六进制）。
    let rowsDigest: String
}
