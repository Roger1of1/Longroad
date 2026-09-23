import FocusSession
import Foundation
import SceneEngine

/// app 满屏此刻画什么（规格 10.6 app 屏）。纯函数：给定最新场景快照、时刻与屏上的交互状态，出一帧 `SceneParameters`。
///
/// - 画面与组件同源：`SceneTimelineBuilder.parameters(at:snapshot:)`（天气转换、会话读 / 走交替、走动段 Δu 都已在快照里），
///   app 屏只多两样：关键帧相位（肢体动画）与「待开始读书」的 1.5 秒起身预演。
/// - 肢体动画关（Reduce Motion，规格 10.2「Reduce Motion 开启时 app 内也只画快照」）→ 相位 0，与组件同一帧。
/// - 待开始读书（单击场景后的取消窗内）→ 姿态画成走路：小人起身走向岩台（规格 10.5）。这是屏上的交互反馈，不是数据；
///   窗内取消就回到原姿态，窗过了由会话的姿态时刻表接手。
public enum SceneScreenFrame {

    /// 库里还没有任何场景快照（首次启动、WHOOP 未连接、还没结算过）时屏上画的那一张：全线稿——坡面虚线、天空空白、
    /// 小人线稿停在起点、体型锁持平、站着看路（规格 10.6 线稿态表；「绝不用旧值冒充今日值」，没有值就画没描完的线稿）。
    /// 不是数据，是「还没有数据」的诚实画法。
    public static let noData = SceneParameters(
        slopeTier: .gentle,
        position: 0,
        projectedPosition: nil,
        weather: nil,
        body: .level,
        spirit: SceneConstants.Scene.SpiritByTier.steady,
        posture: .standing,
        keyframePhase: 0,
        sketch: [.dashedGround, .emptySky, .figureSketch, .lockedBody],
        figureOpacity: 1,
        subtitle: "",
        ageLine: "",
        sceneVersion: SceneEngine.version
    )

    /// 没有快照时的逐帧：全线稿，只有姿态与关键帧相位随时刻（与有快照时同一规则）。
    ///
    /// 还没结算过就开了专注（WHOOP 未连接、今晨还没打分）：会话快照写不成（`SceneService` 要结算），但小人不能站着不动——
    /// 姿态取进行中会话此刻的姿态（读段坐着读书、走动段走、运动跑；`FocusSessionMachine.phase` 选段，与快照合成同一口径），
    /// 其余仍是线稿态参数：没有阶梯就没有走动段的 Δu，线稿停在起点。会话已结束、过了兜底或没有会话 → 站着看路。
    /// 待开始读书的 1.5 秒取消窗内起身走，与有快照时相同。
    public static func noDataParameters(
        at date: Date, animatesLimbs: Bool, session: FocusSessionState? = nil, pendingReadingStart: Bool = false
    ) -> SceneParameters {
        let sessionPosture = session
            .flatMap { SessionOverride(phase: FocusSessionMachine.phase(of: $0, at: date)) }?
            .posture
        let posture: Posture = pendingReadingStart ? .walking : (sessionPosture ?? noData.posture)
        let phase = animatesLimbs ? KeyframeClock.phase(at: date, posture: posture, spirit: noData.spirit) : 0
        return noData.replacingFrame(posture: posture, keyframePhase: phase)
    }

    /// 肢体动画是否打开（model 层标志；规格 10.2）。
    public static func animatesLimbs(reduceMotion: Bool) -> Bool {
        !reduceMotion
    }

    public static func parameters(
        snapshot: SceneSnapshot, at date: Date, animatesLimbs: Bool, pendingReadingStart: Bool
    ) -> SceneParameters {
        let timeline = SceneTimelineBuilder.parameters(at: date, snapshot: snapshot)
        let posture: Posture = pendingReadingStart ? .walking : timeline.posture
        let phase = animatesLimbs ? KeyframeClock.phase(at: date, posture: posture, spirit: timeline.spirit) : 0
        return timeline.replacingFrame(posture: posture, keyframePhase: phase)
    }

    /// 年龄行此刻是否显示：点小人后 3 秒内（`visibleUntil` 由调用方按 `SceneConstants.Scene.ageLineDuration` 定），
    /// 且设置里没隐藏（阶段 3 计划 Task 15「设置里可隐藏」），且有文案（结算前没有年龄行）。
    public static func showsAgeLine(visibleUntil: Date?, at date: Date, hidden: Bool, text: String) -> Bool {
        guard !hidden, !text.isEmpty, let visibleUntil else { return false }
        return date < visibleUntil
    }
}
