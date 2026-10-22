import Foundation
import VitalsCore

/// 两过程模型（规格 10.3）：R(t) = S(t) + C(t) + W(t) + E(t) + D。纯函数、确定性；时刻由调用方传入。
///
/// - S：清醒时 S = 1 − (1 − S_prev)·exp(−Δt/τ_r)，睡眠时 S = S_prev·exp(−Δt/τ_d)。S₀ 由 `homeostaticAtWake` 递推得到。
/// - C：C = A₂₄·cos(2π(t − φ₂₄)/24 h) + A₁₂·cos(2π(t − φ₁₂)/12 h)，φ₂₄ = 当地当日习惯起床时刻 − 2 h，φ₁₂ = φ₂₄ + 9.5 h。
///   单日起床早晚不动相位；跨时区之后 φ₂₄ 再加身体钟还落后的那一段，按 TRAVEL 标签的持续天数线性收到 0（`CircadianTravel`，3.6.0）。
/// - W：W = W₀·exp(−(t − t_wake)/τ_W)。
/// - E：E = E₀·exp(−(t − t_end)/τ_E)，t ≥ t_end；无运动 0。E₀ 按最近一次运动的类别（阶段 7 Task 26）：长或高强度 +0.20（固定），
///   一般锻炼取个人参数 `e0General`（初值 0，可为负——提神）。
/// - D：慢性睡眠债项 κ·D（`SleepDebtTerm`，阶段 7 Task 26），起床时刻求值、当天不变。D = 0 时 R 与 3.4.0 逐位相同（不做 `+ 0`）。
///
/// `components(at:)` 对 t < t_wake 把 Δt 钳为 0（S = S₀、W = W₀）：预报只定义在起床之后，钳住是为了有界，不是建模。
///
/// Daytime sleep (3.7.0, LP1): completed daytime sleep known at issue time (`ForecastInputs.daytimeSleep`) propagates S through the
/// sleep (asleep decay, then awake rise from the new value) and restarts W from W₀ at its end (declared assumption: the main-wake
/// W₀ and τ_W are reused). Without such sleep, or before it starts, every value is the 3.6.0 one, bitwise (`DaytimeSleep`).
public enum TwoProcessModel {

    private typealias Forecast = SceneConstants.Forecast
    private static let secondsPerHour: Double = 3_600
    private static let secondsPerDay: Double = 86_400

    // MARK: - S₀

    /// 今晨起床时刻的 S₀（规格 10.3「S₀ 由昨夜睡眠欠债定」）。
    ///
    /// 起点 = 第一段 episode 之前 `recursionCycles` × 24 h 处，S = `steadyStateS0`；把 [起点, wakeTime] 按 episodes 切成醒 / 睡交替段逐段递推；
    /// 小睡同睡段。醒段 > `missingRecordGapHours` 视为缺记录，按 16 h 醒 / 8 h 睡补齐（`imputedSegments`）。
    /// `usesSteadyStateStart` 或没有任何 episode（裁定）→ 直接 S₀ = `steadyStateS0`。
    public static func homeostaticAtWake(inputs: ForecastInputs, parameters: ForecastParameters) -> Double {
        if inputs.usesSteadyStateStart { return Forecast.steadyStateS0 }
        let wake = inputs.wakeTime
        // 输入顺序与重叠不影响结果：按 (start, end) 排序，裁掉起床之后的部分，零长与倒置段丢弃。
        let episodes = inputs.episodes
            .filter { $0.end > $0.start && $0.start < wake }
            .sorted { lhs, rhs in
                if lhs.start != rhs.start { return lhs.start < rhs.start }
                return lhs.end < rhs.end
            }
        guard let first = episodes.first else { return Forecast.steadyStateS0 }

        var s = Forecast.steadyStateS0
        var cursor = first.start.addingTimeInterval(-Double(Forecast.recursionCycles) * secondsPerDay)
        for episode in episodes {
            let bedStart = max(episode.start, cursor)
            let bedEnd = min(episode.end, wake)
            guard bedEnd > bedStart else { continue }   // 被前一段完全覆盖
            s = advanceAwake(s, seconds: bedStart.timeIntervalSince(cursor), endsWithWake: true, parameters: parameters)
            s = decayAsleep(s, seconds: bedEnd.timeIntervalSince(bedStart), parameters: parameters)
            cursor = bedEnd
        }
        // 最后一段到起床：通常为 0；有缺口时按「以睡结尾」补齐（起床时刻是醒的瞬间）。
        s = advanceAwake(s, seconds: wake.timeIntervalSince(cursor), endsWithWake: false, parameters: parameters)
        return s
    }

    // MARK: - 分量与总阻力

    /// t 时刻的五个分量（D 当天不变）。
    public static func components(
        at t: Date,
        inputs: ForecastInputs,
        s0: Double,
        parameters: ForecastParameters
    ) -> (s: Double, c: Double, w: Double, e: Double, d: Double) {
        Evaluator(inputs: inputs, s0: s0, parameters: parameters).components(at: t)
    }

    /// R(t) = S + C + W + E + D。
    public static func resistance(at t: Date, inputs: ForecastInputs, s0: Double, parameters: ForecastParameters) -> Double {
        Evaluator(inputs: inputs, s0: s0, parameters: parameters).resistance(at: t)
    }

    /// E(t) = E₀·exp(−(t − t_end)/τ_E)，t ≥ t_end；无运动或 t 在结束之前为 0。E₀ = `parameters.e0(for: intensity)`：
    /// 长或高强度 +0.20、一般锻炼（含 nil）取 `e0General`（可为负）。E₀ = 0 时恰为 0。
    /// 只依赖运动结束时刻、类别与参数，不需要 S₀ 与昼夜相位：只要 E 的调用方（场景合成的 `exerciseRecovery`）不必先递推 S₀、再建日历。
    public static func exerciseRecovery(
        at t: Date, lastWorkoutEnd: Date?, intensity: WorkoutIntensity?, parameters: ForecastParameters
    ) -> Double {
        guard let workoutEnd = lastWorkoutEnd, t >= workoutEnd else { return 0 }
        let e0 = parameters.e0(for: intensity)
        guard e0 != 0 else { return 0 }
        return e0 * exp(-t.timeIntervalSince(workoutEnd) / (parameters.tauEMinutes * 60))
    }

    /// 同一组输入上反复求 R(t) 的求值器（一张时刻表约 200 个栅格点）。φ₂₄ / φ₁₂ 与慢性睡眠债项只依赖输入，在构造时算一次——
    /// 逐点求值时每次都要建一次 Calendar 求当地零点，那是时刻表的主要开销。各分量的算式与逐点求值一字不差，结果逐位相同。
    struct Evaluator {
        let inputs: ForecastInputs
        let s0: Double
        let parameters: ForecastParameters
        let phi24: Date
        let phi12: Date
        /// κ·D（`SleepDebtTerm.resistance`），当天不变。
        let debt: Double
        /// Daytime sleep known at issue time with S propagated (3.7.0, `DaytimeSleep.segments`). Empty → the 3.6.0 path, bitwise.
        let naps: [DaytimeSleep.Segment]

        init(inputs: ForecastInputs, s0: Double, parameters: ForecastParameters) {
            self.inputs = inputs
            self.s0 = s0
            self.parameters = parameters
            phi24 = TwoProcessModel.circadianPhase(inputs: inputs)
            phi12 = phi24 + parameters.phi12OffsetHours * secondsPerHour
            debt = SleepDebtTerm.resistance(inputs: inputs, parameters: parameters)
            naps = DaytimeSleep.segments(inputs: inputs, s0: s0, parameters: parameters)
        }

        /// Up to and including the start of the first known daytime sleep, S and W are the 3.6.0 expressions unchanged; after it they
        /// follow `DaytimeSleep.adjusted` (3.7.0). C, E and D never depend on daytime sleep.
        func components(at t: Date) -> (s: Double, c: Double, w: Double, e: Double, d: Double) {
            let sinceWake = max(0, t.timeIntervalSince(inputs.wakeTime))
            var s = 1 - (1 - s0) * exp(-sinceWake / (parameters.tauRiseHours * secondsPerHour))
            var w = parameters.w0 * exp(-sinceWake / (parameters.tauWHours * secondsPerHour))
            if !naps.isEmpty, let segment = naps.last(where: { $0.start < t }) {
                let adjusted = DaytimeSleep.adjusted(segment, at: t, mainWakeInertia: w, parameters: parameters)
                s = adjusted.s
                w = adjusted.w
            }
            let c = parameters.a24 * cos(2 * .pi * (t.timeIntervalSince(phi24)) / secondsPerDay)
                + parameters.a12 * cos(2 * .pi * (t.timeIntervalSince(phi12)) / (secondsPerDay / 2))
            let e = TwoProcessModel.exerciseRecovery(
                at: t, lastWorkoutEnd: inputs.lastWorkoutEnd, intensity: inputs.lastWorkoutIntensity, parameters: parameters
            )
            return (s, c, w, e, debt)
        }

        /// R(t) = S + C + W + E + D（加法顺序固定）。D = 0 时不加这一项：结果与 3.4.0 的 S + C + W + E 逐位相同
        ///（`x + 0` 会把 −0 变成 +0，虽然 R 实际上碰不到 −0，不加最干净）。
        func resistance(at t: Date) -> Double {
            let parts = components(at: t)
            let base = parts.s + parts.c + parts.w + parts.e
            return parts.d == 0 ? base : base + parts.d
        }
    }

    /// φ₂₄ 的绝对时刻：起床当日（当地，固定偏移日历）的 00:00 + 习惯起床钟点 + φ₂₄ 偏移（−2 h）。
    /// C 的两个分量周期都整除 24 h，锚在哪一天不改变数值；锚在起床当日让 |t − φ| 不超过一两天，cos 的自变量不累积。
    /// 跨时区的过渡里（`inputs.travel`）再加起床那一刻还剩的落后量；没有过渡时不加（与 3.5.0 逐位相同）。
    static func circadianPhase(inputs: ForecastInputs) -> Date {
        let calendar = Calendar.deterministic(offset: inputs.timezoneOffset)
        let dayStart = calendar.startOfDay(for: inputs.wakeTime)
        let settled = dayStart.addingTimeInterval(inputs.habitualWakeSecondsOfDay + Forecast.phi24OffsetHours * secondsPerHour)
        guard let travel = inputs.travel else { return settled }
        let lag = travel.remainingLag(at: inputs.wakeTime)
        return lag == 0 ? settled : settled.addingTimeInterval(lag)
    }

    // MARK: - 递推的段

    /// 醒段：S = 1 − (1 − S_prev)·exp(−Δt/τ_r)。
    static func awake(_ s: Double, seconds: TimeInterval, parameters: ForecastParameters) -> Double {
        1 - (1 - s) * exp(-seconds / (parameters.tauRiseHours * secondsPerHour))
    }

    /// 睡段（含小睡）：S = S_prev·exp(−Δt/τ_d)。
    static func decayAsleep(_ s: Double, seconds: TimeInterval, parameters: ForecastParameters) -> Double {
        s * exp(-seconds / (parameters.tauDecayHours * secondsPerHour))
    }

    /// 两次睡眠之间的醒段：≤ 36 h 直接按醒段推进；> 36 h 视为缺记录，按 `imputedSegments` 补齐后逐段推进。
    static func advanceAwake(_ s: Double, seconds: TimeInterval, endsWithWake: Bool, parameters: ForecastParameters) -> Double {
        guard seconds > 0 else { return s }
        let hours = seconds / secondsPerHour
        guard hours > Forecast.missingRecordGapHours else { return awake(s, seconds: seconds, parameters: parameters) }
        var value = s
        for segment in imputedSegments(gapHours: hours, endsWithWake: endsWithWake) {
            value = segment.isAsleep
                ? decayAsleep(value, seconds: segment.hours * secondsPerHour, parameters: parameters)
                : awake(value, seconds: segment.hours * secondsPerHour, parameters: parameters)
        }
        return value
    }

    /// 缺记录缺口的补齐（裁定；简报核心规则「按 16 h 醒 / 8 h 睡补齐」没规定余数怎么放）：
    ///
    /// - 以醒结尾（缺口后面是一段记录到的睡眠）：`[醒 w₀] + [睡 8, 醒 16] × k`，k = round((G − 16)/24) ≥ 1，w₀ = G − 24k ∈ [4, 28)。
    /// - 以睡结尾（缺口后面是起床时刻）：`[醒 w₀, 睡 8] + [醒 16, 睡 8] × (k − 1)`，k = round(G/24) ≥ 1，w₀ = G − 24k + 16 ∈ [4, 28)。
    ///
    /// 余数一律放在离记录最远的第一段醒里，紧邻记录的段保持规范的 16 / 8 节律；
    /// 这样 7 × 24 h 的起点缺口正好推到稳态 S_bed（0.623），单夜记录也能得到稳态 S₀。
    /// 调用方保证 `gapHours > missingRecordGapHours`（否则 w₀ 可能为负）。
    static func imputedSegments(gapHours: Double, endsWithWake: Bool) -> [(hours: Double, isAsleep: Bool)] {
        let wakeHours = Forecast.steadyWakeHours
        let sleepHours = Forecast.steadySleepHours
        let cycleHours = wakeHours + sleepHours
        var segments: [(hours: Double, isAsleep: Bool)] = []
        if endsWithWake {
            let cycles = max(1, Int(((gapHours - wakeHours) / cycleHours).rounded(.toNearestOrAwayFromZero)))
            segments.append((gapHours - Double(cycles) * cycleHours, false))
            for _ in 0..<cycles {
                segments.append((sleepHours, true))
                segments.append((wakeHours, false))
            }
        } else {
            let cycles = max(1, Int((gapHours / cycleHours).rounded(.toNearestOrAwayFromZero)))
            segments.append((gapHours - Double(cycles) * cycleHours + wakeHours, false))
            segments.append((sleepHours, true))
            for _ in 1..<cycles {
                segments.append((wakeHours, false))
                segments.append((sleepHours, true))
            }
        }
        return segments
    }
}
