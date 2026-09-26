import Foundation

/// 确认层阈值的块自助法校准（阶段 7 Task 10，裁定 R-P7-14 的变体；审计第 4 项）。
///
/// AR(1) 模拟假设残差是高斯 AR(1)；真实的夜间 RHR z 有厚尾、有滞后基线带来的相关、有 R0 夜的漂移。这里不假设分布：
/// Politis & Romano 1994 的平稳块自助法——路径的第一个值从残差里均匀抽一个下标；之后每一步以概率 p = 1 / 均块长
/// 另起一块（均匀抽新下标），否则取下一个下标（循环，末尾接回开头）。块长服从均值为 `meanBlockLength` 的几何分布，
/// 重采的序列保持平稳，并保留原序列里块长尺度内的自相关。每条路径喂给单边 CUSUM，与 `ARCalibrator` 同一套运行长度轮廓、
/// 同一套二分与截断（`bisectThreshold`，契约不变）。
///
/// 调用方（`EngineRunner`）传的残差：确认层剔除集之外、按天序的 RHR 基线 z（裁到 ±3，与 φ 估计同一口径），R0 夜除以 1.5 后纳入
///（运行时 R0 夜的阈值 ×1.5，除以 1.5 把它们换算到「不放大阈值」的尺度）；≥ 60 个才用，否则退回经验方差的 AR(1)。
///
/// 确定性：全部随机数来自 `SeededGenerator(seed:)`，路径按顺序生成；抽下标 = ⌊u·n⌋（u ∈ (0, 1)，所以 < n）。同参数同种子逐位相同。
public enum BlockBootstrap {

    /// 平稳块自助法校准。`residuals` 为空或含非有限值时退回单位方差 AR(1)（φ = 0），不 trap。
    /// `phi`：写进结果的 φ（只作记录）；nil 时取重采序列本身的 Yule–Walker（估不出记 0）。
    public static func calibrate(
        residuals: [Double],
        meanBlockLength: Double,
        targetARL0: Double,
        k: Double,
        simulations: Int,
        maxLength: Int,
        seed: UInt64,
        phi: Double? = nil
    ) -> ARCalibrationResult {
        guard !residuals.isEmpty, residuals.allSatisfy(\.isFinite) else {
            return ARCalibrator.calibrate(
                phi: 0, targetARL0: targetARL0, k: k, simulations: simulations, maxLength: maxLength, seed: seed
            )
        }
        let simulations = max(1, simulations)
        let maxLength = max(1, maxLength)
        var generator = SeededGenerator(seed: seed)
        var profiles: [ARCalibrator.RunLengthProfile] = []
        profiles.reserveCapacity(simulations)
        for _ in 0..<simulations {
            var resampler = StationaryResampler(count: residuals.count, meanBlockLength: meanBlockLength)
            var profile = ARCalibrator.RunLengthProfile()
            for _ in 1...maxLength {
                profile.observe(residuals[resampler.next(&generator)], k: k)
            }
            profiles.append(profile)
        }
        let bisection = ARCalibrator.bisectThreshold(profiles: profiles, targetARL0: targetARL0, maxLength: maxLength)
        return ARCalibrationResult(
            phi: phi ?? ARCalibrator.estimatePhi(residuals: residuals) ?? 0,
            threshold: bisection.threshold,
            achievedARL0: bisection.achievedARL0,
            simulations: simulations,
            bootstrapResidualCount: residuals.count
        )
    }

    /// 平稳块自助法的下标流：第一步均匀抽；之后以概率 1 / 均块长另起一块（均匀抽），否则下一个下标（循环）。
    /// 均块长 ≤ 1 时每步都另起（普通自助法）。
    struct StationaryResampler {
        let count: Int
        let restartProbability: Double
        private var index: Int?

        init(count: Int, meanBlockLength: Double) {
            precondition(count > 0, "要有残差才能重采")
            self.count = count
            restartProbability = meanBlockLength.isFinite && meanBlockLength > 1 ? 1 / meanBlockLength : 1
        }

        /// 下一个下标。每条路径第一步消耗 1 个均匀数，之后每步 1 个（续块）或 2 个（另起）。
        mutating func next(_ generator: inout SeededGenerator) -> Int {
            if let current = index, generator.nextUnitOpen() >= restartProbability {
                let following = (current + 1) % count
                index = following
                return following
            }
            let fresh = min(count - 1, Int(generator.nextUnitOpen() * Double(count)))
            index = fresh
            return fresh
        }
    }
}
