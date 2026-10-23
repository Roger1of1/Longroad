import Foundation

/// 精神预报的标签校准（规格 10.3「校准」；阶段 3 附录 A「例程阶段 4」；阶段 4 计划 Task 11；阶段 7 Task 26 扩到四维、30 条启用）。
/// 纯函数、确定性：同样的状态、标签与时刻，结果逐位相同；不读墙钟，时刻由调用方（周任务）传入。
///
/// **Labels**: only `.energy` labels, i.e. answers to the declared energy question in check-ins (SceneEngine 3.7.0, research handoff
/// LP2; `trainsEnergyForecast`). Feeling, session-rating, unrecoverable legacy and unrecognized labels are ignored, so no
/// calibration step from 3.7.0 on learns from another target (personal parameters stored before 3.7.0 are kept as they are). The
/// weekly job (`ForecastCalibrationJob`) gathers the labels and applies the check-in overwrite; this type only sees `ForecastLabel`.
///
/// **目标**：ρ(标签, −天气档)，Spearman（并列取中位秩，再对秩做 Pearson）——雨越多标签越低时最大。
/// 相关的对象是**参考时刻的天气档**（晴 0 / 多云 1 / 雨 2），不是连续的 R：R(t) = S + C + W + E + D 与 θ 无关，拿 R 算相关时 θ
/// 不可识别；天气档同时依赖 θ、A₁₂、E₀_general、κ。天气档从起床按候选参数跑 `WeatherForecaster.timeline`、取参考时刻生效的那一档，
/// 滞回由此与场景里画的一致（不是对参考时刻单点无记忆地判）。
///
/// **一步**（`step`）：
/// 1. 距上次运行 < 4 周（`Calibration.intervalWeeks`）→ 不跑。
/// 2. 有效标签 = 参考时刻在 [now − 26 周, now) 内、且在起床之后（天气档有定义）。< 30 条（`minimumLabels`）→ 不跑，状态逐位不变。
///    Only `.energy` labels are considered (3.7.0); other outcomes neither count towards the 30 nor enter the objective.
/// 3. 候选 = θ、A₁₂、E₀_general、κ 各取 {当前 − 1 格, 当前, 当前 + 1 格} ∩ 网格的组合（≤ 3⁴ = 81 个；`maxStepsPerRun`）；
///    τ、φ、W、长或高强度 E₀、h、窗口不参与。κ 的网格是列表 {0, 0.003, 0.006, 0.012}，按下标移一格。
/// 4. 取 ρ 最大者；比当前的 ρ 严格更大（超过 `objectiveTolerance`）才移动，并列保持当前；最大者并列时取移动总格数少者，
///    再按 (θ, A₁₂, E₀_general, κ) 字典序取小。ρ 不可算（天气档或标签在有效标签上没有变化）的候选不选；当前的 ρ 不可算时按 0 比较——
///    从一个说不出高低的参数出发，只移向正相关的组合。
/// 5. 跑了就记 `lastRunAt = now` 并出一条运行记录（没动参数时 from == to），下一次至少 4 周后。
public enum ForecastCalibrator {

    private typealias Calibration = SceneConstants.Forecast.Calibration
    private static let secondsPerWeek: TimeInterval = 7 * 86_400

    /// 标签窗（周）：`SceneConstants.Forecast.Calibration.labelWindowWeeks`。
    public static let labelWindowWeeks = Calibration.labelWindowWeeks

    // MARK: - 天气档

    /// 参考时刻生效的天气档（`Weather.rank`：晴 0 / 多云 1 / 雨 2）：从起床用 `parameters` 跑 5 分钟栅格的时刻表，取最后一个
    /// 不晚于参考时刻的转换。参考时刻早于起床（预报只定义在起床之后）→ nil。
    public static func weatherOrdinal(label: ForecastLabel, parameters: ForecastParameters) -> Int? {
        guard hasDefinedWeather(label) else { return nil }
        let transitions = WeatherForecaster.timeline(
            from: label.inputs.wakeTime, until: label.referenceTime,
            step: SceneConstants.Forecast.timelineStep, inputs: label.inputs, parameters: parameters
        )
        return transitions.last?.weather.rank
    }

    /// Whether a label may calibrate or score the energy forecast: only declared energy answers (3.7.0, LP2).
    public static func trainsEnergyForecast(_ label: ForecastLabel) -> Bool {
        label.outcome == .energy
    }

    /// 天气档是否有定义：参考时刻不早于起床。与参数无关——有效标签集合对所有候选相同。
    static func hasDefinedWeather(_ label: ForecastLabel) -> Bool {
        label.referenceTime >= label.inputs.wakeTime
    }

    // MARK: - Spearman

    /// Spearman 秩相关：两列各取中位秩（并列取它们秩的平均，1 起），再对秩做 Pearson。长度不等、含非有限值或任一侧零方差 → nil。
    ///
    /// 中位秩都是半整数，均值恒为 (n + 1)/2，离差积是四分之一的整数倍：协方差与两个方差的和在 Double 里是精确的，
    /// 结果与输入顺序无关（逐位），只有最后的开方与除法各舍入一次。钳到 [−1, 1]。
    public static func spearman(_ x: [Double], _ y: [Double]) -> Double? {
        guard x.count == y.count, x.allSatisfy(\.isFinite), y.allSatisfy(\.isFinite) else { return nil }
        let rx = midRanks(x)
        let ry = midRanks(y)
        let mean = Double(x.count + 1) / 2
        var covariance = 0.0
        var varianceX = 0.0
        var varianceY = 0.0
        for index in rx.indices {
            let dx = rx[index] - mean
            let dy = ry[index] - mean
            covariance += dx * dy
            varianceX += dx * dx
            varianceY += dy * dy
        }
        guard varianceX > 0, varianceY > 0 else { return nil }
        let rho = covariance / (varianceX * varianceY).squareRoot()
        return Swift.min(1, Swift.max(-1, rho))
    }

    /// 中位秩（1 起）：按值升序排（同值按下标，结果与此无关），每组并列取它们秩的平均。
    static func midRanks(_ values: [Double]) -> [Double] {
        let order = values.indices.sorted { lhs, rhs in
            values[lhs] != values[rhs] ? values[lhs] < values[rhs] : lhs < rhs
        }
        var ranks = [Double](repeating: 0, count: values.count)
        var start = 0
        while start < order.count {
            var end = start
            while end + 1 < order.count, values[order[end + 1]] == values[order[start]] {
                end += 1
            }
            let rank = Double(start + end + 2) / 2
            for position in start...end {
                ranks[order[position]] = rank
            }
            start = end + 1
        }
        return ranks
    }

    // MARK: - 目标

    /// ρ(自评, −天气档)：只用天气档有定义的标签。可算的对少于 2 或任一侧没有变化 → nil。
    public static func objective(labels: [ForecastLabel], parameters: ForecastParameters) -> Double? {
        var ratings: [Double] = []
        var weather: [Double] = []
        ratings.reserveCapacity(labels.count)
        weather.reserveCapacity(labels.count)
        for label in labels {
            guard let ordinal = weatherOrdinal(label: label, parameters: parameters) else { continue }
            ratings.append(Double(label.rating))
            weather.append(-Double(ordinal))
        }
        return spearman(ratings, weather)
    }

    // MARK: - 一步

    /// 一次校准（类型注释第 1–5 条）。不跑时返回原状态（逐位不变）与 nil。
    public static func step(
        state: ForecastCalibrationState, labels: [ForecastLabel], now: Date
    ) -> (state: ForecastCalibrationState, run: ForecastCalibrationRun?) {
        if let last = state.lastRunAt, now.timeIntervalSince(last) < Double(Calibration.intervalWeeks) * secondsPerWeek {
            return (state, nil)
        }
        let windowStart = now.addingTimeInterval(-Double(labelWindowWeeks) * secondsPerWeek)
        let usable = labels.filter {
            trainsEnergyForecast($0) && $0.referenceTime >= windowStart && $0.referenceTime < now && hasDefinedWeather($0)
        }
        guard usable.count >= Calibration.minimumLabels else { return (state, nil) }

        let current = state.parameters
        let rhoFrom = objective(labels: usable, parameters: current)
        var evaluated: [Candidate] = []
        for candidate in neighbors(of: current) where candidate.steps > 0 {
            guard let rho = objective(labels: usable, parameters: candidate.parameters) else { continue }
            evaluated.append((candidate.parameters, rho, candidate.steps))
        }
        let chosen = select(current: current, rhoCurrent: rhoFrom, evaluated: evaluated)

        var next = state
        next.parameters = chosen.parameters
        next.lastRunAt = now
        let run = ForecastCalibrationRun(
            ranAt: now, labels: usable.count, from: current, to: chosen.parameters, rhoFrom: rhoFrom, rhoTo: chosen.rho
        )
        return (next, run)
    }

    /// 一个可算 ρ 的非当前候选：参数、ρ、离当前的总格数（≥ 1）。
    typealias Candidate = (parameters: ForecastParameters, rho: Double, steps: Int)

    /// 选择（类型注释第 4 条）：最大 ρ 超过当前 ρ（不可算按 0）加容差才移动，否则保持当前（连同当前的 ρ）；
    /// 与最大者相差不超过容差的都算并列，取移动总格数少者，再按 (θ, A₁₂, E₀) 字典序取小。
    static func select(
        current: ForecastParameters, rhoCurrent: Double?, evaluated: [Candidate]
    ) -> (parameters: ForecastParameters, rho: Double?) {
        let tolerance = Calibration.objectiveTolerance
        guard let best = evaluated.map(\.rho).max(), best > (rhoCurrent ?? 0) + tolerance else {
            return (current, rhoCurrent)
        }
        let top = evaluated.filter { $0.rho >= best - tolerance }
        guard let pick = top.min(by: isPreferred) else { return (current, rhoCurrent) }
        return (pick.parameters, pick.rho)
    }

    /// 并列时的次序：移动总格数少者优先，再按 (θ, A₁₂, E₀_general, κ) 字典序取小。
    private static func isPreferred(_ lhs: Candidate, _ rhs: Candidate) -> Bool {
        if lhs.steps != rhs.steps { return lhs.steps < rhs.steps }
        let left = (lhs.parameters.theta, lhs.parameters.a12, lhs.parameters.e0General, lhs.parameters.sleepDebtKappa)
        let right = (rhs.parameters.theta, rhs.parameters.a12, rhs.parameters.e0General, rhs.parameters.sleepDebtKappa)
        return left < right
    }

    // MARK: - 邻格

    /// 当前参数的邻格候选（含当前本身，`steps == 0`）：θ、A₁₂、E₀_general、κ 各取偏移 −k…k（k = `maxStepsPerRun`）落在网格内的值，
    /// `steps` = 四个偏移的绝对值之和（≤ 3⁴ = 81 个候选）。其余字段原样。
    static func neighbors(of parameters: ForecastParameters) -> [(parameters: ForecastParameters, steps: Int)] {
        let thetas = axis(parameters.theta, points: gridPoints(Calibration.thetaGrid))
        let a12s = axis(parameters.a12, points: gridPoints(Calibration.a12Grid))
        let e0s = axis(parameters.e0General, points: gridPoints(Calibration.e0GeneralGrid))
        let kappas = axis(parameters.sleepDebtKappa, points: Calibration.kappaGrid)
        var result: [(parameters: ForecastParameters, steps: Int)] = []
        for theta in thetas {
            for a12 in a12s {
                for e0 in e0s {
                    for kappa in kappas {
                        var candidate = parameters
                        candidate.theta = theta.value
                        candidate.a12 = a12.value
                        candidate.e0General = e0.value
                        candidate.sleepDebtKappa = kappa.value
                        result.append((candidate, abs(theta.offset) + abs(a12.offset) + abs(e0.offset) + abs(kappa.offset)))
                    }
                }
            }
        }
        return result
    }

    /// 一个参数轴上的候选：偏移 0 = 当前值原样（逐位不变）；偏移 ±j（1 ≤ j ≤ `maxStepsPerRun`）= 网格上第（最近下标 ± j）格，
    /// 出网格的丢弃。当前值由初值与此前的移动而来，总在网格上（`ForecastCalibratorTests` 钉住初值在网格上）；离最近格点超过相邻两格
    /// 最小间距的一半（不在网格上，只可能是跨版本的坏状态）时这一轴不动。
    static func axis(_ value: Double, points: [Double]) -> [(value: Double, offset: Int)] {
        var result: [(value: Double, offset: Int)] = [(value, 0)]
        guard value.isFinite, let index = points.indices.min(by: { abs(points[$0] - value) < abs(points[$1] - value) }) else {
            return result
        }
        let gaps = zip(points, points.dropFirst()).map { $1 - $0 }
        if let smallest = gaps.min(), abs(points[index] - value) > smallest / 2 { return result }
        let reach = Calibration.maxStepsPerRun
        for offset in -reach...reach where offset != 0 {
            let target = index + offset
            guard points.indices.contains(target) else { continue }
            result.append((points[target], offset))
        }
        return result
    }

    /// 闭区间网格：第 i 点 = 下界 + i × 步，按下标生成（不累加步长）、量化到 10⁻⁶（`Calibration.gridScale`），再加 0 把 −0 归成 +0
    ///（负下界的网格经过 0 时编码与比较都只有一个 0）。
    static func gridPoints(_ grid: (range: ClosedRange<Double>, step: Double)) -> [Double] {
        guard grid.step > 0 else { return [grid.range.lowerBound] }
        let count = Int(((grid.range.upperBound - grid.range.lowerBound) / grid.step).rounded()) + 1
        return (0..<count).map { index in
            ((grid.range.lowerBound + Double(index) * grid.step) * Calibration.gridScale).rounded() / Calibration.gridScale + 0
        }
    }
}
