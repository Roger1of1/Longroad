import Foundation
import ModelEngine

/// 一份引擎检查点（审查第三步 S1 第 1 条）：第 `snapshot.lastDayIndex` 天处理完时的快照，加算它时 `rows[0...lastDayIndex]`
/// 的前缀摘要（`FeatureRowDigest`）。存在 `EngineStateRecord` 的 `"_checkpoint.<下标>"` 行里（`EngineCheckpointPolicy`），
/// `payload` = 本类型的 JSON（`.sortedKeys`），`engineVersion` = `ModelEngine.version`，`updatedAt` = 它最后处理的周期开始时刻。
///
/// 只在**纯**的运行里顺路记下：全量重放，或从一份自证成立的检查点续跑。增量路径（`advance`）不记——它的起点（上次的
/// `_snapshot`）是否等于对当前库的全量重放，服务自己证明不了：锚点变化按设计不触发重放（相位由折扣 DLM 吸收），前置条件 (iii)
/// 靠调用方报告；在那上面记下的检查点会让之后的续跑把这种偏差一直带下去，而原来每天的全量重放会把它洗掉。
struct EngineCheckpoint: Sendable, Codable {
    let snapshot: EngineSnapshot
    /// `rows[0...snapshot.lastDayIndex]` 的 `FeatureRowDigest`（小写十六进制）。
    let rowsDigest: String
}
