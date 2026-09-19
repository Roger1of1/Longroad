import Foundation
import VitalsCore

/// `SceneComposer.compose` 的全部输入（规格 10.1 / 10.2 / 10.4 / 10.6）。由 Task 12 `SceneService` 组装；全是值，时刻由调用方传入。
public struct SceneInputs: Sendable, Equatable, Codable {
    public let facts: SettlementFacts
    /// 当日位置阶梯（Task 5 `MicrolifeLadderBuilder`）。
    public let ladder: MicrolifeLadder
    /// 到此刻的当日累计步数；nil = HealthKit 读不到 / 无手表来源。
    public let stepsNow: Double?
    /// rate₁₂₀：最近 120 分钟的步数速率（步/分）；nil = 数据不足，不画虚线投影。
    public let stepRatePerMinute120: Double?
    /// 剩余清醒分钟 = 28 日中位入睡时刻 − 现在；nil = 无入睡数据，不画虚线投影。
    public let minutesUntilHabitualBedtime: Double?
    /// 活动识别状态（Task 7）。
    public let activity: ActivityRecognizerState
    /// E(now)：10.3 两过程模型的运动后回落项；无运动传 0。
    public let exerciseRecovery: Double
    /// 此刻天气；nil = 天空空白。
    public let weather: Weather?
    /// 体型平滑状态（Task 11 周更后持久化）。
    public let body: BodyShapeState
    /// 专注会话覆盖；非 nil 时姿态由会话种类决定。
    public let session: SessionOverride?
    /// 字幕行（第 8 节动作 / 9.2 中性观察句 / 系统状态句），多数日子为空；参数本身不截断。
    public let subtitle: String
    public let now: Date
    /// 今日的 28 日中位入睡时刻（本地）；nil = 无数据。
    public let habitualBedtime: Date?

    public init(
        facts: SettlementFacts,
        ladder: MicrolifeLadder,
        stepsNow: Double?,
        stepRatePerMinute120: Double?,
        minutesUntilHabitualBedtime: Double?,
        activity: ActivityRecognizerState,
        exerciseRecovery: Double,
        weather: Weather?,
        body: BodyShapeState,
        session: SessionOverride?,
        subtitle: String,
        now: Date,
        habitualBedtime: Date?
    ) {
        self.facts = facts
        self.ladder = ladder
        self.stepsNow = stepsNow
        self.stepRatePerMinute120 = stepRatePerMinute120
        self.minutesUntilHabitualBedtime = minutesUntilHabitualBedtime
        self.activity = activity
        self.exerciseRecovery = exerciseRecovery
        self.weather = weather
        self.body = body
        self.session = session
        self.subtitle = subtitle
        self.now = now
        self.habitualBedtime = habitualBedtime
    }
}
