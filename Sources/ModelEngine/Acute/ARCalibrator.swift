import Foundation
import VitalsCore

/// 规格 7.1 确认层的阈值校准（Task 10）。
///
/// 两步：
/// 1. `estimatePhi`：用用户自身的 RHR 基线 z 残差（调用方已剔除 R0 / R1 标记夜）做一阶 Yule-Walker，得 AR(1) 系数 φ；
/// 2. `calibrate`：按 φ 模拟 AR(1) 残差序列，对每条跑单边 CUSUM，二分决策阈 h 使平均运行长度 ARL0 ≈ 目标（120 天）。
///
/// 为什么不能查 iid 表：每天只有一个夜间点，且残差有正自相关（规格 7.1 说健康人 φ 常在 0.3–0.6）；
/// 正自相关放大 CUSUM 的累积，同一 h 下 ARL0 远低于 iid 表值（φ = 0.5 时校准 h ≈ 5.4 而非 3.0）。
///
/// 确定性：全部随机数来自 `SeededGenerator(seed:)`，路径按顺序从同一个发生器取数，每条路径固定消耗
/// maxLength + 1 个正态数；同参数同种子两次调用结果逐位相等。这一取数顺序是重放契约的一部分，
/// 测试里的 Python 参考值依赖它。引擎内不用 `Date()`、不用系统随机源、不并发（全局约束）。
///
/// 与 Task 9 `UnivariateCUSUM` 的关系（裁定 R-10-3）：两处 CUSUM 递推各自实现。这里的递推只做运行长度模拟，
/// 没有缺失重置、次夜确认、`alarmDay` 等在线语义；两处都用手算序列钉死。
///
/// 下游（Task 14 `EngineRunner`，按 R-10-2 / R-10-3）：
/// - **首次校准**：当天结算后 `scoredNights ≥ EngineParameters.ColdStart.acuteCUSUMMinimumScoredNights`（56）且
///   `snapshot.lastCalibrationDay == nil` 时，在流水线第 10 步校准并写 `lastCalibrationDay = t`——早于次日 CUSUM 激活，
///   阈值先就位。此后 `t − lastCalibrationDay ≥ EngineParameters.LongTerm.evaluationIntervalDays`（28，与长期层同节拍）
///   **且**下标 > `lastCalibrationDay` 的有效残差夜 ≥ `EngineParameters.Calibration.minimumResidualCount`（30）时重做。
/// - **残差序列**：到第 t 天为止每一天的 `BaselineAssessment.z[.sleepRHR]`；剔除有效标签（含事后改标）与
///   `menstrual.handling.calibrationExcludedLabels` 相交的夜与 z 为 nil 的夜, that is the R0 set (in production TRAVEL,
///   TRAINING, LATE, WEEKEND, LUTEAL, ALTITUDE and CLOCK_SHIFT; the lab's handlings that take LUTEAL out of R0 drop it) ∪
///   EXOGENOUS, TRANSIENT_IMMUNE and FEELING_UNWELL (`EngineParameters.Runner.calibrationExcludedLabels`)，
///   剩下的直接拼接成 `[Double]`（跨缺失夜与剔除夜不留空位）。
/// - **调用**：`let phi = ARCalibrator.estimatePhi(residuals:) ?? 0`（R-10-3：nil 用 φ = 0 照常校准）；
///   `calibrate(phi:targetARL0: EngineParameters.CUSUM.targetARL0Days, k: EngineParameters.CUSUM.k,
///   simulations: EngineParameters.CUSUM.calibrationSimulations, maxLength: EngineParameters.Calibration.productionSimulationLength,
///   seed:)`，`seed` 固定用 `replay(rows:profile:seed:)` 传入的那个。
/// - **落位**：`snapshot.calibration = result`；`snapshot.cusum.threshold = result.threshold`（未乘 R0 倍数，
///   R0 的 ×1.5 由 Task 9 `step(thresholdMultiplier:)` 逐夜施加）。
/// - **重置**：`ResetKind.detectors` 只调 `snapshot.cusum.resetDetector()`，保留 `calibration`、`cusum.threshold` 与
///   `lastCalibrationDay`；`ResetKind.coldStart` 置 `calibration = nil`、`lastCalibrationDay = nil`、
///   `cusum.threshold` 回到 `EngineParameters.CUSUM.iidInitialThreshold`（R-9-2：3.0）。
/// - **成本**：10⁴ × 481 ≈ 4.8 × 10⁶ 个正态数，release 约 0.07 秒、debug 约 1.3 秒（Apple Silicon），内存约 1.4–2.5 MB；
///   每 28 天最多一次，不需要放到后台。
public enum ARCalibrator {

    // MARK: - φ 估计

    /// 一阶 Yule-Walker 估计：φ̂ = Σ_{t=1}^{n−1} c_t·c_{t−1} / Σ_{t=0}^{n−1} c_t²，c_t = x_t − x̄（先去均值）。
    /// 分母取全部 n 项、分子取 n−1 对相邻乘积，即样本自相关系数 r₁。
    ///
    /// 返回 nil：n < `EngineParameters.Calibration.minimumResidualCount`（30，契约）；输入含 NaN / ±∞；
    /// 去均值后平方和为 0（常数序列，自相关无定义）。调用方（Task 14）在 nil 时用 φ = 0 照常校准（裁定 R-10-3）。
    /// 结果裁到 [−phiBound, phiBound] = [−0.95, 0.95]。
    ///
    /// 数值：均值走 `DeterministicStats.mean`（顺序 `reduce(0, +) / n`），平方和与相邻乘积和也按顺序累加，
    /// 与 Python `functools.reduce(operator.add, …)` 逐位一致（内建 `sum()` 是补偿求和，不逐位）。
    public static func estimatePhi(residuals: [Double]) -> Double? {
        guard residuals.count >= EngineParameters.Calibration.minimumResidualCount,
              residuals.allSatisfy(\.isFinite),
              let mean = DeterministicStats.mean(residuals)
        else { return nil }

        let centered = residuals.map { $0 - mean }
        let sumOfSquares = centered.reduce(0) { $0 + $1 * $1 }
        guard sumOfSquares > 0 else { return nil }

        var lagOneSum = 0.0
        for t in 1..<centered.count {
            lagOneSum += centered[t] * centered[t - 1]
        }
        return clampPhi(lagOneSum / sumOfSquares)
    }

    // MARK: - h 校准

    /// 模拟 `simulations` 条长度 `maxLength` 的 AR(1) 序列，对每条跑单边 CUSUM，二分 h 使 ARL0 ≈ `targetARL0`。
    ///
    /// - 序列：x₁ ~ N(0, 1)（平稳分布起点，不做烧入）；x_t = φ·x_{t−1} + ε_t，ε_t ~ N(0, 1 − φ²)，边际方差恒为 1，
    ///   与标准化残差同尺度。
    /// - CUSUM：S₀ = 0，S_t = max(0, S_{t−1} + x_t − k)，首次 S_t > h（严格大于）的 t 为运行长度；
    ///   从未越阈记 maxLength——这是截断，会**低估** ARL0（真实运行长度 > maxLength 的路径被压到 maxLength），
    ///   进而使校准出的 h 略偏高；调用方应取 maxLength = 4 × targetARL0
    ///   （`EngineParameters.Calibration.lengthMultiplier`，截断偏差约 2%）。
    /// - ARL0(h) = 运行长度的均值。二分共用同一批模拟路径（公共随机数），ARL0(h) 对 h 单调不减，
    ///   在 [1, 20] 上二分 `bisectionIterations` 次，取访问过的中点里 |ARL0 − targetARL0| 最小者（并列取先访问的）。
    /// - `phi` 非有限按 0（iid）处理，超出 ±phiBound 先裁剪；结果里的 `phi` 是实际使用的值。
    ///   `simulations`、`maxLength` 至少为 1。
    /// - `targetARL0` 须为正有限数，调用方传 `EngineParameters.CUSUM.targetARL0Days`；`k` 传 `EngineParameters.CUSUM.k`；
    ///   `simulations` 传 `EngineParameters.CUSUM.calibrationSimulations`；`maxLength` 传
    ///   `EngineParameters.Calibration.productionSimulationLength`。校准器对 k 与目标保持通用，实现里不引用前三个符号。
    public static func calibrate(
        phi: Double,
        targetARL0: Double,
        k: Double,
        simulations: Int,
        maxLength: Int,
        seed: UInt64
    ) -> ARCalibrationResult {
        simulate(phi: phi, scale: 1, targetARL0: targetARL0, k: k, simulations: simulations, maxLength: maxLength, seed: seed)
    }

    /// 边际 SD 不为 1 的 AR(1) 校准（阶段 7 Task 10，`AcuteTuning.Calibration.empiricalVarianceAR1`，裁定 R-P7-14）：
    /// x₁ ~ N(0, σ²)、x_t = φ·x_{t−1} + ε_t、ε_t ~ N(0, σ²(1 − φ²))——与单位方差的路径逐个乘 σ 相同（同一批正态数、同一取数顺序），
    /// 二分与截断照旧。残差的真实边际 SD 是 1.3 左右（回放 AB 表）时，单位方差的模拟把 ARL0 高估，校准出的 h 偏低；这里让模拟的
    /// 尺度等于用户自己的干净残差（`EngineRunner` 传校准残差的 Qn）。`marginalSD` 非有限或 ≤ 0 按 1 处理；
    /// 恰为 1 时与 `calibrate(phi:…)` 逐位相同，结果不记 `marginalSD`。
    public static func calibrate(
        phi: Double,
        marginalSD: Double,
        targetARL0: Double,
        k: Double,
        simulations: Int,
        maxLength: Int,
        seed: UInt64
    ) -> ARCalibrationResult {
        simulate(
            phi: phi, scale: effectiveScale(marginalSD), targetARL0: targetARL0, k: k, simulations: simulations,
            maxLength: maxLength, seed: seed
        )
    }

    /// 带备忘的边际 SD 版：备忘键 = (裁剪后的 φ, 有效 σ) 的位模式（`CalibrationMemo`）。结果与不带备忘的逐位相同。
    public static func calibrate(
        phi: Double,
        marginalSD: Double,
        targetARL0: Double,
        k: Double,
        simulations: Int,
        maxLength: Int,
        seed: UInt64,
        memo: inout CalibrationMemo
    ) -> ARCalibrationResult {
        let scale = effectiveScale(marginalSD)
        guard scale != 1 else {
            return calibrate(
                phi: phi, targetARL0: targetARL0, k: k, simulations: simulations, maxLength: maxLength, seed: seed, memo: &memo
            )
        }
        let configuration = CalibrationMemo.Configuration(
            seed: seed, simulations: simulations, maxLength: maxLength, k: k, targetARL0: targetARL0
        )
        if let cached = memo.result(forClampedPhi: effectivePhi(phi), marginalSD: scale, configuration: configuration) {
            return cached
        }
        let result = simulate(
            phi: phi, scale: scale, targetARL0: targetARL0, k: k, simulations: simulations, maxLength: maxLength, seed: seed
        )
        memo.record(result, marginalSD: scale, configuration: configuration)
        return result
    }

    /// 模拟本体。`scale` = 边际 SD；1 时每个 x 乘 1.0（IEEE 下精确），与改动前逐位相同。
    private static func simulate(
        phi: Double,
        scale: Double,
        targetARL0: Double,
        k: Double,
        simulations: Int,
        maxLength: Int,
        seed: UInt64
    ) -> ARCalibrationResult {
        let phi = effectivePhi(phi)
        let simulations = max(1, simulations)
        let maxLength = max(1, maxLength)
        // ε ~ N(0, 1 − φ²)，使 AR(1) 的边际方差为 1。
        let innovationSD = (1 - phi * phi).squareRoot()

        // 阶段 1：模拟。每条路径只保留运行最大值的刷新记录，二分时不再碰发生器。
        var generator = SeededGenerator(seed: seed)
        var profiles: [RunLengthProfile] = []
        profiles.reserveCapacity(simulations)
        for _ in 0..<simulations {
            profiles.append(simulateRunLengthProfile(
                generator: &generator, phi: phi, innovationSD: innovationSD, scale: scale, k: k, maxLength: maxLength))
        }

        // 阶段 2：二分 h。
        let bisection = bisectThreshold(profiles: profiles, targetARL0: targetARL0, maxLength: maxLength)

        return ARCalibrationResult(
            phi: phi, threshold: bisection.threshold, achievedARL0: bisection.achievedARL0, simulations: simulations,
            marginalSD: scale == 1 ? nil : scale
        )
    }

    /// 边际 SD 的有效值：非有限或 ≤ 0 按 1。
    static func effectiveScale(_ marginalSD: Double) -> Double {
        marginalSD.isFinite && marginalSD > 0 ? marginalSD : 1
    }

    /// 带备忘的校准：`memo` 的配置与本次输入（及当前 `ModelEngine.version`）相同、且记过裁剪后的这个 φ（按比特）时
    /// 直接返回上次的结果，否则照常模拟后记入。
    /// 结果与不带备忘的 `calibrate` 逐位相同（纯函数的记忆化），见 `CalibrationMemo`。
    public static func calibrate(
        phi: Double,
        targetARL0: Double,
        k: Double,
        simulations: Int,
        maxLength: Int,
        seed: UInt64,
        memo: inout CalibrationMemo
    ) -> ARCalibrationResult {
        let configuration = CalibrationMemo.Configuration(
            seed: seed, simulations: simulations, maxLength: maxLength, k: k, targetARL0: targetARL0
        )
        if let cached = memo.result(forClampedPhi: effectivePhi(phi), configuration: configuration) {
            return cached
        }
        let result = calibrate(
            phi: phi, targetARL0: targetARL0, k: k, simulations: simulations, maxLength: maxLength, seed: seed
        )
        memo.record(result, configuration: configuration)
        return result
    }

    /// 校准实际使用的 φ（也是备忘的键）：非有限按 0（iid），否则裁到 ±phiBound。
    /// 非有限 φ 先于裁剪判断：`max(−0.95, .nan)` 返回 −0.95、`min(0.95, +∞)` 返回 0.95，不守卫会静默变成端点。
    static func effectivePhi(_ phi: Double) -> Double {
        phi.isFinite ? clampPhi(phi) : 0
    }

    // MARK: - 内部：二分

    /// 在 [thresholdLowerBound, thresholdUpperBound] 上二分 `bisectionIterations` 次。
    /// ARL0(h) 对 h 单调不减：ARL0 < 目标 → h 太低 → 抬下限；否则压上限。
    /// 返回访问过的中点里 |ARL0 − targetARL0| 最小者（严格更小才替换，所以并列取先访问的）与评估次数；
    /// internal 而非 private：测试钉住评估次数恰为 `bisectionIterations`（R-2-4）与并列规则。
    static func bisectThreshold(
        profiles: [RunLengthProfile],
        targetARL0: Double,
        maxLength: Int
    ) -> (threshold: Double, achievedARL0: Double, evaluations: Int) {
        var lower = EngineParameters.Calibration.thresholdLowerBound
        var upper = EngineParameters.Calibration.thresholdUpperBound
        var bestThreshold = lower
        var bestARL0 = 0.0
        var bestDistance = Double.infinity
        var evaluations = 0
        for iteration in 0..<EngineParameters.Calibration.bisectionIterations {
            let midpoint = (lower + upper) / 2
            let arl0 = averageRunLength(profiles: profiles, threshold: midpoint, maxLength: maxLength)
            evaluations += 1
            let distance = abs(arl0 - targetARL0)
            if iteration == 0 || distance < bestDistance {
                bestDistance = distance
                bestThreshold = midpoint
                bestARL0 = arl0
            }
            if arl0 < targetARL0 {
                lower = midpoint
            } else {
                upper = midpoint
            }
        }
        return (bestThreshold, bestARL0, evaluations)
    }

    // MARK: - 内部：运行长度轮廓

    /// 一条模拟路径的「运行长度轮廓」。
    ///
    /// CUSUM 统计量 S_t 与决策阈 h 无关，所以一条路径对任意 h 的首次越阈时刻只取决于 S 的运行最大值：
    /// T(h) = min{ t : max_{s≤t} S_s > h }。只记录运行最大值刷新的（时刻, 数值）对（两者都严格递增），
    /// 一次模拟即可对任意 h 查 T(h)：二分的每次迭代不必重跑模拟，也不必保存整条路径
    /// （10⁴ × 480 个 Double ≈ 38 MB；轮廓每条平均 9–16 对（φ = 0 → 0.5），10⁴ 条共约 1.4–2.5 MB）。
    /// internal 而非 private：测试用手算序列钉递推与越阈判定。
    struct RunLengthProfile: Sendable, Equatable {
        /// 运行最大值刷新的时刻，t 从 1 计，严格递增。
        private(set) var recordTimes: [Int] = []
        /// 对应时刻的统计量，严格递增。
        private(set) var recordStatistics: [Double] = []
        private var statistic = 0.0        // S₀ = 0
        private var runningMax = 0.0
        private var time = 0

        /// 喂入下一天的残差：单边 CUSUM 递推 S_t = max(0, S_{t−1} + x_t − k)（规格 7.1，与 Task 9 同式），
        /// 统计量创新高时记录。
        mutating func observe(_ residual: Double, k: Double) {
            time += 1
            statistic = max(0, statistic + residual - k)
            if statistic > runningMax {
                runningMax = statistic
                recordTimes.append(time)
                recordStatistics.append(statistic)
            }
        }

        /// 首次 S_t > threshold（严格大于，与 Task 9 `isOverThreshold` 一致）的 t；
        /// 从未越阈返回 maxLength（截断，低估 ARL0，见 `EngineParameters.Calibration.lengthMultiplier`）。
        func firstPassageTime(threshold: Double, maxLength: Int) -> Int {
            for (time, statistic) in zip(recordTimes, recordStatistics) where statistic > threshold {
                return time
            }
            return maxLength
        }
    }

    /// 生成一条 AR(1) 路径并即时喂给 CUSUM，只返回轮廓，不保存路径本身。
    /// 每条路径恰消耗 maxLength + 1 个正态数（最后一个为不存在的第 maxLength+1 天准备，不使用），
    /// 让路径之间的取数边界与 h 无关。
    /// `scale`：边际 SD（喂给 CUSUM 的是 scale · x；单位方差时为 1，乘 1.0 精确不变）。
    private static func simulateRunLengthProfile(
        generator: inout SeededGenerator,
        phi: Double,
        innovationSD: Double,
        scale: Double,
        k: Double,
        maxLength: Int
    ) -> RunLengthProfile {
        var profile = RunLengthProfile()
        var x = generator.nextGaussian()                      // x₁ ~ N(0, 1)：平稳分布起点
        for _ in 1...maxLength {
            profile.observe(x * scale, k: k)
            x = phi * x + innovationSD * generator.nextGaussian()   // x_{t+1}
        }
        return profile
    }

    /// ARL0(h)：全部路径首次越阈时刻的均值。先按整数求和再除，避免累加顺序带来的浮点差异。
    private static func averageRunLength(profiles: [RunLengthProfile], threshold: Double, maxLength: Int) -> Double {
        var total = 0
        for profile in profiles {
            total += profile.firstPassageTime(threshold: threshold, maxLength: maxLength)
        }
        return Double(total) / Double(profiles.count)
    }

    private static func clampPhi(_ phi: Double) -> Double {
        let bound = EngineParameters.Calibration.phiBound
        return min(bound, max(-bound, phi))
    }
}
