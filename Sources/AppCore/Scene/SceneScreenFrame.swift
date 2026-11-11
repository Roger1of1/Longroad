import FocusSession
import Foundation
import SceneEngine

/// app 屏此刻画什么（规格 10.6 app 屏）。纯函数：给定最新场景快照与时刻，出那一刻的语义参数 `SceneParameters`。
///
/// - 画面与组件同源：`SceneTimelineBuilder.parameters(at:snapshot:)`（天气转换、会话读 / 走交替、走动段 Δu 都已在快照里）。
/// - 关键帧相位恒 0（阶段 6 裁定 R-P6-6，美术接缝）：肢体动画的时钟归渲染层——app 屏只按 `SceneSchedule`（快照的转换时刻 ∪ 每分钟）
///   取语义参数，渲染器在 `context.animatesLimbs` 时自己驱动相位与走动段位移；Reduce Motion 由渲染上下文关掉。屏幕不再逐帧重算参数，
///   换渲染器（手绘分层、骨骼动画）屏幕一行不改。与组件同一帧。
/// - Field Notebook（A1，例外 E2）起专注只由首页的「Start focus」按钮开始、按下即开始（D-UI-10 第 2 条：不留 1.5 秒待开始引信），
///   屏上没有「起身走向岩台」的预演，也没有点小人出的年龄行（A4：身体年龄在首页的读数条目里）。
public enum SceneScreenFrame {

    /// 库里还没有任何场景快照（首次启动、WHOOP 未连接、还没结算过）时屏上画的那一张：全线稿——坡面虚线、天空空白、
    /// 小人线稿停在起点、体型锁持平、站着看路（规格 10.6 线稿态表；「绝不用旧值冒充今日值」，没有值就画没描完的线稿）。
    /// 不是数据，是「还没有数据」的诚实画法。权益锁定时也画它（R-P5-B6「绝不显示上次的场景」）。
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
        sceneVersion: SceneEngine.version,
        // LP4 Step C: line art shows no data, so VoiceOver never calls its spirit "steady" (design §5.4).
        spiritReading: SpiritReading.notAssessed
    )

    /// 没有快照时的那一刻：全线稿，只有姿态随时刻（与有快照时同一规则），相位恒 0。
    ///
    /// 还没结算过就开了专注（WHOOP 未连接、今晨还没打分）：会话快照写不成（`SceneService` 要结算），但小人不能站着不动——
    /// 姿态取进行中会话此刻的姿态（读段坐着读书、走动段走、运动跑；`FocusSessionMachine.phase` 选段，与快照合成同一口径），
    /// 其余仍是线稿态参数：没有阶梯就没有走动段的 Δu，线稿停在起点。会话已结束、过了兜底或没有会话 → 站着看路。
    public static func noDataParameters(at date: Date, session: FocusSessionState? = nil) -> SceneParameters {
        let sessionPosture = session
            .flatMap { SessionOverride(phase: FocusSessionMachine.phase(of: $0, at: date)) }?
            .posture
        return noData.replacingFramePosture(sessionPosture ?? noData.posture)
    }

    /// 有快照时的那一刻：组件时间线同一函数取参数，相位恒 0。
    public static func parameters(snapshot: SceneSnapshot, at date: Date) -> SceneParameters {
        let timeline = SceneTimelineBuilder.parameters(at: date, snapshot: snapshot)
        return timeline.replacingFramePosture(timeline.posture)
    }
}
