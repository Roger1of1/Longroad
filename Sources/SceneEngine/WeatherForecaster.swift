import Foundation

/// 三档天气判定与当日时刻表（规格 10.3「三档阈值」「时刻表」）。
///
/// | 天气 | 判定 |
/// |---|---|
/// | 雨 | R(now) ≥ θ + h 进入；R(now) < θ − h 才退出（状态量 `previous`） |
/// | 晴 | 不是雨，且 [now, now + 90 min] 上（5 min 栅格）max R < θ − h |
/// | 多云 | 其余 |
///
/// 裁定「档位相邻变化」：退出雨的那一格先给多云，下一格才可能晴；雨 → 晴不直接跳。晴 → 雨在栅格 ≤ 晴窗时也不会发生
///（晴要求未来 90 min 都 < θ − h，下一格不可能 ≥ θ + h），所以时刻表里相邻转换总是相邻档。
/// 规格 10.3 的「预报窗 3 h」在判定表里无独立作用（计划附录 B），`ForecastParameters.forecastWindow` 保留给 Live Activity。
public enum WeatherForecaster {

    /// `now` 时刻的天气。`previous` 是上一格的天气（nil = 没有滞回记忆，只按 θ + h 判雨）。
    public static func weather(
        at now: Date,
        previous: Weather?,
        inputs: ForecastInputs,
        s0: Double,
        parameters: ForecastParameters
    ) -> Weather {
        let window = windowSamples(from: now, inputs: inputs, s0: s0, parameters: parameters)
        return classify(window: window, previous: previous, parameters: parameters)
    }

    /// 纯数值的三档判定：`window[0]` 是 R(now)，其余是晴窗内后续栅格点的 R。
    /// 拆出来是为了让滞回与晴窗规则能在不构造输入的情况下单测（例如在 θ 附近注入抖动）。
    public static func classify(window: [Double], previous: Weather?, parameters: ForecastParameters) -> Weather {
        guard let current = window.first else { return .cloudy }
        let enter = parameters.theta + parameters.hysteresis
        let exit = parameters.theta - parameters.hysteresis
        if previous == .rain {
            return current >= exit ? .rain : .cloudy
        }
        if current >= enter { return .rain }
        let peak = window.reduce(-Double.infinity) { Swift.max($0, $1) }
        return peak < exit ? .clear : .cloudy
    }

    /// 从 `start` 到 `end`（含）每 `step` 求值一次，滞回状态沿时间推进，只输出变化点（首点总输出）。
    /// 时刻用 `start + k·step` 生成，不累加，栅格不漂移。`step ≤ 0` 或 `end < start` → 空。
    public static func timeline(
        from start: Date,
        until end: Date,
        step: TimeInterval,
        inputs: ForecastInputs,
        parameters: ForecastParameters
    ) -> [WeatherTransition] {
        guard step > 0, step.isFinite, end >= start else { return [] }
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: parameters)
        var transitions: [WeatherTransition] = []
        var previous: Weather?
        var index = 0
        var t = start
        while t <= end {
            let current = weather(at: t, previous: previous, inputs: inputs, s0: s0, parameters: parameters)
            if current != previous {
                transitions.append(WeatherTransition(at: t, weather: current))
            }
            previous = current
            index += 1
            t = start.addingTimeInterval(Double(index) * step)
        }
        return transitions
    }

    /// 晴窗的栅格采样：now + k·5 min，k = 0…⌊窗长 / 5 min⌋（闭区间，窗长是栅格整数倍时含端点）。
    static func windowSamples(from now: Date, inputs: ForecastInputs, s0: Double, parameters: ForecastParameters) -> [Double] {
        let grid = SceneConstants.Forecast.timelineStep
        let count = max(0, Int((parameters.sunnyMinimumWindow / grid).rounded(.down)))
        return (0...count).map { k in
            TwoProcessModel.resistance(at: now.addingTimeInterval(Double(k) * grid), inputs: inputs, s0: s0, parameters: parameters)
        }
    }
}
