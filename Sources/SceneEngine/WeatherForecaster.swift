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
        let evaluator = TwoProcessModel.Evaluator(inputs: inputs, s0: s0, parameters: parameters)
        let window = windowSamples(from: now, evaluator: evaluator, parameters: parameters)
        return classify(window: window, previous: previous, parameters: parameters)
    }

    /// 纯数值的三档判定：`window[0]` 是 R(now)，其余是晴窗内后续栅格点的 R。
    /// 拆出来是为了让滞回与晴窗规则能在不构造输入的情况下单测（例如在 θ 附近注入抖动）。
    public static func classify(window: [Double], previous: Weather?, parameters: ForecastParameters) -> Weather {
        guard let current = window.first else { return .cloudy }
        return classify(current: current, previous: previous, parameters: parameters) {
            window.reduce(-Double.infinity) { Swift.max($0, $1) }
        }
    }

    /// 同一判定，窗口峰值按需才求：上一格是雨、或 R(now) 已达雨线时判定不看窗口。
    /// `peak` 必须按 k = 0…count 的顺序、从 −∞ 起逐个 `max(累计, 样本)`，与 `classify(window:)` 的归约同序。
    static func classify(current: Double, previous: Weather?, parameters: ForecastParameters, peak: () -> Double) -> Weather {
        let enter = parameters.theta + parameters.hysteresis
        let exit = parameters.theta - parameters.hysteresis
        if previous == .rain {
            return current >= exit ? .rain : .cloudy
        }
        if current >= enter { return .rain }
        return peak() < exit ? .clear : .cloudy
    }

    /// 从 `start` 到 `end`（含）每 `step` 求值一次，滞回状态沿时间推进，只输出变化点（首点总输出）。
    /// 时刻用 `start + k·step` 生成，不累加，栅格不漂移。`step ≤ 0` 或 `end < start` → 空。
    ///
    /// 与逐格调 `weather(at:previous:)` 逐位相同（`ForecastTests` 的逐格重放钉住）。步长等于晴窗栅格（生产唯一的调用）时，
    /// 第 i 点窗口里的第 k 个采样 tᵢ + k·5 min 就是第 i + k 个栅格点：相邻两点的窗口有 18/19 重叠，R 只在每个栅格点求一次。
    /// 共用前逐个核对两种算法得到的时刻逐位相等——起点带亚秒时，同一二进制指数段内整数秒相加是精确的，二者必然相等；
    /// 跨过指数段边界（参考日期起 2^30 秒，2035-01-10）偶有末位不同，那一个采样就退回直接求值。步长不等于栅格时不共用。
    public static func timeline(
        from start: Date,
        until end: Date,
        step: TimeInterval,
        inputs: ForecastInputs,
        parameters: ForecastParameters
    ) -> [WeatherTransition] {
        guard step > 0, step.isFinite, end >= start else { return [] }
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: parameters)
        let evaluator = TwoProcessModel.Evaluator(inputs: inputs, s0: s0, parameters: parameters)
        let grid = SceneConstants.Forecast.timelineStep
        let count = windowCount(parameters: parameters)
        let sharesGrid = step == grid
        var cache: [Double] = []   // cache[j] = R(start + j·step)
        func gridTime(_ index: Int) -> Date {
            start.addingTimeInterval(Double(index) * step)
        }
        func sample(at time: Date, gridIndex index: Int) -> Double {
            guard sharesGrid, time == gridTime(index) else { return evaluator.resistance(at: time) }
            while cache.count <= index {
                cache.append(evaluator.resistance(at: gridTime(cache.count)))
            }
            return cache[index]
        }

        var transitions: [WeatherTransition] = []
        var previous: Weather?
        var index = 0
        var t = start
        while t <= end {
            let point = t
            let first = index
            let current = classify(
                current: sample(at: point.addingTimeInterval(Double(0) * grid), gridIndex: first),
                previous: previous,
                parameters: parameters
            ) {
                var peak = -Double.infinity
                for k in 0...count {
                    peak = Swift.max(peak, sample(at: point.addingTimeInterval(Double(k) * grid), gridIndex: first + k))
                }
                return peak
            }
            if current != previous {
                transitions.append(WeatherTransition(at: t, weather: current))
            }
            previous = current
            index += 1
            t = gridTime(index)
        }
        return transitions
    }

    /// 晴窗的栅格采样：now + k·5 min，k = 0…⌊窗长 / 5 min⌋（闭区间，窗长是栅格整数倍时含端点）。
    static func windowSamples(from now: Date, inputs: ForecastInputs, s0: Double, parameters: ForecastParameters) -> [Double] {
        windowSamples(from: now, evaluator: TwoProcessModel.Evaluator(inputs: inputs, s0: s0, parameters: parameters), parameters: parameters)
    }

    static func windowSamples(from now: Date, evaluator: TwoProcessModel.Evaluator, parameters: ForecastParameters) -> [Double] {
        let grid = SceneConstants.Forecast.timelineStep
        return (0...windowCount(parameters: parameters)).map { k in
            evaluator.resistance(at: now.addingTimeInterval(Double(k) * grid))
        }
    }

    /// 晴窗在 now 之后的栅格点数 ⌊窗长 / 5 min⌋（不含 now 本身）。
    static func windowCount(parameters: ForecastParameters) -> Int {
        max(0, Int((parameters.sunnyMinimumWindow / SceneConstants.Forecast.timelineStep).rounded(.down)))
    }
}
