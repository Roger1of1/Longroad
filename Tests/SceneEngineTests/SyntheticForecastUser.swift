import Foundation
@testable import SceneEngine

/// 精神预报校准的合成用户（阶段 4 Task 11；阶段 7 Task 26 扩到四维：连续的睡眠日记与慢性限睡周、分类别的运动）。有真实标注之前，
/// 校准只在合成数据上验证。
///
/// 已知一组「真」参数：每天按两过程模型（真参数）从起床跑天气时刻表，标签时刻的真实天气档决定评分的基准分
///（晴 4 / 多云 3 / 雨 2），再以概率 `flipProbability` 等概率 ±1（截到 1–5）当作评分噪声。困倦只经天气档影响评分——
/// 这正是校准的模型假设（用户感到的是三档而不是连续的 R），所以真参数是 ρ(评分, −天气档) 的期望最大点。
///
/// 作息是一本连续的睡眠日记（每天的输入 = 起床前 15 夜，够 D 的 14 天窗）：每 7 天一个「周型」，三成是忙周（每晚在床 5–6.5 h），
/// 其余每晚 6.5–9 h；起床 06:30–08:00，习惯起床 07:00。四成日子有一次运动（起床后 1–12 h 结束），其中三成是长或高强度的；
/// 一半的运动后 15 分钟–2 小时有一条标签；另有 `sessionsPerDay` 条标签在起床后 1–15 h。噪声源是测试自带的 SplitMix64
///（不依赖系统随机源），同一种子与同样的调用次序逐位可复现（日记按天序懒生成）。
struct SyntheticForecastUser {
    let truth: ForecastParameters
    let flipProbability: Double
    let sessionsPerDay: Int
    private var random: SplitMix64
    /// 结束在第 d 天早上的那一夜（懒生成，按天序）。
    private var nights: [Int: SleepEpisode] = [:]
    /// 第 w 周（d 按 7 天分组）是不是忙周。
    private var busyWeeks: [Int: Bool] = [:]

    /// 晴 / 多云 / 雨（`Weather.rank`）对应的评分基准分。
    static let baseRatings = [4, 3, 2]
    /// 每天的输入带起床前多少夜（含昨夜）：D 的 14 天窗 + 昨夜。
    static let diaryNights = 15

    init(truth: ForecastParameters, seed: UInt64, flipProbability: Double = 0.25, sessionsPerDay: Int = 2) {
        self.truth = truth
        self.flipProbability = flipProbability
        self.sessionsPerDay = sessionsPerDay
        random = SplitMix64(state: seed)
    }

    /// `days` 内每天的标签（按天、天内按参考时刻升序）。
    mutating func labels(days: Range<Int>) -> [ForecastLabel] {
        var all: [ForecastLabel] = []
        for day in days {
            let inputs = dayInputs(day: day)
            var references: [Date] = []
            if let workoutEnd = inputs.lastWorkoutEnd, random.uniform() < 0.5 {
                references.append(workoutEnd.addingTimeInterval(random.uniform(in: 0.25...2) * 3_600))
            }
            for _ in 0..<sessionsPerDay {
                references.append(inputs.wakeTime.addingTimeInterval(random.uniform(in: 1...15) * 3_600))
            }
            for reference in references.sorted() {
                all.append(ForecastLabel(outcome: .energy, referenceTime: reference, rating: rating(at: reference, inputs: inputs), inputs: inputs))
            }
        }
        return all
    }

    /// 真参数下参考时刻的天气档 → 基准分 + 噪声。
    private mutating func rating(at reference: Date, inputs: ForecastInputs) -> Int {
        let transitions = WeatherForecaster.timeline(
            from: inputs.wakeTime, until: reference, step: SceneConstants.Forecast.timelineStep, inputs: inputs, parameters: truth
        )
        let rank = transitions.last?.weather.rank ?? Weather.cloudy.rank
        var rating = Self.baseRatings[rank]
        if random.uniform() < flipProbability {
            rating += random.uniform() < 0.5 ? -1 : 1
        }
        return min(5, max(1, rating))
    }

    /// 第 `day` 天的预报输入（`GoldenDay` 的日历：+8 h 固定偏移）。
    private mutating func dayInputs(day: Int) -> ForecastInputs {
        let episodes = ((day - Self.diaryNights + 1)...day).map { night(endingOn: $0) }
        let wake = episodes[episodes.count - 1].end
        var workoutEnd: Date?
        var intensity: WorkoutIntensity?
        if random.uniform() < 0.4 {
            workoutEnd = wake.addingTimeInterval(random.uniform(in: 1...12) * 3_600)
            intensity = random.uniform() < 0.3 ? .longOrHard : .general
        }
        return ForecastInputs(
            episodes: episodes, wakeTime: wake, habitualWakeSecondsOfDay: 7 * 3_600,
            lastWorkoutEnd: workoutEnd, lastWorkoutIntensity: intensity, timezoneOffset: GoldenDay.offset, usesSteadyStateStart: false
        )
    }

    /// 日记里结束在第 `day` 天早上的那一夜：起床 06:30–08:00；在床时长按所在周的周型（忙周 5–6.5 h，其余 6.5–9 h）。
    private mutating func night(endingOn day: Int) -> SleepEpisode {
        if let night = nights[day] { return night }
        let week = Int((Double(day) / 7).rounded(.down))
        let busy: Bool
        if let known = busyWeeks[week] {
            busy = known
        } else {
            busy = random.uniform() < 0.3
            busyWeeks[week] = busy
        }
        let end = GoldenDay.at(day: day, hour: 7 + random.uniform(in: -0.5...1))
        let hours = busy ? random.uniform(in: 5...6.5) : random.uniform(in: 6.5...9)
        let night = SleepEpisode(start: end.addingTimeInterval(-hours * 3_600), end: end)
        nights[day] = night
        return night
    }
}

/// 计数器式伪随机（SplitMix64，Steele 等 2014）：测试自带，同一种子逐位可复现。
struct SplitMix64 {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// [0, 1) 均匀。
    mutating func uniform() -> Double {
        Double(next() >> 11) / Double(UInt64(1) << 53)
    }

    mutating func uniform(in range: ClosedRange<Double>) -> Double {
        range.lowerBound + uniform() * (range.upperBound - range.lowerBound)
    }
}
