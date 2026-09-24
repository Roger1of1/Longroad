import Foundation
import ModelEngine
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures

/// Task 14 的选择夹具：安静序列、按源造序列、决定输入、当地钟点与确定性的伪随机数。
///
/// 钟点约定：周期 t 的「决定日」是夜 t 醒来的那个当地日（`ActionDayFixtures.localMidnight(day: t + 1)`），
/// 决定缺省在那天 08:00；日历是 +08:00 的公历（与 `ActionDayFixtures.offset` 同一时区）。
enum SelectionFixtures {

    /// +08:00 的公历。
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: Int(ActionDayFixtures.offset)) ?? .gmt
        return calendar
    }()

    /// 今天的下标。
    static let t = 100

    /// 周期 `day` 的决定日的当地 `hour:minute`（hour 可以 ≥ 24，表示次日）。
    static func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        F.localMidnight(day: day + 1).addingTimeInterval(TimeInterval(hour * 3_600 + minute * 60))
    }

    /// 安静序列 [from, last]：没有任何源成立。前一白天 strain 在 5…14 间轮转（P90 = 13.1，永远凑不出连续两个 ≥ P90）。
    static func quiet(
        from: Int = 40, through last: Int = t, _ configure: (Int, inout ActionDayFixtures.DayDraft) -> Void = { _, _ in }
    ) -> [ActionDay] {
        F.series(from...last) { index, draft in
            draft.strain = 5 + Double(index % 10)
            configure(index, &draft)
        }
    }

    /// 让 `sources` 在今天（序列末日 `last`）同时成立的序列；`acute` = 今夜急性黄。其余日子安静。
    /// - stepsDrift：今天有步数行为发现。
    /// - behaviorAge：昨天与今天都只走 3,000 步（Y = 2.2）。
    /// - microlifeDip：最近 7 天微生命 −1.5（60 日中位 0.5）。
    /// - lateOnset：昨夜 00:30 入睡（中位 23:00，晚 90 分钟）。
    /// - sleepDebt：睡 6 h 40 min、需求 7 h 30 min（欠 50 分钟 → M = 50）。
    /// - hrvBelowBand：带下；hrvDailyDrop：Kiviniemi 且 d = −0.3；consecutiveHardDays：前两个白天 strain 20。
    static func with(
        _ sources: Set<TriggerSource>,
        from: Int = 40,
        through last: Int = t,
        _ configure: (Int, inout ActionDayFixtures.DayDraft) -> Void = { _, _ in }
    ) -> [ActionDay] {
        quiet(from: from, through: last) { index, draft in
            if sources.contains(.behaviorAge), index >= last - 1 { draft.steps = 3_000 }
            if sources.contains(.microlifeDip), index > last - 7 { draft.microlives = -1.5 }
            if sources.contains(.consecutiveHardDays), index >= last - 1 { draft.strain = 20 }
            if index == last {
                draft.engine = F.engine(
                    yellow: sources.contains(.acute),
                    band: sources.contains(.hrvBelowBand) ? .below : .within,
                    kiviniemi: sources.contains(.hrvDailyDrop),
                    deviation: sources.contains(.hrvDailyDrop) ? -0.3 : 0.02,
                    stepsDecline: sources.contains(.stepsDrift)
                )
                if sources.contains(.lateOnset) { draft.onset = 30 }
                if sources.contains(.sleepDebt) {
                    draft.tst = F.duration(hours: 6, minutes: 40)
                    draft.need = F.duration(hours: 7, minutes: 30)
                }
            }
            configure(index, &draft)
        }
    }

    /// 以序列末日为今天、其余为历史的决定输入。
    static func inputs(
        _ days: [ActionDay],
        issued: [IssuedAction] = [],
        yesterday: DailyActionDecision? = nil,
        adoption: AdoptionOutcome? = nil,
        context: TriggerContext = F.context(),
        deviceInconsistent: Bool = false,
        decidedAt: Date? = nil,
        calendar: Calendar = calendar
    ) -> DayDecisionInputs {
        guard let today = days.last else {
            preconditionFailure("夹具序列不能为空")
        }
        return DayDecisionInputs(
            today: today,
            history: Array(days.dropLast()),
            issued: issued,
            yesterdayDecision: yesterday,
            yesterdayAdoption: adoption,
            context: context,
            deviceInconsistent: deviceInconsistent,
            decidedAt: decidedAt ?? at(today.dayIndex, 8),
            calendar: calendar
        )
    }

    /// `inputs(...)` 的决定。
    static func decide(
        _ days: [ActionDay],
        issued: [IssuedAction] = [],
        yesterday: DailyActionDecision? = nil,
        adoption: AdoptionOutcome? = nil,
        context: TriggerContext = F.context(),
        deviceInconsistent: Bool = false,
        decidedAt: Date? = nil
    ) -> DailyActionDecision {
        ActionSelector.decideDay(inputs(
            days, issued: issued, yesterday: yesterday, adoption: adoption, context: context,
            deviceInconsistent: deviceInconsistent, decidedAt: decidedAt
        ))
    }

    /// 一条已投放记录。
    static func issued(_ action: ActionID, on day: Int, variant: Int = 0, after consolidated: ActionID? = nil) -> IssuedAction {
        IssuedAction(dayIndex: day, action: action, variant: variant, consolidatedAfter: consolidated)
    }

    /// 排序键固定的 JSON（事件 `detail` 的 CanonicalJSON 口径）：用来断言「逐位相同」。
    static func canonicalJSON<Value: Encodable>(_ value: Value) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        encoder.dateEncodingStrategy = .secondsSince1970
        return try encoder.encode(value)
    }

    /// 与 `canonicalJSON` 配对的解码器。
    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }()
}

/// 确定性伪随机数（SplitMix64）：合成序列用，测试之间逐位可复现。只在测试里用，包内禁止随机数。
struct SplitMix64 {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// [0, 1) 上的均匀数。
    mutating func unit() -> Double {
        Double(next() >> 11) / Double(UInt64(1) << 53)
    }

    /// [lower, upper] 上的均匀整数。
    mutating func int(_ range: ClosedRange<Int>) -> Int {
        range.lowerBound + Int(next() % UInt64(range.count))
    }
}
