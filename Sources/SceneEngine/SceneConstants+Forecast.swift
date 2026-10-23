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

        // MARK: E 运动后项（规格 10.3、15「E₀ / τ_E」；阶段 7 Task 26，裁定 R-P7-32、R-P7-F3；审计第 9 项、缺陷 15）

        /// 长或高强度锻炼（`WorkoutIntensity.longOrHard`）的 E₀ = +0.20：固定、不校准。运动后 1–2 小时心率与自主神经未回落
        ///（Stanley 2013）只对长或高强度的锻炼成立；E(t) = E₀·exp(−(t − t_end)/τ_E)，t ≥ t_end。
        public static let e0LongOrHard: Double = 0.20
        /// 一般锻炼（其余，以及时长不可知的识别到的运动）的 E₀ 初值 0：一次中等强度运动**提升**精力（Loy 2013 元分析 Δ = 0.47）、
        /// 疲劳不变——3.4.0 以前的「一切运动后 +0.20」与文献和「下雨就去走走」都相反。校准网格 [−0.2, 0.4]（`Calibration.e0GeneralGrid`），
        /// 可学到负值（提神：运动后更晴）。置信 低。
        public static let e0General: Double = 0
        /// τ_E = 90 min。裁定值（2026-09-19，规格原值 60 min）：60 min 下运动结束后只能保证约 50 分钟不给晴，
        /// 与「运动后 1–2 小时未回落」的依据不符；90 min 使黄金日 09:00 结束的长锻炼到 10:25 仍是雨、10:30 多云（≥ 75 分钟不给晴）。置信 低。
        public static let tauEMinutes: Double = 90

        /// 锻炼类别的界（R-P7-32；校准清单第 73 条）：≥ 60 分钟，或 zone 4–5 合计 ≥ 10 分钟 → 长或高强度。
        public enum WorkoutClass {
            /// 时长 ≥ 60 分钟算长。裁定值（R-P7-32）：一小时以上的持续运动后疲劳感与自主神经恢复都明显拖长（Stanley 2013）。置信 低。
            public static let longMinimumMinutes: Double = 60
            /// zone 4–5 合计 ≥ 10 分钟算高强度（R-P7-32）。置信 低。
            public static let hardZoneMinimumMinutes: Double = 10
            /// 高强度的心率区间（下标即区间号，与 `WorkoutRecord.zoneDurations` 同一口径）。
            public static let hardZones: [Int] = [4, 5]
        }

        // MARK: D 慢性睡眠债（阶段 7 Task 26，裁定 R-P7-32、R-P7-F1、R-P7-F2；Van Dongen 2003；McCauley 2009）

        /// R += κ·D。D（小时）= 近 14 天每个完整清醒段（最近一段除外——S₀ 已经带着它，R-P7-F2）超出临界清醒时长的部分，按时间常数
        /// 7 天指数漏积（起床时刻求值，当天不变）。经典 S 过程每夜几乎清零，抓不到慢性限睡的累积缺口（Van Dongen 2003：连续 14 天
        /// 每晚 6 h 的缺口近线性累积；McCauley 2009）。
        public enum SleepDebt {
            /// 临界清醒时长 16 h。裁定值（R-P7-F1，计划 R-P7-32 写 15.84 h）：Van Dongen 2003 的估计是 15.84 h（标准误 0.73 h），
            /// 16 h 与它差 0.22 个标准误，统计上分不开；它就是 S 过程自己的稳态醒段（`steadyWakeHours`）——取 15.84 h 时 16 / 8 稳态
            /// 每天记 0.16 h 债，模型的 S 说 16 / 8 是稳态、D 却说它在慢慢欠债，自相矛盾；也与计划写死的「稳态 8 h：D = 0、算例不变、
            /// 3.5.0 在稳态睡眠下与 3.4.0 逐位相同」冲突。Van Dongen 2003 的 8 h 在床组 14 天内表现稳定，同样支持 D(8 h) = 0。置信 中。
            public static let criticalWakeHours: Double = 16
            /// 漏积的时间常数 7 天（R-P7-32）。一段清醒超出的部分过 7 天剩 1/e。置信 低（McCauley 2009 的慢过程时间常数量级）。
            public static let timeConstantDays: Double = 7
            /// 只看结束在起床前 14 天内的清醒段（R-P7-32；Van Dongen 2003 的 14 天限睡期）。
            public static let windowDays: Double = 14
            /// κ = 0.006（R-P7-32，预注册；网格 `Calibration.kappaGrid`）。连续 15 夜每晚 6 h（14 个 18 h 清醒段、每段超出 2 h，最近一段
            /// 留给 S）→ D ≈ 10.6 h、κ·D ≈ 0.064。计划的「≈ +0.10」是 15.84 h、含最近一天、无限历史下的不动点
            /// 2.16 / (1 − e^(−1/7)) × 0.006 ≈ 0.097；按预注册的 κ、7 天、14 天窗与 R-P7-F1 / F2 的口径是 0.064（R-P7-F1）。
            /// 网格上限 0.012 给 0.127，标签支持时校准能走到。置信 低，交真实数据（校准清单第 73 条）。
            public static let kappa: Double = 0.006
        }

        // MARK: 三档阈值（规格 10.3、15「θ / 滞回」；由算例反推；置信 低；**待校准**）

        /// θ = 0.33：雨进入 R ≥ θ + h，退出 R < θ − h。阶段 4 网格 `Calibration.thetaGrid`。
        /// 核对注（2026-09-19）：按 A₁₂ = 0.08，8 h 睡眠典型日午后峰值 R ≈ 0.337 < θ + h = 0.35，滞回下午后**不入雨**——雨留给欠觉的日子；
        /// 规格 10.3 的算例已按此改写。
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

        // MARK: 校准（规格 10.3「校准」；常量阶段 3 落地，校准例程阶段 4 Task 11 `ForecastCalibrator`；阶段 7 Task 26 扩到四维）

        /// Labels: since SceneEngine 3.7.0 (LP2) only check-in `.energy` labels (`ForecastCalibrator.trainsEnergyForecast`); R-P7-32's
        /// set (10.5 session ratings ∪ check-in energy, R-P7-F5) applied up to 3.6.0. With ≥ 30 such labels, the combination on the four
        /// grids with the highest Spearman correlation to the labels is chosen; rerun every 4 weeks, each parameter moving at most one
        /// grid step per run.
        public enum Calibration {
            /// Below 30 energy labels the initial values are used (R-P7-32; stage 4 needed 40 session ratings; since 3.7.0 only check-in
            /// energy answers count; user request: open up after about 20–30 answers).
            public static let minimumLabels: Int = 30
            /// θ ∈ [0.25, 0.45]，步 0.02。
            public static let thetaGrid: (range: ClosedRange<Double>, step: Double) = (0.25...0.45, 0.02)
            /// A₁₂ ∈ [0.04, 0.16]，步 0.02。
            public static let a12Grid: (range: ClosedRange<Double>, step: Double) = (0.04...0.16, 0.02)
            /// 一般锻炼的 E₀ ∈ [−0.2, 0.4]，步 0.05（R-P7-32：可学到「提神」）。长或高强度的 E₀ 固定、不在网格里。
            public static let e0GeneralGrid: (range: ClosedRange<Double>, step: Double) = (-0.2...0.4, 0.05)
            /// κ ∈ {0, 0.003, 0.006, 0.012}（R-P7-32，预注册；初值两侧各半倍、一倍，0 = 关掉 D）。按下标移动一格。
            public static let kappaGrid: [Double] = [0, 0.003, 0.006, 0.012]
            /// 每 4 周重跑一次。
            public static let intervalWeeks: Int = 4
            /// 参数每次最多移动网格一步（四维时候选 ≤ 3⁴ = 81 个）。
            public static let maxStepsPerRun: Int = 1
            /// 标签窗：只用参考时刻在最近 26 周内的标签（阶段 4 计划 Task 11，2026-09-24）。
            /// 裁定值，规格未给：半年够攒到 30 条以上，又让半年前的作息与季节不再牵着参数走。
            public static let labelWindowWeeks: Int = 26
            /// ρ 的并列容差：两组参数的 ρ 相差不超过它按并列处理（并列保持当前参数）。
            /// 裁定值，规格未给：中位秩上的 Pearson 在秩和、协方差上都是精确的（半整数与四分之一整数的和），只有最后的开方与除法各有一次
            /// 舍入（相对误差 ~1e-16）；1e-9 远大于舍入、远小于任何有意义的相关差（n = 30 时 ρ 的最小变化量约 1e-4）。（2026-09-24）
            public static let objectiveTolerance: Double = 1e-9
            /// 网格点按下标生成后量化到 10⁻⁶（乘 10⁶ 取整再除，再加 0 把 −0 变 +0）：0.25 + 4 × 0.02 这类和带浮点尾差，量化后与十进制
            /// 字面量（0.33）逐位相同，移动后的参数与规格初值同一口径。三个等步网格的步长都只有两位小数。
            public static let gridScale: Double = 1_000_000
        }

        // MARK: 记分卡（阶段 7 Task 26，裁定 R-P7-32、R-P7-F6；用户需求 P2-11「显示过去预报的命中率」；校准清单第 73 条、实机第 32 项）

        /// 近 26 周每条标签参考时刻的天气档对标签三分档的命中率，与两个基线（恒报多云、照抄前一条标签的档）并列。
        public enum Scorecard {
            /// 少于 20 条可评分的标签不出记分卡（R-P7-32；Wilson 区间在 n = 20 时半宽约 ±0.2，再少就只剩噪声）。
            public static let minimumLabels: Int = 20
            /// 评分窗与校准的标签窗相同（26 周）。
            public static let windowWeeks: Int = Calibration.labelWindowWeeks
            /// 标签三分档：1–2 低、3 中、4–5 高（R-P7-32）。雨 ↔ 低、多云 ↔ 中、晴 ↔ 高。
            public static let lowRatings: ClosedRange<Int> = 1...2
            public static let midRating: Int = 3
            public static let highRatings: ClosedRange<Int> = 4...5
            /// Wilson 95% 区间的 z（Φ⁻¹(0.975)；与 `InsightsConstants.CheckIn.wilsonZ95` 同一个数，本包不依赖 Insights）。
            public static let wilsonZ95: Double = 1.959_963_984_540_054
            /// 与基线的配对比较（精确 McNemar，双侧）的显著性水平（R-P7-F6）。
            public static let comparisonAlpha: Double = 0.05
        }
    }
}
