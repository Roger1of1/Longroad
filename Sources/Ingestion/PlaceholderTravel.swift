import Foundation
import VitalsCore

/// 占位行是否在旅行里（阶段 4 收口，控制者裁定 R4-C-4；规格 9.2「当日不带 TRAVEL」）。
///
/// 引擎不给占位行打标签（`ContextLabelSequencer`：没有观测，标签无从判），实验周分析于是把旅行途中没戴 WHOOP 那一天的读段判成合格。
/// 旅行却不需要当夜的观测：倒计时是按行走的，时区偏移在空洞两端都看得到。占位行按 TRAVEL 算 ⇔ 下面任一成立：
/// - (a) **旅行倒计时在这一行仍未走完**：与引擎的标签序列器同一个 `TravelCountdown`（占位行同样消耗一天），从周期表的第一个周期起
///   按引擎的行序推进到这一行——行序与 `FeatureRowBuilder` / `FeatureRowLocator` 同一规则：相邻真实周期开始相距
///   > `missingCycleGapThreshold`（36 h）时，从前一真实周期开始每 `nominalCycleLength`（24 h）插一行，直到与下一周期 ≤ 36 h；
///   库里最后一个周期之后的占位行（`FeatureRowLocator` 认定一定会插的那些）照同一步长接着数。
/// - (b) **旅行发生在空洞里**：空洞之后的下一个真实周期相对空洞之前的最后一个真实周期，时区偏移的变化足以触发 TRAVEL
///   （`ContextLabeler.travelDurationDays(offsetChangeSeconds:) > 0`，即 ≥ 2 小时；夏令时的 1 小时不算）。不知道是哪天出发的，
///   空洞里的每一个占位行都按 TRAVEL。下一个真实周期还没落库时不判这一条（只看 (a)）。
///
/// 只在分析侧判、不改引擎的标签表：占位行没有观测，TRAVEL 对滤波本来就不起作用，但标签表进 `FeatureRowDigest`、`DailyEngineOutput.labels`
/// 与下游（状态项、微生命、动作），改它是引擎输出的变化；实验合格判定只需要知道这一天在不在旅行里。
///
/// 周期表只是库里取到的一段时，倒计时从这一段的第一个周期起算（它之前的偏移变化看不到，按 0）。周分析从最早单元往前回看
/// `analysisContextLookback`（14 天）取周期，**另加这之前的最后一个周期**（`ExperimentAnalysisJob.contextCycles`）：没戴 WHOOP 的空洞
/// 跨过取数起点时，窗内第一个周期的偏移差要对着它算；旅行最长 `ContextLabeler.maximumTravelDays`（7 天），单元所在的行因此与整表起算相同。
/// 纯函数，与周期的传入顺序无关（按 `FeatureRowBuilder.sortedByStart` 排）。
public struct PlaceholderTravel: Sendable {
    /// 按 (开始, 周期号) 升序。
    private let cycles: [CycleRecord]
    /// 第 i 个真实周期那一行处理完之后的倒计时。
    private let countdownAfter: [TravelCountdown]

    public init(cycles: [CycleRecord]) {
        let sorted = FeatureRowBuilder.sortedByStart(cycles)
        var countdown = TravelCountdown()
        var after: [TravelCountdown] = []
        after.reserveCapacity(sorted.count)
        var previous: CycleRecord?
        for cycle in sorted {
            if let previous {
                // 与 `FeatureRowBuilder.rows` 插占位行的循环逐项相同（同一阈值、同一步长、同一累加）。
                var cursor = previous.start
                while cycle.start.timeIntervalSince(cursor) > FeatureRowBuilder.missingCycleGapThreshold {
                    cursor = cursor.addingTimeInterval(FeatureRowBuilder.nominalCycleLength)
                    countdown.advancePlaceholderRow()
                }
            }
            _ = countdown.advanceRealRow(timezoneOffset: cycle.timezoneOffset)
            after.append(countdown)
            previous = cycle
        }
        self.cycles = sorted
        self.countdownAfter = after
    }

    /// `slot` 是占位行且按上面 (a) 或 (b) 在旅行里。真实周期（它们的 TRAVEL 由引擎打在输出里）、早于第一个周期的行为 false。
    public func isTravelling(_ slot: FeatureRowSlot) -> Bool {
        guard slot.isPlaceholder, let anchor = lastIndex(startingAtOrBefore: slot.start) else { return false }
        if anchor + 1 < cycles.count {
            let change = cycles[anchor + 1].timezoneOffset - cycles[anchor].timezoneOffset
            if ContextLabeler.travelDurationDays(offsetChangeSeconds: change) > 0 { return true }
        }
        // 占位行开始 = 锚定周期开始 + k × 24 h（逐次累加；取整只为吸收累加的末位误差）。
        let steps = Int((slot.start.timeIntervalSince(cycles[anchor].start) / FeatureRowBuilder.nominalCycleLength).rounded())
        guard steps >= 1 else { return false }
        var countdown = countdownAfter[anchor]
        for _ in 1..<steps {
            countdown.advancePlaceholderRow()
        }
        return countdown.advancePlaceholderRow()
    }

    /// 开始 ≤ `date` 的最后一个周期的下标（二分）；没有为 nil。
    private func lastIndex(startingAtOrBefore date: Date) -> Int? {
        var low = 0
        var high = cycles.count
        while low < high {
            let middle = (low + high) / 2
            if cycles[middle].start <= date {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low > 0 ? low - 1 : nil
    }
}
