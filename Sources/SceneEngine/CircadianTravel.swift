import Foundation
import VitalsCore

/// 跨时区之后精神预报的相位过渡（规格 10.3「TRAVEL 期间相位按标签持续天数线性过渡到新时区的习惯起床时刻」，第 5.2 节 TRAVEL）。
///
/// 习惯起床是各夜**自己的**当地钟点的中位（`SceneInputsBuilder.habitualWakeSecondsOfDay`），所以落地之后 φ₂₄ 按新时区的习惯起床
/// 算——而身体钟还停在出发地。这里给出身体钟比新时区「落后」多少：落地后第一次醒来时是整段偏移变化（东飞 +8 h：身体钟的 φ₂₄ 在绝对
/// 时刻上晚 8 小时），之后按 TRAVEL 标签的持续天数（`ContextLabeler.travelDurationDays`：东向每时区 1 天、西向 0.5 天、封顶 7 天）
/// 线性收到 0。`TwoProcessModel.circadianPhase` 把它加在新时区的 φ₂₄ 上（φ₁₂ 跟着 φ₂₄ 走）。
///
/// 裁定（规格没细到这一层，2026-10-08）：
/// - 「落后」取偏移变化折到 (−12 h, 12 h]：+14 h 与 −10 h 对身体钟是同一个钟面，按近的一边挪；持续天数仍按标签（原始偏移差）算。
/// - 过渡起点 = 第一段新偏移的主睡眠醒来时刻；进度按这一天的起床时刻算（一天之内相位不动，同「单日起床早晚不动相位」）。
/// - 多段行程：上一段没走完的落后量带进下一段（折叠后再加这一段的偏移差），持续天数取上一段剩下的与这一段的较大者——与 TRAVEL
///   标签的倒计时（`TravelCountdown`：取剩余与新旅行天数的较大者）同一口径。
/// - 不到 TRAVEL 门槛的偏移变化（夏令时的 ±1 h）不过渡：照旧按新的当地钟点立刻换相位。
public struct CircadianTravel: Sendable, Equatable, Codable {
    /// 过渡起点：第一段新偏移的主睡眠的醒来时刻。
    public let start: Date
    /// 起点时身体钟比新时区落后的秒数，已折到 (−12 h, 12 h]：东飞为正（身体钟的 φ₂₄ 在绝对时刻上更晚），西飞为负。
    public let initialLag: TimeInterval
    /// 过渡天数（TRAVEL 标签的持续天数），> 0。
    public let transitionDays: Double

    public init(start: Date, initialLag: TimeInterval, transitionDays: Double) {
        self.start = start
        self.initialLag = initialLag
        self.transitionDays = transitionDays
    }

    private static let secondsPerDay: Double = 86_400

    /// `at` 时刻还剩的落后量：起点之前按整段，过渡结束之后为 0，中间线性。
    public func remainingLag(at: Date) -> TimeInterval {
        guard transitionDays > 0 else { return 0 }
        let progress = min(max(at.timeIntervalSince(start) / (transitionDays * Self.secondsPerDay), 0), 1)
        return initialLag * (1 - progress)
    }

    /// 过渡在 `at` 时刻是否已经走完。
    public func isFinished(at: Date) -> Bool {
        at.timeIntervalSince(start) >= transitionDays * Self.secondsPerDay
    }

    /// 秒数折到 (−12 h, 12 h]（一天的钟面上离 0 最近的一边）。
    public static func wrapped(_ seconds: TimeInterval) -> TimeInterval {
        let half = secondsPerDay / 2
        var value = seconds.truncatingRemainder(dividingBy: secondsPerDay)
        if value > half { value -= secondsPerDay }
        if value <= -half { value += secondsPerDay }
        return value
    }

    /// 由睡眠记录推出 `wakeTime` 这一天还在不在过渡里：醒来时刻不晚于 `wakeTime` 的非小睡睡眠按醒来时刻排序，相邻两段的偏移差够 TRAVEL
    ///（`ContextLabeler.travelDurationDays` > 0）就开一段过渡（多段行程按类型注释折叠）；走到 `wakeTime` 时过渡还没走完 → 返回它，
    /// 否则 nil。输入顺序不影响结果。
    public static func current(sleeps: [SleepRecord], wakeTime: Date) -> CircadianTravel? {
        let main = sleeps
            .filter { !$0.isNap && $0.end <= wakeTime }
            .sorted { lhs, rhs in
                if lhs.end != rhs.end { return lhs.end < rhs.end }
                return lhs.sleepID.rawValue < rhs.sleepID.rawValue
            }
        var travel: CircadianTravel?
        for index in main.indices.dropFirst() {
            let change = main[index].timezoneOffset - main[index - 1].timezoneOffset
            let days = ContextLabeler.travelDurationDays(offsetChangeSeconds: change)
            guard days > 0 else { continue }
            let start = main[index].end
            let carried = travel?.remainingLag(at: start) ?? 0
            let carriedDays = travel.map { max($0.transitionDays - start.timeIntervalSince($0.start) / secondsPerDay, 0) } ?? 0
            travel = CircadianTravel(start: start, initialLag: wrapped(carried + change), transitionDays: max(days, carriedDays))
        }
        guard let travel, !travel.isFinished(at: wakeTime), travel.initialLag != 0 else { return nil }
        return travel
    }
}
