import Foundation

/// 精神预报的输入（规格 10.3；契约见阶段 3 计划 Task 6，阶段 7 Task 26 加运动类别）。值类型，不收 `FeatureRow`。
public struct ForecastInputs: Sendable, Equatable, Codable {
    /// 起床前的睡眠段（含小睡），按 start 升序。S₀ 的递推只用最近 7 个周期，慢性睡眠债 D 要起床前 14 天（生产给 35 天：
    /// `AppCoreConstants.Scene.sleepLookbackDays`）。引擎内部会再排序并裁掉 `wakeTime` 之后的部分，顺序与重叠不影响结果。
    public let episodes: [SleepEpisode]
    /// 今晨起床时刻：正常来自主睡眠 end（WHOOP 的，或只戴 Apple Watch 时的 Apple 夜）；缺失时来自当天第一个 Apple Watch 心率样本
    ///（此时 `usesSteadyStateStart = true`）。
    public let wakeTime: Date
    /// 习惯起床时刻 = 28 日中位主睡眠 end 的当地钟点（自当地 00:00 起的秒数，07:00 → 25 200）。C 的两个相位由它锚定。
    public let habitualWakeSecondsOfDay: TimeInterval
    /// 最近一次运动状态（规格 10.4）的结束时刻；无运动为 nil，E ≡ 0。
    public let lastWorkoutEnd: Date?
    /// 最近一次运动的类别（阶段 7 Task 26，R-P7-F3）：决定 E₀。nil = 没有类别信息（3.5.0 之前落的标签、只被识别到的运动），按一般锻炼。
    /// 旧 JSON 没有这个键，解出 nil；nil 时不编码这个键（旧标签的字节不变）。
    public let lastWorkoutIntensity: WorkoutIntensity?
    /// 当地固定偏移（秒），来自 cycle 的 timezone_offset；`Calendar.deterministic(offset:)` 用它定「当地当日」。
    public let timezoneOffset: TimeInterval
    /// `wakeTime` 来自 Apple 首个心率样本（没有主睡眠记录）→ S₀ 直接取稳态值，不递推；慢性睡眠债同样按稳态取 0（R-P7-F2）。
    public let usesSteadyStateStart: Bool
    /// 跨时区之后还没走完的相位过渡（规格 10.3，3.6.0；`CircadianTravel.current`）；没有跨时区为 nil。
    /// 旧 JSON 没有这个键，解出 nil；nil 时不编码这个键（旧标签的字节不变）。
    public let travel: CircadianTravel?
    /// Daytime sleep known at issue time (SceneEngine 3.8.0, LP1; `ObservedDaytimeSleep`). nil = none known: the forecast is the 3.6.0
    /// one, bitwise. Old JSON has no key and decodes nil; nil is not encoded, so old labels keep their bytes.
    public let daytimeSleep: ObservedDaytimeSleep?

    /// `lastWorkoutIntensity` 与 `travel` 缺省 nil：之前的调用点（测试夹具、`lr-inspect` 的逐日重算）不必改。
    public init(
        episodes: [SleepEpisode],
        wakeTime: Date,
        habitualWakeSecondsOfDay: TimeInterval,
        lastWorkoutEnd: Date?,
        lastWorkoutIntensity: WorkoutIntensity? = nil,
        timezoneOffset: TimeInterval,
        usesSteadyStateStart: Bool,
        travel: CircadianTravel? = nil,
        daytimeSleep: ObservedDaytimeSleep? = nil
    ) {
        self.episodes = episodes
        self.wakeTime = wakeTime
        self.habitualWakeSecondsOfDay = habitualWakeSecondsOfDay
        self.lastWorkoutEnd = lastWorkoutEnd
        self.lastWorkoutIntensity = lastWorkoutIntensity
        self.timezoneOffset = timezoneOffset
        self.usesSteadyStateStart = usesSteadyStateStart
        self.travel = travel
        self.daytimeSleep = daytimeSleep
    }

    /// These inputs with `episodes` replaced and every other field kept (the issued-forecast record stores its sleep episodes apart,
    /// `IssuedForecast.SleepHistory`, 31 October 2026). A field added to this type must be carried here too: the record's split and
    /// rejoin go through this copy (`IssuedForecastSleepHistoryTests` fills every field).
    public func replacingEpisodes(_ episodes: [SleepEpisode]) -> ForecastInputs {
        ForecastInputs(
            episodes: episodes, wakeTime: wakeTime, habitualWakeSecondsOfDay: habitualWakeSecondsOfDay, lastWorkoutEnd: lastWorkoutEnd,
            lastWorkoutIntensity: lastWorkoutIntensity, timezoneOffset: timezoneOffset, usesSteadyStateStart: usesSteadyStateStart,
            travel: travel, daytimeSleep: daytimeSleep
        )
    }
}
