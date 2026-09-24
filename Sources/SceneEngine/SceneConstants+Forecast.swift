import Foundation
import VitalsCore

extension SceneConstants {

    // MARK: - 规格 10.3 精神预报模型（天气）、15 参数总表（核对日期 2026-09-19）

    /// 两过程模型 R(t) = S + C + W + E（Borbély 1982；时间常数 Achermann 等 1993；W 项 Åkerstedt & Folkard 1997；E 项本项目自加）。
    /// 全部以「阻力」为正方向（值越大越发沉），无量纲，S 归一到 [0, 1]。
    public enum Forecast {

        // MARK: Process S 时间常数（规格 10.3、15「τ_r / τ_d」；Achermann, Dijk, Brunner, Borbély 1993 脑电慢波活动拟合；人群置信高、个人低；固定）

        /// 清醒时 S 上升的时间常数 τ_r = 18.2 h：S(t) = 1 − (1 − S₀)·exp(−(t − t_wake)/τ_r)。
        public static let tauRiseHours: Double = 18.2
        /// 睡眠时 S 衰减的时间常数 τ_d = 4.2 h：S(t) = S_bed·exp(−(t − t_bed)/τ_d)。小睡同睡段。
        public static let tauDecayHours: Double = 4.2

        // MARK: 稳态起点与递推（规格 10.3「S₀ 由昨夜睡眠欠债定」、15「稳态起点」；由 τ 推出；置信高；固定）

        /// 16 h 醒 / 8 h 睡周期的稳态起床值 S₀ = 0.09（解析解 0.0928，规格取两位小数 0.09；稳态校验容差 ±0.005）。
        /// 递推起点（第一段 episode 之前 `recursionCycles` × 24 h 处）与 `usesSteadyStateStart` 直接取这个值。
        public static let steadyStateS0: Double = 0.09
        /// 稳态周期的醒段 16 h（缺记录周期按此补齐）。
        public static let steadyWakeHours: Double = 16
        /// 稳态周期的睡段 8 h（缺记录周期按此补齐）。
        public static let steadySleepHours: Double = 8
        /// 递推回溯的周期数：起点在第一段 episode 之前 7 × 24 h。
        public static let recursionCycles: Int = 7
        /// 裁定值，规格未给具体阈值：两段睡眠之间（或起点到第一段、最后一段到起床）醒段 > 36 h 视为「某周期没有任何记录」，
        /// 按 16 h 醒 / 8 h 睡补齐（简报核心规则「>36 h 无 episode」）。补齐方式见 `TwoProcessModel.imputedSegments`。
        public static let missingRecordGapHours: Double = 36

        // MARK: Process C 昼夜节律（规格 10.3、15「A₂₄ / A₁₂ / φ₂₄ / φ₁₂」）

        /// 24 h 分量幅度 A₂₄ = 0.18（Åkerstedt & Folkard 1997：C 幅 2.5 对 S 量程约 12，比值约 0.2）。置信 中。**待校准**（阶段 4）。
        public static let a24: Double = 0.18
        /// 12 h 午后低谷分量幅度 A₁₂ = 0.08（Monk 2005 午后低谷综述：约为 24 h 分量的三分之一）。置信 低。**待校准**（阶段 4 网格 `Calibration.a12Grid`）。
        public static let a12: Double = 0.08
        /// φ₂₄ = 习惯起床时刻 − 2 h（体温最低点在习惯起床前约 2 小时；Duffy & Wright 2005；Kräuchi 2002）。置信 中。固定。
        public static let phi24OffsetHours: Double = -2
        /// φ₁₂ = φ₂₄ + 9.5 h（午后低谷分量的峰在 14:00–15:00；Monk 2005）。置信 低。**待校准**。
        public static let phi12OffsetHours: Double = 9.5

        // MARK: W 睡眠惯性（规格 10.3、15「W₀ / τ_W」；Jewett 1999 睡眠惯性 30 分钟内消退；Åkerstedt & Folkard 1997；固定）

        /// W(t) = W₀·exp(−(t − t_wake)/τ_W)。
        /// 裁定值（2026-09-19，规格原值 0.30）：0.30 会让每天起床先雨 30 分钟（S₀ 0.09 + C(起床) 0.10 + 0.30 ≈ 0.49 ≥ θ + h），
        /// 组件一天第一眼是雨，语义变成「你不该起床」。降到 0.10 后睡满 7 h 的典型日起床时 R ≈ 0.32 < θ + h（最多多云），
        /// 睡 6.3 h 以下才在起床时入雨——雨留给欠觉的日子。置信 低（幅度是产品判断，τ_W 仍按文献）。
        public static let w0: Double = 0.10
        /// τ_W = 0.5 h。
        public static let tauWHours: Double = 0.5

        // MARK: E 运动后回落（规格 10.3、15「E₀ / τ_E」；运动后 1–2 小时心率与自主神经未回落，Stanley 2013；置信 低；**待校准**）

        /// E(t) = E₀·exp(−(t − t_end)/τ_E)，t ≥ t_end；无运动 0。E₀ = 0.20。阶段 4 网格 `Calibration.e0Grid`。
        public static let e0: Double = 0.20
        /// τ_E = 90 min。裁定值（2026-09-19，规格原值 60 min）：60 min 下运动结束后只能保证约 50 分钟不给晴，
        /// 与「运动后 1–2 小时未回落」的依据不符；90 min 使黄金日 09:00 结束的运动到 10:25 仍是雨、10:30 多云（≥ 75 分钟不给晴）。置信 低。
        public static let tauEMinutes: Double = 90

        // MARK: 三档阈值（规格 10.3、15「θ / 滞回」；由算例反推；置信 低；**待校准**）

        /// θ = 0.33：雨进入 R ≥ θ + h，退出 R < θ − h。阶段 4 网格 `Calibration.thetaGrid`。
        /// 核对注（2026-09-19）：按 A₁₂ = 0.08 的规格算例，8 h 睡眠典型日午后峰值 R ≈ 0.337 < θ + h = 0.35，滞回下午后**不入雨**；
        /// 规格算例标的六档「晴→多云→雨→多云→雨」只在「雨 = R ≥ θ 不带滞回、晴仍看 θ − h」下复现。常量按规格不动，事实写进 task-6-report。
        public static let theta: Double = 0.33
        /// 滞回半宽 h = 0.02（进入 θ + h、退出 θ − h；晴的判定也用 θ − h）。
        public static let hysteresis: Double = 0.02

        // MARK: 窗口（规格 10.3、15「晴的最短窗 / 预报窗」；一个读段 + 走动段的长度；置信 中；固定）

        /// 晴的最短窗 90 min：不是雨且 [now, now + 90 min] 上 max R < θ − h 才是晴。
        public static let sunnyMinimumWindow: TimeInterval = 90 * 60
        /// 预报窗 3 h。计划附录 B 裁定：在判定表里无独立作用（「多云 = 其余」已覆盖），保留给 Task 12 的
        /// Live Activity 内容状态携带未来 3 h 内的转换条目。
        public static let forecastWindow: TimeInterval = 3 * 3_600
        /// 时刻表与晴窗求值的栅格 5 min（裁定：与规格 4.2 的 5 分钟桶一致，取 `VitalsCore.HealthBuckets.length`）。
        public static let timelineStep: TimeInterval = HealthBuckets.length

        // MARK: 校准（规格 10.3「校准」；常量阶段 3 落地，校准例程阶段 4 Task 11 `ForecastCalibrator`）

        /// 唯一标签是 10.5 的会话自评（1–5）。≥ 40 条后在三个网格上取与自评 Spearman 相关最高的组合，每 4 周重跑，每次最多移动网格一步。
        public enum Calibration {
            /// 少于 40 条自评时用初值。
            public static let minimumRatings: Int = 40
            /// θ ∈ [0.25, 0.45]，步 0.02。
            public static let thetaGrid: (range: ClosedRange<Double>, step: Double) = (0.25...0.45, 0.02)
            /// A₁₂ ∈ [0.04, 0.16]，步 0.02。
            public static let a12Grid: (range: ClosedRange<Double>, step: Double) = (0.04...0.16, 0.02)
            /// E₀ ∈ [0, 0.4]，步 0.05。
            public static let e0Grid: (range: ClosedRange<Double>, step: Double) = (0...0.4, 0.05)
            /// 每 4 周重跑一次。
            public static let intervalWeeks: Int = 4
            /// 参数每次最多移动网格一步。
            public static let maxStepsPerRun: Int = 1
            /// 标签窗：只用参考时刻在最近 26 周内的标签（阶段 4 计划 Task 11，2026-09-24）。
            /// 裁定值，规格未给：半年够攒到 40 条以上（每周 2 场即 52 条），又让半年前的作息与季节不再牵着参数走。
            public static let labelWindowWeeks: Int = 26
            /// ρ 的并列容差：两组参数的 ρ 相差不超过它按并列处理（并列保持当前参数）。
            /// 裁定值，规格未给：中位秩上的 Pearson 在秩和、协方差上都是精确的（半整数与四分之一整数的和），只有最后的开方与除法各有一次
            /// 舍入（相对误差 ~1e-16）；1e-9 远大于舍入、远小于任何有意义的相关差（n = 40 时 ρ 的最小变化量约 1e-4）。（2026-09-24）
            public static let objectiveTolerance: Double = 1e-9
            /// 网格点按下标生成后量化到 10⁻⁶（乘 10⁶ 取整再除）：0.25 + 4 × 0.02 这类和带浮点尾差，量化后与十进制字面量（0.33）逐位相同，
            /// 移动后的参数与规格初值同一口径。三个网格的步长都只有两位小数。
            public static let gridScale: Double = 1_000_000
        }
    }
}
