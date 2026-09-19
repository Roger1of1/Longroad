import Foundation
import VitalsCore

/// 位置公式（规格 10.1）：u = (ML_sleep(昨夜) + ML_steps(steps) − ML_min) / (ML_max − ML_min)，钳 [0, 1]；
/// 虚线投影 û = u(min(封顶, steps + rate₁₂₀ × 剩余清醒分钟))。全部沿用阶梯的换算，不另造尺度。
public enum PositionMapper {

    /// 到此刻的位置。阶梯退化（max ≤ min）时回 0，不除零。
    public static func position(ladder: MicrolifeLadder, steps: Double) -> Double {
        let range = ladder.maximum - ladder.minimum
        guard range > 0, range.isFinite else { return 0 }
        let microlives = ladder.sleepMicrolives + ladder.stepMicrolives(atSteps: steps)
        return clampUnit((microlives - ladder.minimum) / range)
    }

    /// 傍晚能到哪：steps_proj = min(ladder.stepCap, steps + rate × max(0, minutesRemaining))。
    /// 速率或剩余分钟非有限时不外推（等于 `position`），不让 NaN 把投影推到封顶。
    public static func projection(ladder: MicrolifeLadder, steps: Double, ratePerMinute: Double, minutesRemaining: Double) -> Double {
        guard ratePerMinute.isFinite, minutesRemaining.isFinite, steps.isFinite else {
            return position(ladder: ladder, steps: steps)
        }
        let projected = Swift.min(ladder.stepCap, steps + ratePerMinute * Swift.max(0, minutesRemaining))
        return position(ladder: ladder, steps: projected)
    }

    static func clampUnit(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return Swift.min(1, Swift.max(0, value))
    }
}
