import Foundation

/// 精神预报的输入（规格 10.3；契约见阶段 3 计划 Task 6）。值类型，不收 `FeatureRow`。
public struct ForecastInputs: Sendable, Equatable, Codable {
    /// 最近 7 个周期的睡眠段（含小睡），按 start 升序。引擎内部会再排序并裁掉 `wakeTime` 之后的部分，顺序与重叠不影响结果。
    public let episodes: [SleepEpisode]
    /// 今晨起床时刻：正常来自 WHOOP 主睡眠 end；缺失时来自当天第一个 Apple Watch 心率样本（此时 `usesSteadyStateStart = true`）。
    public let wakeTime: Date
    /// 习惯起床时刻 = 28 日中位主睡眠 end 的当地钟点（自当地 00:00 起的秒数，07:00 → 25 200）。C 的两个相位由它锚定。
    public let habitualWakeSecondsOfDay: TimeInterval
    /// 最近一次运动状态（规格 10.4）的结束时刻；无运动为 nil，E ≡ 0。
    public let lastWorkoutEnd: Date?
    /// 当地固定偏移（秒），来自 cycle 的 timezone_offset；`Calendar.deterministic(offset:)` 用它定「当地当日」。
    public let timezoneOffset: TimeInterval
    /// `wakeTime` 来自 Apple 首个心率样本（无 WHOOP 睡眠记录）→ S₀ 直接取稳态值，不递推。
    public let usesSteadyStateStart: Bool

    public init(
        episodes: [SleepEpisode],
        wakeTime: Date,
        habitualWakeSecondsOfDay: TimeInterval,
        lastWorkoutEnd: Date?,
        timezoneOffset: TimeInterval,
        usesSteadyStateStart: Bool
    ) {
        self.episodes = episodes
        self.wakeTime = wakeTime
        self.habitualWakeSecondsOfDay = habitualWakeSecondsOfDay
        self.lastWorkoutEnd = lastWorkoutEnd
        self.timezoneOffset = timezoneOffset
        self.usesSteadyStateStart = usesSteadyStateStart
    }
}
