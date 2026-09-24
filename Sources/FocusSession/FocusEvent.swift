import Foundation
import VitalsCore

/// 喂给 `FocusSessionMachine.reduce` 的事件：时刻由事件携带，状态机不读时钟。
public enum FocusEvent: Sendable, Equatable, Codable, Hashable {
    /// 组件按钮 / 场景单击或双击 / App Shortcut：开始一段会话。
    ///
    /// - `rhythms`：每对（读段 + 走动段）一个节奏，第 k 对用 `rhythms[k]`、超出用最后一个（`FocusSessionMachine.plannedSegments`）；
    ///   必须非空。不做实验时只给一个（3.1.0 的单一 `rhythm`），做实验时是 `ExperimentPlanner` 预抽的每对节奏（规格 9.2）。
    /// - `experimentTag`：有因子随机化时的协议标签，写进 `FocusSessionState.experimentArm`；否则 nil。
    ///
    /// 3.2.0 起替换 3.1.0 的 `start(kind:at:statusTier:rhythm:id:)`。事件只在内存里归约、不落库（阶段 4 计划附录 B 第 1 条），
    /// 改关联值不涉及持久化。
    case start(kind: FocusKind, at: Date, statusTier: StatusTier?, rhythms: [Rhythm], id: UUID, experimentTag: String?)
    /// 前台、后台任务或通知回调的时钟检查：只负责兜底与刷新 Live Activity 内容。
    case tick(at: Date)
    /// 本人点一下结束。
    case userEnd(at: Date)
    /// 活动识别判定运动结束（识别状态的 `lastExerciseEnd`，见 `ActivityRecognizer.advance`）或 HealthKit 锻炼交付：只对运动会话生效。
    case exerciseEnded(at: Date)
    /// 服务按 `FocusEffect.computeCost` 算出成本后回喂。
    case costComputed(FocusCost, at: Date)
    /// 收尾态的一次点击自评（Live Activity 或 app 内弹层）。
    case rate(SelfRating, at: Date)
}
