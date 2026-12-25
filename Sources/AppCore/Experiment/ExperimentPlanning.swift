import Experiment
import FocusSession
import Foundation
import VitalsCore

/// 会话服务与实验数据通路之间的接口（阶段 4 Task 8；规格 9.2「逐段入库」、13「随机化日志：每个单位恰好一条」）。
///
/// `FocusSessionService` 持有一个可选的规划者：非 nil 时开始前先要计划（每对节奏与实验标签，单元在返回前已写库），
/// 收尾后与自评后各通知一次。生产实现是 `ExperimentUnitService`；测试可注入替身。三个方法都不抛：实验通路失败只记日志，
/// 不挡会话本身（写不进单元时 `plan` 退回不随机化的节奏，不留没有日志的随机化）。
public protocol ExperimentPlanning: Sendable {
    /// 会话开始前的计划：`rhythms` 喂给 `FocusEvent.start`，`experimentTag` 写进 `experimentArm`。返回前单元已入库。
    /// `firstReadingMinutes`: how long the focus button said the first stretch would be when it was pressed (nil: it named none).
    func plan(
        sessionID: UUID, start: Date, kind: FocusKind, tier: StatusTier?, explicitRhythm: Rhythm?, firstReadingMinutes: Int?
    ) async -> SessionPlan
    /// 会话已收尾（本人结束、兜底、运动收尾各路径）：写各单元的有效时长、截断、段心率、前一走动段的步数与采纳。
    func sessionEnded(_ state: FocusSessionState) async
    /// 会话结束时的一次点击自评：按 `RatingAttribution` 归到一个读段。返回归到的读段此前是否已有自评（起身时的分段自评先到，
    /// 它已为这一读段落过精神预报标签）：true 时会话服务不再落第二条标签。归不到读段、没有单元时为 false。
    @discardableResult
    func sessionRated(_ state: FocusSessionState, rating: SelfRating, at: Date) async -> Bool
}
