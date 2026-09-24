import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import SceneEngine

/// 精神预报自评校准（规格 10.3「校准」；阶段 4 计划 Task 11）。
private typealias Calibration = SceneConstants.Forecast.Calibration

/// 网格步长比较的容差：网格点量化到 10⁻⁶，差值只带浮点尾差。
private let stepTolerance = 1e-9

/// 一组参数：规格初值上改 θ / A₁₂ / E₀。
private func parameters(theta: Double, a12: Double, e0: Double) -> ForecastParameters {
    var p = ForecastParameters.initial
    p.theta = theta
    p.a12 = a12
    p.e0 = e0
    return p
}

// MARK: - Spearman

@Suite("ForecastCalibrator：Spearman（中位秩上的 Pearson）")
struct ForecastSpearmanTests {

    @Test("Spearman：无并列时等于秩相关黄金值；并列用中位秩")
    func goldenValues() throws {
        // 无并列：1 − 6Σd² / (n(n² − 1)) = 1 − 6 × 4 / 120 = 0.8。
        let noTies = try #require(ForecastCalibrator.spearman([1, 2, 3, 4, 5], [2, 1, 4, 3, 5]))
        #expect(isApproximatelyEqual(noTies, 0.8, tolerance: 1e-15))
        // 秩只看次序：单调变换不变；完全反向 −1。
        let transformed = try #require(ForecastCalibrator.spearman([1, 2, 3, 4, 5], [20, 10, 400, 30, 5_000]))
        #expect(isApproximatelyEqual(transformed, 0.8, tolerance: 1e-15))
        #expect(ForecastCalibrator.spearman([1, 2, 3, 4], [9, 7, 5, 3]) == -1)

        // 并列：x 的中位秩 [1, 2.5, 2.5, 4]、y 的秩 [1, 3, 2, 4] → 4.5 / √(4.5 × 5) = 3 / √10。
        // Σd² 简式在并列时给 0.95，不是这个值——实现必须是秩上的 Pearson。
        let ties = try #require(ForecastCalibrator.spearman([1, 2, 2, 3], [1, 3, 2, 4]))
        #expect(isApproximatelyEqual(ties, 3 / 10.0.squareRoot(), tolerance: 1e-15))
        #expect(!isApproximatelyEqual(ties, 0.95, tolerance: 1e-3))
        #expect(ForecastCalibrator.midRanks([10, 20, 20, 30, 20]) == [1, 3, 3, 5, 3])
        #expect(ForecastCalibrator.midRanks([3, 1, 2]) == [3, 1, 2])
    }

    @Test("Spearman：一侧零方差返回 nil")
    func zeroVarianceIsNil() {
        #expect(ForecastCalibrator.spearman([1, 2, 3], [4, 4, 4]) == nil)
        #expect(ForecastCalibrator.spearman([5, 5, 5], [1, 2, 3]) == nil)
        #expect(ForecastCalibrator.spearman([1], [1]) == nil)
        #expect(ForecastCalibrator.spearman([], []) == nil)
        // 长度不等、非有限值：不可算。
        #expect(ForecastCalibrator.spearman([1, 2, 3], [1, 2]) == nil)
        #expect(ForecastCalibrator.spearman([1, 2, .nan], [1, 2, 3]) == nil)
    }

    @Test("Spearman：结果与配对的顺序无关（逐位相同）")
    func orderIndependent() throws {
        let ratings: [Double] = [5, 4, 4, 3, 2, 5, 1, 3, 3, 4, 2, 2]
        let weather: [Double] = [0, 0, -1, -1, -2, 0, -2, -1, 0, -1, -2, -1]
        let base = try #require(ForecastCalibrator.spearman(ratings, weather))
        var noise = SplitMix64(state: 7)
        for _ in 0..<20 {
            // Fisher–Yates 洗牌（测试自带的确定性噪声）。
            var order = Array(ratings.indices)
            for index in order.indices.reversed() where index > 0 {
                order.swapAt(index, Int(noise.next() % UInt64(index + 1)))
            }
            let shuffled = try #require(ForecastCalibrator.spearman(order.map { ratings[$0] }, order.map { weather[$0] }))
            #expect(shuffled == base)
        }
    }
}

// MARK: - 天气档

@Suite("ForecastCalibrator：天气档")
struct ForecastWeatherOrdinalTests {

    @Test("天气档：同一输入 θ 降低时雨不减少（单调）；E₀ 升高时同样不减少")
    func ordinalMonotoneInThetaAndE0() throws {
        var user = SyntheticForecastUser(truth: .initial, seed: 11)
        let labels = user.labels(days: 0..<21)
        let thetas = ForecastCalibrator.gridPoints(Calibration.thetaGrid).reversed()
        var changed = 0
        for label in labels {
            let ordinals = try thetas.map { theta in
                var p = ForecastParameters.initial
                p.theta = theta
                return try #require(ForecastCalibrator.weatherOrdinal(label: label, parameters: p))
            }
            #expect(zip(ordinals, ordinals.dropFirst()).allSatisfy { $0 <= $1 }, "θ 从 0.45 降到 0.25，天气档应单调不减：\(ordinals)")
            if Set(ordinals).count > 1 { changed += 1 }
        }
        #expect(changed > labels.count / 4, "至少四分之一的标签在 θ 网格上换档，单调性不是空洞成立")

        let workoutLabels = labels.filter { $0.inputs.lastWorkoutEnd != nil }
        #expect(!workoutLabels.isEmpty)
        for label in workoutLabels {
            let ordinals = try ForecastCalibrator.gridPoints(Calibration.e0Grid).map { e0 in
                var p = ForecastParameters.initial
                p.e0 = e0
                return try #require(ForecastCalibrator.weatherOrdinal(label: label, parameters: p))
            }
            #expect(zip(ordinals, ordinals.dropFirst()).allSatisfy { $0 <= $1 }, "E₀ 从 0 升到 0.4，天气档应单调不减：\(ordinals)")
        }
    }

    @Test("天气档：从起床跑时间线取参考时刻那一档（滞回生效）")
    func ordinalFollowsTimelineWithHysteresis() throws {
        // θ = 0.31（雨进 0.33、出 0.29）：8 h 典型日 13:50 入雨；16:30 R ≈ 0.323 落在滞回带里——无记忆地判是多云，
        // 从起床沿时间线推进仍是雨。
        let p = parameters(theta: 0.31, a12: 0.08, e0: 0.20)
        let inputs = GoldenDay.inputs()
        let reference = GoldenDay.at(day: 0, hour: 16.5)
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: p)
        let r = TwoProcessModel.resistance(at: reference, inputs: inputs, s0: s0, parameters: p)
        #expect(r >= p.theta - p.hysteresis && r < p.theta + p.hysteresis, "前提：16:30 的 R 在滞回带里（\(r)）")
        #expect(WeatherForecaster.weather(at: reference, previous: nil, inputs: inputs, s0: s0, parameters: p) == .cloudy)
        let label = ForecastLabel(referenceTime: reference, rating: 3, inputs: inputs)
        #expect(ForecastCalibrator.weatherOrdinal(label: label, parameters: p) == Weather.rain.rank)
        // 参考时刻落在栅格之间：取之前最后一个栅格点的档。
        let between = ForecastLabel(referenceTime: reference.addingTimeInterval(130), rating: 3, inputs: inputs)
        #expect(ForecastCalibrator.weatherOrdinal(label: between, parameters: p) == Weather.rain.rank)

        // 初值下与黄金算例的时刻表一致：10:00 晴、12:00 多云、20:00 雨。
        let golden = GoldenDay.timeline(inputs)
        for hour in [7.0, 10, 12, 14.5, 16.5, 20, 22] {
            let at = GoldenDay.at(day: 0, hour: hour)
            let expected = try #require(GoldenDay.weather(in: golden, at: at)).rank
            #expect(ForecastCalibrator.weatherOrdinal(label: ForecastLabel(referenceTime: at, rating: 3, inputs: inputs), parameters: .initial) == expected)
        }
        #expect(ForecastCalibrator.weatherOrdinal(label: ForecastLabel(referenceTime: GoldenDay.at(day: 0, hour: 10), rating: 3, inputs: inputs), parameters: .initial) == Weather.clear.rank)

        // 参考时刻早于起床：预报没有定义。
        let early = ForecastLabel(referenceTime: GoldenDay.at(day: 0, hour: 6.5), rating: 3, inputs: inputs)
        #expect(ForecastCalibrator.weatherOrdinal(label: early, parameters: .initial) == nil)
    }
}

// MARK: - 一步

@Suite("ForecastCalibrator：一步（门槛、邻格、并列、确定性）")
struct ForecastCalibrationStepTests {

    /// 标签 day 0–27，运行时刻 day 28 00:00。
    static let now = GoldenDay.at(day: 28, hour: 0)

    static func labels(truth: ForecastParameters, seed: UInt64, days: Range<Int> = 0..<28) -> [ForecastLabel] {
        var user = SyntheticForecastUser(truth: truth, seed: seed)
        return user.labels(days: days)
    }

    @Test("少于 40 条不跑（状态逐位不变）；40 条才跑；窗外与起床前的标签不计")
    func needsFortyUsableLabels() throws {
        let all = Self.labels(truth: parameters(theta: 0.39, a12: 0.14, e0: 0.30), seed: 3)
        try #require(all.count >= 40)
        let state = ForecastCalibrationState.initial

        let short = ForecastCalibrator.step(state: state, labels: Array(all.prefix(39)), now: Self.now)
        #expect(short.run == nil)
        #expect(short.state == state)

        // 39 条有效 + 窗外（参考时刻早于 now − 26 周 1 秒）+ 起床前 + 未来（= now）的各一条：仍不跑。
        let windowStart = Self.now.addingTimeInterval(-Double(ForecastCalibrator.labelWindowWeeks) * 7 * 86_400)
        let oldInputs = ForecastInputs(
            episodes: [], wakeTime: windowStart.addingTimeInterval(-6 * 3_600), habitualWakeSecondsOfDay: 7 * 3_600,
            lastWorkoutEnd: nil, timezoneOffset: GoldenDay.offset, usesSteadyStateStart: true
        )
        let outside = ForecastLabel(referenceTime: windowStart.addingTimeInterval(-1), rating: 2, inputs: oldInputs)
        let beforeWake = ForecastLabel(referenceTime: all[0].inputs.wakeTime.addingTimeInterval(-60), rating: 5, inputs: all[0].inputs)
        let future = ForecastLabel(referenceTime: Self.now, rating: 5, inputs: all[0].inputs)
        let padded = ForecastCalibrator.step(state: state, labels: Array(all.prefix(39)) + [outside, beforeWake, future], now: Self.now)
        #expect(padded.run == nil)
        #expect(padded.state == state)

        let enough = ForecastCalibrator.step(state: state, labels: Array(all.prefix(40)), now: Self.now)
        let run = try #require(enough.run)
        #expect(run.labels == 40)
        #expect(run.ranAt == Self.now)
        #expect(enough.state.lastRunAt == Self.now)
    }

    @Test("距上次不足 28 天不跑；满 28 天照跑")
    func runsAtMostEveryFourWeeks() {
        let labels = Self.labels(truth: parameters(theta: 0.39, a12: 0.14, e0: 0.30), seed: 1)
        let recent = ForecastCalibrationState(parameters: .initial, lastRunAt: Self.now.addingTimeInterval(-27 * 86_400 - 86_399))
        let skipped = ForecastCalibrator.step(state: recent, labels: labels, now: Self.now)
        #expect(skipped.run == nil)
        #expect(skipped.state == recent)

        let due = ForecastCalibrationState(parameters: .initial, lastRunAt: Self.now.addingTimeInterval(-28 * 86_400))
        let ran = ForecastCalibrator.step(state: due, labels: labels, now: Self.now)
        #expect(ran.run != nil)
        #expect(ran.state.lastRunAt == Self.now)
    }

    @Test("每个参数最多移动一步且不出网格")
    func movesAtMostOneStepAndStaysOnGrid() throws {
        // 真值离初值 4 / 3 / 3 格（θ 0.41、A₁₂ 0.14、E₀ 0.35）：一次只挪一格。
        let far = Self.labels(truth: parameters(theta: 0.41, a12: 0.14, e0: 0.35), seed: 5, days: 0..<56)
        let now = GoldenDay.at(day: 56, hour: 0)
        let result = ForecastCalibrator.step(state: .initial, labels: far, now: now)
        let run = try #require(result.run)
        let from = run.from
        let to = run.to
        #expect(abs(to.theta - from.theta) <= Calibration.thetaGrid.step + stepTolerance)
        #expect(abs(to.a12 - from.a12) <= Calibration.a12Grid.step + stepTolerance)
        #expect(abs(to.e0 - from.e0) <= Calibration.e0Grid.step + stepTolerance)
        #expect(isApproximatelyEqual(to.theta, from.theta + 0.02, tolerance: stepTolerance), "θ 朝真值挪了一格：\(to.theta)")
        #expect(to == result.state.parameters)

        // 下角（θ 0.25、A₁₂ 0.04、E₀ 0）上、真值在网格之外更低处：候选只有 8 个，全在网格内，结果不出网格。
        let corner = parameters(theta: 0.25, a12: 0.04, e0: 0)
        let neighbors = ForecastCalibrator.neighbors(of: corner)
        #expect(neighbors.count == 8)
        for candidate in neighbors.map(\.parameters) {
            #expect(Calibration.thetaGrid.range.contains(candidate.theta))
            #expect(Calibration.a12Grid.range.contains(candidate.a12))
            #expect(Calibration.e0Grid.range.contains(candidate.e0))
        }
        let below = Self.labels(truth: parameters(theta: 0.21, a12: 0.02, e0: 0), seed: 6)
        let clamped = ForecastCalibrator.step(state: ForecastCalibrationState(parameters: corner, lastRunAt: nil), labels: below, now: Self.now)
        let moved = clamped.state.parameters
        #expect(Calibration.thetaGrid.range.contains(moved.theta))
        #expect(Calibration.a12Grid.range.contains(moved.a12))
        #expect(Calibration.e0Grid.range.contains(moved.e0))

        // 上角同样 8 个；内部 27 个，偏移总格数 0…3。
        let top = parameters(theta: 0.45, a12: 0.16, e0: 0.4)
        #expect(ForecastCalibrator.neighbors(of: top).count == 8)
        #expect(ForecastCalibrator.neighbors(of: top).allSatisfy { $0.parameters.theta <= 0.45 && $0.parameters.a12 <= 0.16 && $0.parameters.e0 <= 0.4 })
        let interior = ForecastCalibrator.neighbors(of: .initial)
        #expect(interior.count == 27)
        #expect(interior.filter { $0.steps == 0 }.map(\.parameters) == [.initial])
        #expect(interior.map(\.steps).max() == 3)
    }

    @Test("并列保持当前参数")
    func tieKeepsCurrent() throws {
        // 20 条「睡足 8 h、10:00、自评 5」（邻格上都是晴）+ 20 条「只睡 3 h、22:30、自评 1」（邻格上都是雨）：
        // 27 个候选的天气档逐条相同，ρ 全等（= 1），保持当前。
        let rested = GoldenDay.inputs()
        let deprived = GoldenDay.inputs(lastNightHours: 3)
        let labels = (0..<20).map { _ in ForecastLabel(referenceTime: GoldenDay.at(day: 0, hour: 10), rating: 5, inputs: rested) }
            + (0..<20).map { _ in ForecastLabel(referenceTime: GoldenDay.at(day: 0, hour: 22.5), rating: 1, inputs: deprived) }
        let ordinalSets = Set(ForecastCalibrator.neighbors(of: .initial).map { candidate in
            labels.map { ForecastCalibrator.weatherOrdinal(label: $0, parameters: candidate.parameters) }
        })
        try #require(ordinalSets.count == 1, "前提：邻格上天气档逐条相同")

        let result = ForecastCalibrator.step(state: .initial, labels: labels, now: Self.now)
        let run = try #require(result.run)
        #expect(run.to == run.from)
        #expect(result.state.parameters == .initial)
        #expect(run.rhoFrom == 1 && run.rhoTo == 1)
        #expect(result.state.lastRunAt == Self.now, "跑过就记时刻，即使没动")

        // 自评全相同：ρ 处处不可算，保持当前。
        let flat = labels.map { ForecastLabel(referenceTime: $0.referenceTime, rating: 3, inputs: $0.inputs) }
        let flatResult = ForecastCalibrator.step(state: .initial, labels: flat, now: Self.now)
        let flatRun = try #require(flatResult.run)
        #expect(flatRun.to == flatRun.from && flatRun.rhoFrom == nil && flatRun.rhoTo == nil)
    }

    @Test("选择：严格更大才移动；最大者并列取移动格数少者，再按 (θ, A₁₂, E₀) 字典序；当前不可算按 0")
    func selectionRules() {
        let current = ForecastParameters.initial
        let upTheta = parameters(theta: 0.35, a12: 0.08, e0: 0.20)
        let downTheta = parameters(theta: 0.31, a12: 0.08, e0: 0.20)
        let twoSteps = parameters(theta: 0.35, a12: 0.10, e0: 0.20)

        // 只比当前高出容差之内：不动。
        let within = ForecastCalibrator.select(current: current, rhoCurrent: 0.5, evaluated: [(upTheta, 0.5 + 1e-12, 1)])
        #expect(within.parameters == current && within.rho == 0.5)
        // 最大者并列（容差之内）：移动格数少者。
        let fewer = ForecastCalibrator.select(current: current, rhoCurrent: 0.5, evaluated: [(twoSteps, 0.7 + 5e-10, 2), (upTheta, 0.7, 1)])
        #expect(fewer.parameters == upTheta)
        // 格数也相同：θ 小者。
        let lexicographic = ForecastCalibrator.select(current: current, rhoCurrent: 0.5, evaluated: [(upTheta, 0.7, 1), (downTheta, 0.7, 1)])
        #expect(lexicographic.parameters == downTheta && lexicographic.rho == 0.7)
        // 严格更大：移动。
        let better = ForecastCalibrator.select(current: current, rhoCurrent: 0.5, evaluated: [(upTheta, 0.6, 1), (twoSteps, 0.55, 2)])
        #expect(better.parameters == upTheta)
        // 当前 ρ 不可算：只移向正相关。
        #expect(ForecastCalibrator.select(current: current, rhoCurrent: nil, evaluated: [(upTheta, -0.2, 1)]).parameters == current)
        #expect(ForecastCalibrator.select(current: current, rhoCurrent: nil, evaluated: [(upTheta, 0.1, 1)]).parameters == upTheta)
        // 没有可算的候选：不动。
        #expect(ForecastCalibrator.select(current: current, rhoCurrent: 0.3, evaluated: []).parameters == current)
    }

    @Test("τ、φ₂₄、W 前后不变：只有 θ / A₁₂ / E₀ 会动")
    func onlyCalibratedFieldsMove() throws {
        let labels = Self.labels(truth: parameters(theta: 0.39, a12: 0.14, e0: 0.30), seed: 2)
        let run = try #require(ForecastCalibrator.step(state: .initial, labels: labels, now: Self.now).run)
        #expect(run.to != run.from, "前提：这一步动了参数")
        let initial = ForecastParameters.initial
        let to = run.to
        #expect(to.tauRiseHours == initial.tauRiseHours && to.tauDecayHours == initial.tauDecayHours)
        #expect(to.a24 == initial.a24 && to.phi12OffsetHours == initial.phi12OffsetHours)
        #expect(to.w0 == initial.w0 && to.tauWHours == initial.tauWHours && to.tauEMinutes == initial.tauEMinutes)
        #expect(to.hysteresis == initial.hysteresis)
        #expect(to.sunnyMinimumWindow == initial.sunnyMinimumWindow && to.forecastWindow == initial.forecastWindow)
        var reverted = to
        reverted.theta = run.from.theta
        reverted.a12 = run.from.a12
        reverted.e0 = run.from.e0
        #expect(reverted == run.from)
        // 规格表的初值不动。
        #expect(ForecastParameters.initial.theta == SceneConstants.Forecast.theta)
        #expect(ForecastParameters.initial.a12 == SceneConstants.Forecast.a12)
        #expect(ForecastParameters.initial.e0 == SceneConstants.Forecast.e0)
    }

    @Test("确定性：同样输入两次逐位相同；标签顺序不影响结果")
    func deterministicAndOrderFree() throws {
        let labels = Self.labels(truth: parameters(theta: 0.39, a12: 0.14, e0: 0.30), seed: 4)
        let first = ForecastCalibrator.step(state: .initial, labels: labels, now: Self.now)
        let second = ForecastCalibrator.step(state: .initial, labels: labels, now: Self.now)
        #expect(first.state == second.state && first.run == second.run)
        let reversed = ForecastCalibrator.step(state: .initial, labels: labels.reversed(), now: Self.now)
        #expect(reversed.state == first.state && reversed.run == first.run)
    }

    @Test("网格：初值在网格上；网格点逐位等于十进制字面量")
    func gridPointsAreDecimalLiterals() {
        let thetas = ForecastCalibrator.gridPoints(Calibration.thetaGrid)
        let a12s = ForecastCalibrator.gridPoints(Calibration.a12Grid)
        let e0s = ForecastCalibrator.gridPoints(Calibration.e0Grid)
        #expect(thetas == [0.25, 0.27, 0.29, 0.31, 0.33, 0.35, 0.37, 0.39, 0.41, 0.43, 0.45])
        #expect(a12s == [0.04, 0.06, 0.08, 0.10, 0.12, 0.14, 0.16])
        #expect(e0s == [0, 0.05, 0.10, 0.15, 0.20, 0.25, 0.30, 0.35, 0.40])
        #expect(thetas.contains(ForecastParameters.initial.theta))
        #expect(a12s.contains(ForecastParameters.initial.a12))
        #expect(e0s.contains(ForecastParameters.initial.e0))
    }
}

// MARK: - 合成用户上的收敛

/// 有真实标注前只在合成数据上验证（`SyntheticForecastUser`）：已知真参数的用户按两过程模型出天气档、自评带噪声（四分之一的
/// 自评偏一分），每 28 天跑一次校准（标签累积，26 周窗）。每天约 2.2 条标签，第 1 轮约 60 条。
///
/// 慢测试门控（`TestSupport.SlowTests`）：默认套件每条只跑种子 1（缩小版，同一断言；「朝真值收敛」只跑到第 3 轮——断言从第 3 轮起
/// 生效）；`DV_SLOW_TESTS=1` 跑种子 1、2、3 与完整轮数。
@Suite("ForecastCalibrator：合成用户上的多轮校准")
struct ForecastCalibrationConvergenceTests {

    /// 完整版的种子；缩小版只取第一个。
    static let seeds: [UInt64] = [1, 2, 3]

    /// 每 28 天一轮，返回每轮之后的参数。
    static func simulate(truth: ForecastParameters, seed: UInt64, rounds: Int) -> [ForecastParameters] {
        var user = SyntheticForecastUser(truth: truth, seed: seed)
        var labels: [ForecastLabel] = []
        var state = ForecastCalibrationState.initial
        var trajectory: [ForecastParameters] = []
        for round in 1...rounds {
            labels += user.labels(days: ((round - 1) * 28)..<(round * 28))
            state = ForecastCalibrator.step(state: state, labels: labels, now: GoldenDay.at(day: round * 28, hour: 0)).state
            trajectory.append(state.parameters)
        }
        return trajectory
    }

    @Test("缩小版（种子 1、3 轮）：按已知 θ*、A₁₂* 生成的合成标签，第 3 轮落到真值的邻格内，每轮只朝真值挪")
    func convergesTowardTruthQuick() {
        Self.convergesTowardTruth(seed: Self.seeds[0], rounds: 3)
    }

    @Test(
        "按已知 θ*、A₁₂* 生成的合成标签：多轮后落到真值的邻格内（θ / A₁₂ 每轮只朝真值挪、不越过、不回头）",
        .slowGate, arguments: ForecastCalibrationConvergenceTests.seeds
    )
    func convergesTowardTruth(seed: UInt64) {
        Self.convergesTowardTruth(seed: seed, rounds: 4)
    }

    /// `rounds` ≥ 3：第 3 轮起的邻格断言至少要看到第 3 轮。
    static func convergesTowardTruth(seed: UInt64, rounds: Int) {
        // 真值比初值高 3 / 3 / 2 格。
        let truth = parameters(theta: 0.39, a12: 0.14, e0: 0.30)
        let trajectory = Self.simulate(truth: truth, seed: seed, rounds: rounds)
        let path = [ForecastParameters.initial] + trajectory
        for (previous, next) in zip(path, path.dropFirst()) {
            let dTheta = next.theta - previous.theta
            let dA12 = next.a12 - previous.a12
            #expect(isApproximatelyEqual(dTheta, 0, tolerance: stepTolerance) || isApproximatelyEqual(dTheta, 0.02, tolerance: stepTolerance),
                    "θ 每轮只朝真值挪 0 或 1 格：\(path.map(\.theta))")
            #expect(isApproximatelyEqual(dA12, 0, tolerance: stepTolerance) || isApproximatelyEqual(dA12, 0.02, tolerance: stepTolerance),
                    "A₁₂ 每轮只朝真值挪 0 或 1 格：\(path.map(\.a12))")
            #expect(next.theta <= truth.theta + stepTolerance && next.a12 <= truth.a12 + stepTolerance, "不越过真值")
        }
        // 第 3 轮（约 185 条）起三个参数都在真值邻格内，且不再离开。
        for parameters in trajectory.dropFirst(2) {
            #expect(abs(parameters.theta - truth.theta) <= 0.02 + stepTolerance, "θ 轨迹 \(trajectory.map(\.theta))")
            #expect(abs(parameters.a12 - truth.a12) <= 0.02 + stepTolerance, "A₁₂ 轨迹 \(trajectory.map(\.a12))")
            #expect(abs(parameters.e0 - truth.e0) <= 0.05 + stepTolerance, "E₀ 轨迹 \(trajectory.map(\.e0))")
        }
    }

    @Test("缩小版（种子 1）：真值在初值下方，θ 不越过真值，第 5 轮起 θ 与 A₁₂ 落在真值邻格内")
    func convergesDownwardQuick() throws {
        try Self.convergesDownward(seed: Self.seeds[0])
    }

    @Test(
        "真值在初值下方（θ* 0.27、A₁₂* 0.04）：θ 不越过真值，第 5 轮起 θ 与 A₁₂ 落在真值邻格内",
        .slowGate, arguments: ForecastCalibrationConvergenceTests.seeds
    )
    func convergesDownward(seed: UInt64) throws {
        try Self.convergesDownward(seed: seed)
    }

    static func convergesDownward(seed: UInt64) throws {
        // 雨多的用户起点 ρ 低（≈ 0.3）：约 60 条时第一步可能先走错一格（种子 3），攒到约 300 条后稳定在真值邻格。
        // E₀ 在这组真值下几乎识别不出（雨档占多数，运动后回落很少改变档位），不断言。
        let truth = parameters(theta: 0.27, a12: 0.04, e0: 0.10)
        let trajectory = Self.simulate(truth: truth, seed: seed, rounds: 5)
        #expect(trajectory.allSatisfy { $0.theta >= truth.theta - stepTolerance }, "θ 轨迹 \(trajectory.map(\.theta))")
        let last = try #require(trajectory.last)
        #expect(abs(last.theta - truth.theta) <= 0.02 + stepTolerance, "θ 轨迹 \(trajectory.map(\.theta))")
        #expect(abs(last.a12 - truth.a12) <= 0.02 + stepTolerance, "A₁₂ 轨迹 \(trajectory.map(\.a12))")
    }
}

// MARK: - 编码

@Suite("ForecastCalibrator：值类型的 Codable 往返")
struct ForecastCalibrationCodableTests {

    @Test("标签、运行记录、状态经规范 JSON 往返后 ==（可选字段缺席也解得开）")
    func roundTrips() throws {
        let withWorkout = GoldenDay.inputs(workoutEnd: GoldenDay.at(day: 0, hour: 9))
        for label in [
            ForecastLabel(referenceTime: GoldenDay.at(day: 0, hour: 10.5), rating: 4, inputs: GoldenDay.inputs()),
            ForecastLabel(referenceTime: GoldenDay.at(day: 0, hour: 10.5), rating: 2, inputs: withWorkout),
        ] {
            #expect(try CanonicalJSON.decode(ForecastLabel.self, from: CanonicalJSON.encode(label)) == label)
        }
        let run = ForecastCalibrationRun(
            ranAt: GoldenDay.at(day: 28, hour: 0), labels: 62, from: .initial,
            to: parameters(theta: 0.35, a12: 0.10, e0: 0.20), rhoFrom: nil, rhoTo: 0.43
        )
        #expect(try CanonicalJSON.decode(ForecastCalibrationRun.self, from: CanonicalJSON.encode(run)) == run)
        for state in [ForecastCalibrationState.initial, ForecastCalibrationState(parameters: run.to, lastRunAt: run.ranAt)] {
            let data = try CanonicalJSON.encode(state)
            #expect(try CanonicalJSON.decode(ForecastCalibrationState.self, from: data) == state)
            #expect(try CanonicalJSON.encode(state) == data, "同一状态两次编码逐字节相同")
        }
        #expect(ForecastCalibrationState.initial.parameters == .initial && ForecastCalibrationState.initial.lastRunAt == nil)
    }
}
