import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import SceneEngine

/// 精神预报标签校准（规格 10.3「校准」；阶段 4 计划 Task 11；阶段 7 Task 26 扩到四维、30 条启用）。
private typealias Calibration = SceneConstants.Forecast.Calibration

/// 网格步长比较的容差：网格点量化到 10⁻⁶，差值只带浮点尾差。
private let stepTolerance = 1e-9

/// 一组参数：规格初值上改 θ / A₁₂ / 一般锻炼 E₀ / κ。
private func parameters(theta: Double, a12: Double, e0: Double, kappa: Double = SceneConstants.Forecast.SleepDebt.kappa) -> ForecastParameters {
    var p = ForecastParameters.initial
    p.theta = theta
    p.a12 = a12
    p.e0General = e0
    p.sleepDebtKappa = kappa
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

    @Test("天气档：同一输入 θ 降低时雨不减少（单调）；一般锻炼 E₀ 升高、κ 升高时同样不减少")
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

        let workoutLabels = labels.filter { $0.inputs.lastWorkoutEnd != nil && $0.inputs.lastWorkoutIntensity != .longOrHard }
        #expect(!workoutLabels.isEmpty)
        var e0Changed = 0
        for label in workoutLabels {
            let ordinals = try ForecastCalibrator.gridPoints(Calibration.e0GeneralGrid).map { e0 in
                var p = ForecastParameters.initial
                p.e0General = e0
                return try #require(ForecastCalibrator.weatherOrdinal(label: label, parameters: p))
            }
            #expect(zip(ordinals, ordinals.dropFirst()).allSatisfy { $0 <= $1 }, "一般锻炼 E₀ 从 −0.2 升到 0.4，天气档应单调不减：\(ordinals)")
            if Set(ordinals).count > 1 { e0Changed += 1 }
        }
        #expect(e0Changed > 0, "一般锻炼 E₀ 的网格确实能改档")
        // κ：D ≥ 0，κ 越大 R 越高。
        var kappaChanged = 0
        for label in labels {
            let ordinals = try Calibration.kappaGrid.map { kappa in
                var p = ForecastParameters.initial
                p.sleepDebtKappa = kappa
                return try #require(ForecastCalibrator.weatherOrdinal(label: label, parameters: p))
            }
            #expect(zip(ordinals, ordinals.dropFirst()).allSatisfy { $0 <= $1 }, "κ 从 0 升到 0.012，天气档应单调不减：\(ordinals)")
            if Set(ordinals).count > 1 { kappaChanged += 1 }
        }
        #expect(kappaChanged > 0, "κ 的网格确实能改档")
    }

    @Test("天气档：从起床跑时间线取参考时刻那一档（滞回生效）")
    func ordinalFollowsTimelineWithHysteresis() throws {
        // θ = 0.31（雨进 0.33、出 0.29）：8 h 典型日 13:50 入雨；16:30 R ≈ 0.323 落在滞回带里——无记忆地判是多云，
        // 从起床沿时间线推进仍是雨。
        let p = parameters(theta: 0.31, a12: 0.08, e0: 0)
        let inputs = GoldenDay.inputs()
        let reference = GoldenDay.at(day: 0, hour: 16.5)
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: p)
        let r = TwoProcessModel.resistance(at: reference, inputs: inputs, s0: s0, parameters: p)
        #expect(r >= p.theta - p.hysteresis && r < p.theta + p.hysteresis, "前提：16:30 的 R 在滞回带里（\(r)）")
        #expect(WeatherForecaster.weather(at: reference, previous: nil, inputs: inputs, s0: s0, parameters: p) == .cloudy)
        let label = ForecastLabel(outcome: .energy, referenceTime: reference, rating: 3, inputs: inputs)
        #expect(ForecastCalibrator.weatherOrdinal(label: label, parameters: p) == Weather.rain.rank)
        // 参考时刻落在栅格之间：取之前最后一个栅格点的档。
        let between = ForecastLabel(outcome: .energy, referenceTime: reference.addingTimeInterval(130), rating: 3, inputs: inputs)
        #expect(ForecastCalibrator.weatherOrdinal(label: between, parameters: p) == Weather.rain.rank)

        // 初值下与黄金算例的时刻表一致：10:00 晴、12:00 多云、20:00 雨。
        let golden = GoldenDay.timeline(inputs)
        for hour in [7.0, 10, 12, 14.5, 16.5, 20, 22] {
            let at = GoldenDay.at(day: 0, hour: hour)
            let expected = try #require(GoldenDay.weather(in: golden, at: at)).rank
            #expect(ForecastCalibrator.weatherOrdinal(label: ForecastLabel(outcome: .energy, referenceTime: at, rating: 3, inputs: inputs), parameters: .initial) == expected)
        }
        #expect(ForecastCalibrator.weatherOrdinal(label: ForecastLabel(outcome: .energy, referenceTime: GoldenDay.at(day: 0, hour: 10), rating: 3, inputs: inputs), parameters: .initial) == Weather.clear.rank)

        // 参考时刻早于起床：预报没有定义。
        let early = ForecastLabel(outcome: .energy, referenceTime: GoldenDay.at(day: 0, hour: 6.5), rating: 3, inputs: inputs)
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

    @Test("校准 < 30 条 → 初值（状态逐位不变）；30 条才跑；窗外与起床前的标签不计")
    func needsThirtyUsableLabels() throws {
        let all = Self.labels(truth: parameters(theta: 0.39, a12: 0.14, e0: 0.30), seed: 3)
        try #require(all.count >= 30)
        let state = ForecastCalibrationState.initial
        #expect(Calibration.minimumLabels == 30)

        let short = ForecastCalibrator.step(state: state, labels: Array(all.prefix(29)), now: Self.now)
        #expect(short.run == nil)
        #expect(short.state == state)

        // 29 条有效 + 窗外（参考时刻早于 now − 26 周 1 秒）+ 起床前 + 未来（= now）的各一条：仍不跑。
        let windowStart = Self.now.addingTimeInterval(-Double(ForecastCalibrator.labelWindowWeeks) * 7 * 86_400)
        let oldInputs = ForecastInputs(
            episodes: [], wakeTime: windowStart.addingTimeInterval(-6 * 3_600), habitualWakeSecondsOfDay: 7 * 3_600,
            lastWorkoutEnd: nil, timezoneOffset: GoldenDay.offset, usesSteadyStateStart: true
        )
        let outside = ForecastLabel(outcome: .energy, referenceTime: windowStart.addingTimeInterval(-1), rating: 2, inputs: oldInputs)
        let beforeWake = ForecastLabel(outcome: .energy, referenceTime: all[0].inputs.wakeTime.addingTimeInterval(-60), rating: 5, inputs: all[0].inputs)
        let future = ForecastLabel(outcome: .energy, referenceTime: Self.now, rating: 5, inputs: all[0].inputs)
        let padded = ForecastCalibrator.step(state: state, labels: Array(all.prefix(29)) + [outside, beforeWake, future], now: Self.now)
        #expect(padded.run == nil)
        #expect(padded.state == state)

        let enough = ForecastCalibrator.step(state: state, labels: Array(all.prefix(30)), now: Self.now)
        let run = try #require(enough.run)
        #expect(run.labels == 30)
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

    @Test("四维一步邻格 ≤ 81：每个参数最多移动一步且不出网格")
    func movesAtMostOneStepAndStaysOnGrid() throws {
        // 真值离初值 4 / 3 / 7 / 1 格（θ 0.41、A₁₂ 0.14、一般锻炼 E₀ 0.35、κ 0.012）：一次每个参数至多挪一格。
        let far = Self.labels(truth: parameters(theta: 0.41, a12: 0.14, e0: 0.35, kappa: 0.012), seed: 5, days: 0..<56)
        let now = GoldenDay.at(day: 56, hour: 0)
        let result = ForecastCalibrator.step(state: .initial, labels: far, now: now)
        let run = try #require(result.run)
        let from = run.from
        let to = run.to
        #expect(abs(to.theta - from.theta) <= Calibration.thetaGrid.step + stepTolerance)
        #expect(abs(to.a12 - from.a12) <= Calibration.a12Grid.step + stepTolerance)
        #expect(abs(to.e0General - from.e0General) <= Calibration.e0GeneralGrid.step + stepTolerance)
        let kappaIndex = { (value: Double) in Calibration.kappaGrid.firstIndex(of: value) }
        let fromKappa = try #require(kappaIndex(from.sleepDebtKappa))
        let toKappa = try #require(kappaIndex(to.sleepDebtKappa), "κ 停在列表网格上：\(to.sleepDebtKappa)")
        #expect(abs(toKappa - fromKappa) <= 1)
        #expect(to != from, "离真值很远时这一步确实动了（方向见多轮收敛测试：约 60–120 条时第一步可能先走错一格）")
        #expect(to == result.state.parameters)

        // 下角（θ 0.25、A₁₂ 0.04、E₀ −0.2、κ 0）上：候选只有 2⁴ = 16 个，全在网格内；真值在网格之外更低处，结果不出网格。
        let corner = parameters(theta: 0.25, a12: 0.04, e0: -0.2, kappa: 0)
        let neighbors = ForecastCalibrator.neighbors(of: corner)
        #expect(neighbors.count == 16)
        for candidate in neighbors.map(\.parameters) {
            #expect(Calibration.thetaGrid.range.contains(candidate.theta))
            #expect(Calibration.a12Grid.range.contains(candidate.a12))
            #expect(Calibration.e0GeneralGrid.range.contains(candidate.e0General))
            #expect(Calibration.kappaGrid.contains(candidate.sleepDebtKappa))
        }
        let below = Self.labels(truth: parameters(theta: 0.21, a12: 0.02, e0: -0.3, kappa: 0), seed: 6)
        let clamped = ForecastCalibrator.step(state: ForecastCalibrationState(parameters: corner, lastRunAt: nil), labels: below, now: Self.now)
        let moved = clamped.state.parameters
        #expect(Calibration.thetaGrid.range.contains(moved.theta))
        #expect(Calibration.a12Grid.range.contains(moved.a12))
        #expect(Calibration.e0GeneralGrid.range.contains(moved.e0General))
        #expect(Calibration.kappaGrid.contains(moved.sleepDebtKappa))

        // 上角同样 16 个；内部 3⁴ = 81 个（上限），偏移总格数 0…4；当前本身只一个。
        let top = parameters(theta: 0.45, a12: 0.16, e0: 0.4, kappa: 0.012)
        let topNeighbors = ForecastCalibrator.neighbors(of: top)
        #expect(topNeighbors.count == 16)
        #expect(topNeighbors.allSatisfy {
            $0.parameters.theta <= 0.45 && $0.parameters.a12 <= 0.16 && $0.parameters.e0General <= 0.4 && $0.parameters.sleepDebtKappa <= 0.012
        })
        let interior = ForecastCalibrator.neighbors(of: .initial)
        #expect(interior.count == 81)
        #expect(interior.count <= 81)
        #expect(interior.filter { $0.steps == 0 }.map(\.parameters) == [.initial])
        #expect(interior.map(\.steps).max() == 4)
        // 初值的邻格：一般锻炼 E₀ 取 −0.05 / 0 / 0.05，κ 取 0.003 / 0.006 / 0.012。
        #expect(Set(interior.map(\.parameters.e0General)) == [-0.05, 0, 0.05])
        #expect(Set(interior.map(\.parameters.sleepDebtKappa)) == [0.003, 0.006, 0.012])
        // 长或高强度的 E₀ 与其余字段不在网格里。
        #expect(interior.allSatisfy { $0.parameters.e0LongOrHard == ForecastParameters.initial.e0LongOrHard })
    }

    @Test("轴：不在网格上的当前值（跨版本的坏状态）这一轴不动；κ 列表按下标移")
    func axisOffGridStaysPut() {
        let kappas = Calibration.kappaGrid
        #expect(ForecastCalibrator.axis(0.006, points: kappas).map(\.value) == [0.006, 0.003, 0.012])
        #expect(ForecastCalibrator.axis(0, points: kappas).map(\.value) == [0, 0.003])
        #expect(ForecastCalibrator.axis(0.012, points: kappas).map(\.value) == [0.012, 0.006])
        #expect(ForecastCalibrator.axis(0.05, points: kappas).map(\.value) == [0.05])
        #expect(ForecastCalibrator.axis(.nan, points: kappas).count == 1)
        let thetas = ForecastCalibrator.gridPoints(Calibration.thetaGrid)
        #expect(ForecastCalibrator.axis(0.33, points: thetas).map(\.value) == [0.33, 0.31, 0.35])
        #expect(ForecastCalibrator.axis(0.9, points: thetas).map(\.value) == [0.9])
    }

    @Test("并列保持当前参数")
    func tieKeepsCurrent() throws {
        // 20 条「睡足 8 h、10:00、自评 5」（邻格上都是晴）+ 20 条「只睡 3 h、22:30、自评 1」（邻格上都是雨）：
        // 27 个候选的天气档逐条相同，ρ 全等（= 1），保持当前。
        let rested = GoldenDay.inputs()
        let deprived = GoldenDay.inputs(lastNightHours: 3)
        let labels = (0..<20).map { _ in ForecastLabel(outcome: .energy, referenceTime: GoldenDay.at(day: 0, hour: 10), rating: 5, inputs: rested) }
            + (0..<20).map { _ in ForecastLabel(outcome: .energy, referenceTime: GoldenDay.at(day: 0, hour: 22.5), rating: 1, inputs: deprived) }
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
        let flat = labels.map { ForecastLabel(outcome: .energy, referenceTime: $0.referenceTime, rating: 3, inputs: $0.inputs) }
        let flatResult = ForecastCalibrator.step(state: .initial, labels: flat, now: Self.now)
        let flatRun = try #require(flatResult.run)
        #expect(flatRun.to == flatRun.from && flatRun.rhoFrom == nil && flatRun.rhoTo == nil)
    }

    @Test("选择：严格更大才移动；最大者并列取移动格数少者，再按 (θ, A₁₂, E₀_general, κ) 字典序；当前不可算按 0")
    func selectionRules() {
        let current = ForecastParameters.initial
        let upTheta = parameters(theta: 0.35, a12: 0.08, e0: 0)
        let downTheta = parameters(theta: 0.31, a12: 0.08, e0: 0)
        let twoSteps = parameters(theta: 0.35, a12: 0.10, e0: 0)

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
        // θ、A₁₂ 都相同：一般锻炼 E₀ 小者；再相同：κ 小者。
        let lowE0 = parameters(theta: 0.33, a12: 0.08, e0: -0.05)
        let highE0 = parameters(theta: 0.33, a12: 0.08, e0: 0.05)
        #expect(ForecastCalibrator.select(current: current, rhoCurrent: 0.5, evaluated: [(highE0, 0.7, 1), (lowE0, 0.7, 1)]).parameters == lowE0)
        let lowKappa = parameters(theta: 0.33, a12: 0.08, e0: 0, kappa: 0.003)
        let highKappa = parameters(theta: 0.33, a12: 0.08, e0: 0, kappa: 0.012)
        #expect(ForecastCalibrator.select(current: current, rhoCurrent: 0.5, evaluated: [(highKappa, 0.7, 1), (lowKappa, 0.7, 1)]).parameters == lowKappa)
    }

    @Test("τ、φ₂₄、W、长或高强度 E₀ 前后不变：只有 θ / A₁₂ / 一般锻炼 E₀ / κ 会动")
    func onlyCalibratedFieldsMove() throws {
        let labels = Self.labels(truth: parameters(theta: 0.39, a12: 0.14, e0: 0.30), seed: 2)
        let run = try #require(ForecastCalibrator.step(state: .initial, labels: labels, now: Self.now).run)
        #expect(run.to != run.from, "前提：这一步动了参数")
        let initial = ForecastParameters.initial
        let to = run.to
        #expect(to.tauRiseHours == initial.tauRiseHours && to.tauDecayHours == initial.tauDecayHours)
        #expect(to.a24 == initial.a24 && to.phi12OffsetHours == initial.phi12OffsetHours)
        #expect(to.w0 == initial.w0 && to.tauWHours == initial.tauWHours && to.tauEMinutes == initial.tauEMinutes)
        #expect(to.e0LongOrHard == initial.e0LongOrHard)
        #expect(to.hysteresis == initial.hysteresis)
        #expect(to.sunnyMinimumWindow == initial.sunnyMinimumWindow && to.forecastWindow == initial.forecastWindow)
        var reverted = to
        reverted.theta = run.from.theta
        reverted.a12 = run.from.a12
        reverted.e0General = run.from.e0General
        reverted.sleepDebtKappa = run.from.sleepDebtKappa
        #expect(reverted == run.from)
        // 规格表的初值不动。
        #expect(ForecastParameters.initial.theta == SceneConstants.Forecast.theta)
        #expect(ForecastParameters.initial.a12 == SceneConstants.Forecast.a12)
        #expect(ForecastParameters.initial.e0General == SceneConstants.Forecast.e0General)
        #expect(ForecastParameters.initial.sleepDebtKappa == SceneConstants.Forecast.SleepDebt.kappa)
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

    @Test("网格：初值在网格上；网格点逐位等于十进制字面量；负下界的网格经过 0 时只有 +0")
    func gridPointsAreDecimalLiterals() {
        let thetas = ForecastCalibrator.gridPoints(Calibration.thetaGrid)
        let a12s = ForecastCalibrator.gridPoints(Calibration.a12Grid)
        let e0s = ForecastCalibrator.gridPoints(Calibration.e0GeneralGrid)
        #expect(thetas == [0.25, 0.27, 0.29, 0.31, 0.33, 0.35, 0.37, 0.39, 0.41, 0.43, 0.45])
        #expect(a12s == [0.04, 0.06, 0.08, 0.10, 0.12, 0.14, 0.16])
        #expect(e0s == [-0.20, -0.15, -0.10, -0.05, 0, 0.05, 0.10, 0.15, 0.20, 0.25, 0.30, 0.35, 0.40])
        #expect(e0s.allSatisfy { $0.bitPattern != (-0.0).bitPattern }, "0 是 +0：编码只有一种写法")
        #expect(Calibration.kappaGrid == [0, 0.003, 0.006, 0.012])
        #expect(thetas.contains(ForecastParameters.initial.theta))
        #expect(a12s.contains(ForecastParameters.initial.a12))
        #expect(e0s.contains(ForecastParameters.initial.e0General))
        #expect(Calibration.kappaGrid.contains(ForecastParameters.initial.sleepDebtKappa))
    }
}

// MARK: - 合成用户上的收敛

/// 有真实标注前只在合成数据上验证（`SyntheticForecastUser`）：已知真参数的用户按两过程模型出天气档、评分带噪声（四分之一的
/// 评分偏一分），每 28 天跑一次校准（标签累积，26 周窗）。每天约 2.2 条标签，第 1 轮约 60 条。阶段 7 Task 26：四维网格，
/// 合成用户有连续的睡眠日记（忙周）与分类别的运动。
///
/// 慢测试门控（`TestSupport.SlowTests`）：默认套件每条只跑种子 1（缩小版，同一断言、较少轮数）；`DV_SLOW_TESTS=1` 跑种子 1、2、3 与完整轮数。
@Suite("ForecastCalibrator：合成用户上的多轮校准（四维）")
struct ForecastCalibrationConvergenceTests {

    /// 完整版的种子；缩小版只取第一个。
    static let seeds: [UInt64] = [1, 2, 3]

    /// 每 28 天一轮：先按当时生效的参数出记分卡（样本外），再校准一步。返回每轮之后的参数与每轮的记分卡。
    static func simulate(
        truth: ForecastParameters, seed: UInt64, rounds: Int
    ) -> (trajectory: [ForecastParameters], scorecards: [ForecastScorecard?]) {
        var user = SyntheticForecastUser(truth: truth, seed: seed)
        var labels: [ForecastLabel] = []
        var state = ForecastCalibrationState.initial
        var runs: [ForecastCalibrationRun] = []
        var trajectory: [ForecastParameters] = []
        var scorecards: [ForecastScorecard?] = []
        for round in 1...rounds {
            labels += user.labels(days: ((round - 1) * 28)..<(round * 28))
            let now = GoldenDay.at(day: round * 28, hour: 0)
            scorecards.append(ForecastScorecard.evaluate(labels: labels, runs: runs, now: now))
            let result = ForecastCalibrator.step(state: state, labels: labels, now: now)
            state = result.state
            if let run = result.run { runs.append(run) }
            trajectory.append(state.parameters)
        }
        return (trajectory, scorecards)
    }

    /// 真值比初值高 3 / 3 格（θ、A₁₂），一般锻炼 E₀ 低 2 格（提神 −0.10），κ 高 1 格（0.012）。
    static let upwardTruth = parameters(theta: 0.39, a12: 0.14, e0: -0.10, kappa: 0.012)

    @Test("缩小版（种子 1、4 轮）：四维每轮每个参数至多一格；θ、A₁₂ 不越过真值、第 1 轮之后只朝真值走；第 4 轮四个参数都在真值邻格内；记分卡样本外命中率上升并胜过两个基线")
    func convergesTowardTruthQuick() throws {
        try Self.convergesTowardTruth(seed: Self.seeds[0], rounds: 4)
    }

    @Test(
        "四维（种子 1–3、6 轮）：θ、A₁₂ 不越过真值、第 1 轮之后只朝真值走；第 4 轮起四个参数都在真值邻格内且不再离开；一般锻炼 E₀ 一路不朝加阻力走；记分卡胜过两个基线",
        .slowGate, arguments: ForecastCalibrationConvergenceTests.seeds
    )
    func convergesTowardTruth(seed: UInt64) throws {
        try Self.convergesTowardTruth(seed: seed, rounds: 6)
    }

    /// 实测（2026-09-25，种子 1、2、3、5，每轮约 60 条）：第 1 步（约 60 条、81 个候选）θ 可能先走错一格（种子 1、5 从 0.33 退到 0.31），
    /// 之后每轮朝真值一格；四个参数第 4 轮都进真值邻格、第 5–6 轮全部落在真值上。三维（阶段 4）时第 3 轮就进邻格——多一维、候选
    /// 从 27 个到 81 个，早期的噪声大一些，每次至多一格的约束把它限在一格之内。
    static func convergesTowardTruth(seed: UInt64, rounds: Int) throws {
        let truth = upwardTruth
        let (trajectory, scorecards) = simulate(truth: truth, seed: seed, rounds: rounds)
        let path = [ForecastParameters.initial] + trajectory
        let describe = "θ \(path.map(\.theta)) A₁₂ \(path.map(\.a12)) E₀ \(path.map(\.e0General)) κ \(path.map(\.sleepDebtKappa))"
        for (round, (previous, next)) in zip(path, path.dropFirst()).enumerated() {
            let dTheta = next.theta - previous.theta
            let dA12 = next.a12 - previous.a12
            #expect(abs(dTheta) <= 0.02 + stepTolerance && abs(dA12) <= 0.02 + stepTolerance, "每轮至多一格：\(describe)")
            #expect(abs(next.e0General - previous.e0General) <= Calibration.e0GeneralGrid.step + stepTolerance, "E₀ 每轮至多一格：\(describe)")
            let kappaMove = abs((Calibration.kappaGrid.firstIndex(of: next.sleepDebtKappa) ?? 99) - (Calibration.kappaGrid.firstIndex(of: previous.sleepDebtKappa) ?? 99))
            #expect(kappaMove <= 1, "κ 每轮至多一格：\(describe)")
            #expect(next.theta <= truth.theta + stepTolerance && next.a12 <= truth.a12 + stepTolerance, "不越过真值：\(describe)")
            if round >= 1 {
                #expect(dTheta >= -stepTolerance && dA12 >= -stepTolerance, "第 1 轮之后只朝真值走：\(describe)")
            }
        }
        // 第 4 轮（约 250 条）起四个参数都在真值邻格内，且不再离开。
        for parameters in trajectory.dropFirst(3) {
            #expect(abs(parameters.theta - truth.theta) <= 0.02 + stepTolerance, "\(describe)")
            #expect(abs(parameters.a12 - truth.a12) <= 0.02 + stepTolerance, "\(describe)")
            #expect(abs(parameters.e0General - truth.e0General) <= Calibration.e0GeneralGrid.step + stepTolerance, "\(describe)")
            #expect([0.006, 0.012].contains(parameters.sleepDebtKappa), "κ 在真值（0.012）邻格：\(describe)")
        }
        // 一般锻炼 E₀：真值是负的（提神）——一路不朝加阻力走。
        #expect(trajectory.allSatisfy { $0.e0General <= stepTolerance }, "E₀ 不朝加阻力走：\(describe)")

        // 记分卡（样本外，每轮按当时生效的参数）：命中率随校准上升，最后比两个基线都高且配对检验「更好」。
        let first = try #require(scorecards.first ?? nil, "第 1 轮约 60 条，已够 20 条")
        let last = try #require(scorecards.last ?? nil)
        let rates = scorecards.map { $0.map { "\($0.forecast.rate) / \($0.alwaysCloudy.rate) / \($0.persistence.rate)" } ?? "—" }
        #expect(last.forecast.rate > first.forecast.rate, "命中率 \(rates)")
        #expect(last.versusAlwaysCloudy == .better && last.versusPersistence == .better, "命中率 \(rates)")
    }

    @Test("缩小版（种子 1）：真值在初值下方，θ 不越过真值，第 5 轮 θ 与 A₁₂ 落在真值邻格内")
    func convergesDownwardQuick() throws {
        try Self.convergesDownward(seed: Self.seeds[0])
    }

    @Test(
        "真值在初值下方（θ* 0.27、A₁₂* 0.04）：θ 不越过真值，第 5 轮 θ 与 A₁₂ 落在真值邻格内",
        .slowGate, arguments: ForecastCalibrationConvergenceTests.seeds
    )
    func convergesDownward(seed: UInt64) throws {
        try Self.convergesDownward(seed: seed)
    }

    /// 实测：种子 2、3 第 3 轮落到真值；种子 1 前 4 轮 θ 停在 0.31、κ 先升到 0.012（κ·D 与 θ 都挪整体的雨线，早期互相替代），
    /// 第 5 轮 0.29、第 6 轮 0.27。雨多的用户「照抄前一条」本身就准（命中 0.70–0.80），记分卡上预报只略高于它。
    static func convergesDownward(seed: UInt64) throws {
        // 一般锻炼 E₀ 与 κ 在这组真值下几乎识别不出（雨档占多数，运动后与睡眠债很少改变档位），不断言。
        let truth = parameters(theta: 0.27, a12: 0.04, e0: 0.10, kappa: 0.006)
        let (trajectory, _) = simulate(truth: truth, seed: seed, rounds: 5)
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
        let withWorkout = GoldenDay.inputs(workoutEnd: GoldenDay.at(day: 0, hour: 9), workoutIntensity: .longOrHard)
        for label in [
            ForecastLabel(outcome: .energy, referenceTime: GoldenDay.at(day: 0, hour: 10.5), rating: 4, inputs: GoldenDay.inputs()),
            ForecastLabel(outcome: .energy, referenceTime: GoldenDay.at(day: 0, hour: 10.5), rating: 2, inputs: withWorkout),
        ] {
            #expect(try CanonicalJSON.decode(ForecastLabel.self, from: CanonicalJSON.encode(label)) == label)
        }
        let run = ForecastCalibrationRun(
            ranAt: GoldenDay.at(day: 28, hour: 0), labels: 62, from: .initial,
            to: parameters(theta: 0.35, a12: 0.10, e0: -0.05, kappa: 0.012), rhoFrom: nil, rhoTo: 0.43
        )
        #expect(try CanonicalJSON.decode(ForecastCalibrationRun.self, from: CanonicalJSON.encode(run)) == run)
        for state in [ForecastCalibrationState.initial, ForecastCalibrationState(parameters: run.to, lastRunAt: run.ranAt)] {
            let data = try CanonicalJSON.encode(state)
            #expect(try CanonicalJSON.decode(ForecastCalibrationState.self, from: data) == state)
            #expect(try CanonicalJSON.encode(state) == data, "同一状态两次编码逐字节相同")
        }
        #expect(ForecastCalibrationState.initial.parameters == .initial && ForecastCalibrationState.initial.lastRunAt == nil)
        // 新编码只有新键，没有旧的 "e0"。
        let text = String(decoding: try CanonicalJSON.encode(ForecastParameters.initial), as: UTF8.self)
        #expect(text.contains(#""e0General":0"#) && text.contains(#""e0LongOrHard":0.2"#) && text.contains(#""sleepDebtKappa":0.006"#))
        #expect(!text.contains(#""e0":"#))
    }

    /// 3.4.0 的 `ForecastParameters` JSON（`Tests/StorageTests/GoldenVectorAppState.swift` 里 App Group 备份的那一份：θ 0.38、e0 0.2）。
    static let legacyParameters =
        #"{"a12":0.08,"a24":0.18,"e0":0.2,"forecastWindow":10800,"hysteresis":0.02,"phi12OffsetHours":9.5,"sunnyMinimumWindow":5400,"tauDecayHours":4.2,"tauEMinutes":90,"tauRiseHours":18.2,"tauWHours":0.5,"theta":0.38,"w0":0.1}"#

    @Test("ForecastCalibrationState 旧 JSON 解码（3.4.0 的备份黄金向量）：θ、A₁₂、lastRunAt 照读；旧 e0 不读，运动项与 κ 回初值")
    func decodesLegacyState() throws {
        let legacy = #"{"lastRunAt":1766500000,"parameters":"# + Self.legacyParameters + "}"
        let state = try CanonicalJSON.decode(ForecastCalibrationState.self, from: Data(legacy.utf8))
        var expected = ForecastParameters.initial
        expected.theta = 0.38
        #expect(state.parameters == expected)
        #expect(state.lastRunAt == Date(timeIntervalSince1970: 1_766_500_000))
        #expect(state.parameters.e0General == 0 && state.parameters.e0LongOrHard == 0.20 && state.parameters.sleepDebtKappa == 0.006)
        // e0 被校准过的旧状态：旧 E₀（一切运动共用）不带进一般锻炼。
        let movedE0 = legacy.replacingOccurrences(of: #""e0":0.2"#, with: #""e0":0.35"#)
            .replacingOccurrences(of: #""a12":0.08"#, with: #""a12":0.12"#)
        let moved = try CanonicalJSON.decode(ForecastCalibrationState.self, from: Data(movedE0.utf8))
        #expect(moved.parameters.a12 == 0.12)
        #expect(moved.parameters.e0General == 0)
        // 旧运行记录（事件里的 from / to）同样解得开。
        let run = #"{"from":"# + Self.legacyParameters + #","labels":41,"ranAt":1766500000,"rhoFrom":0.1,"rhoTo":0.2,"to":"#
            + Self.legacyParameters + "}"
        let decodedRun = try CanonicalJSON.decode(ForecastCalibrationRun.self, from: Data(run.utf8))
        #expect(decodedRun.to == expected && decodedRun.from == expected && decodedRun.labels == 41)
    }

    @Test("ForecastInputs 旧 JSON（没有 lastWorkoutIntensity）解出 nil；nil 时不编码这个键")
    func decodesLegacyInputs() throws {
        let inputs = GoldenDay.inputs(workoutEnd: GoldenDay.at(day: 0, hour: 9))
        let data = try CanonicalJSON.encode(inputs)
        #expect(!String(decoding: data, as: UTF8.self).contains("lastWorkoutIntensity"), "nil 不写键：旧标签的字节不变")
        #expect(try CanonicalJSON.decode(ForecastInputs.self, from: data).lastWorkoutIntensity == nil)
        let hard = GoldenDay.inputs(workoutEnd: GoldenDay.at(day: 0, hour: 9), workoutIntensity: .longOrHard)
        #expect(String(decoding: try CanonicalJSON.encode(hard), as: UTF8.self).contains(#""lastWorkoutIntensity":"longOrHard""#))
        #expect(try CanonicalJSON.decode(ForecastInputs.self, from: CanonicalJSON.encode(hard)) == hard)
    }
}
