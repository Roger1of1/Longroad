import Foundation
import VitalsCore

/// `docs/field-validation.md` 第 0 项：WHOOP 周期模型的方向，在库里的**全部**周期上逐条核对。纯函数。
///
/// 文档模型（实现采用的，规格 4.3 / R-1-1）：周期 = 主睡眠**入睡** → 下次入睡；recovery 属周期**首**那一觉；
/// strain 是 [主睡眠结束, 下一周期开始) 那个白天的。相反模型：周期 = 醒来 → 下次醒来；recovery 属周期**末**那一觉；
/// 白天在周期里的睡眠**之前**。三项核对各自给出「符合文档 / 呈相反特征 / 两者都不符 / 不适用」：
///
/// 1. **入睡**：`cycle.start` 与最近一条非小睡的 `start` 相差 ≤ `DayBoundary.onsetTolerance`（30 分钟）→ 文档；
///    否则与最近一条非小睡的 `end` 相差 ≤ 30 分钟（周期在醒来时开始）→ 相反；前后 `searchRadius` 内都没有非小睡 → 不适用；其余 → 不符。
///    **不**经 recovery 配对：这一项要独立于第 2 项。
/// 2. **recovery 指向**：recovery 的 `sleep_id` 指向的那条睡眠，入睡或醒来任一端与周期首相接（±30 分钟）→ 文档（周期首那一觉）；
///    与周期末相接 → 相反（周期末那一觉）——文档边界下它在 `cycle.end` 入睡，相反边界下它在 `cycle.end` 醒来，两种都认，
///    这一项只看 recovery 归属、不看边界；首尾都不相接或指向小睡 → 不符；没有 recovery、或它指向的睡眠不在库里 → 不适用。
///    周期末 = `cycle.end`，进行中周期取下一周期开始，都没有按名义 24 小时。
/// 3. **strain 所属白天**：只看已闭合、已打分、带 strain 的周期。开头有一条入睡与 `cycle.start` 对上的非小睡，且
///    [它的 end, 下一周期开始（没有则 cycle.end）) 是长度 ≥ `minimumDaytime` 的正区间 → 文档；
///    开头对不上、但有一条非小睡的 `end` 与 `cycle.end` 相差 ≤ 30 分钟（周期在醒来时结束、白天在睡眠之前）→ 相反；其余 → 不符。
///
/// 结论：三项里「文档」「相反」「不符」分别计数（「不适用」不计）。「不符」多于「文档」与「相反」之和 → 无法判定
/// （多数核对两种模型都对不上，个别对上的是巧合，不给方向）；否则只有文档 → 方向对；只有相反 → 方向反；都有 → 混合；都没有 → 无法判定。
/// 另给一条旁证（不进结论）：strain 与同周期白天 Apple 步数的 Spearman 相关，对照与上一周期白天步数的相关——
/// 文档模型下同窗相关应明显更高。
enum CycleModelAudit {

    /// 前后这么远都找不到非小睡，入睡核对按「不适用」（数据缺口，不是模型问题）。裁定值：一个名义周期减去一夜（16 小时）。
    static let searchRadius: TimeInterval = 16 * 3_600
    /// 白天窗的最短长度。裁定值：2 小时——比这更短的「白天」多半是把一段睡眠错当成了周期边界。
    static let minimumDaytime: TimeInterval = 2 * 3_600
    /// 进行中且没有后继周期时，周期末按名义 24 小时估。
    static let nominalCycleLength: TimeInterval = 24 * 3_600

    /// 单项核对的结果。
    enum Outcome: Sendable, Equatable {
        /// 符合文档模型。
        case documented
        /// 呈相反模型的特征。
        case reversed
        /// 两种模型都对不上。
        case violated(String)
        /// 这一项在这个周期上没法核（缺数据）。
        case notApplicable(String)

        var label: String {
            switch self {
            case .documented: "✓ 文档"
            case .reversed: "✗ 相反"
            case .violated(let reason): "✗ 不符：\(reason)"
            case .notApplicable(let reason): "— \(reason)"
            }
        }

        var isCounterexample: Bool {
            switch self {
            case .documented, .notApplicable: false
            case .reversed, .violated: true
            }
        }
    }

    /// 一个周期的三项核对。
    struct CycleCheck: Sendable, Equatable {
        let cycle: CycleRecord
        let onset: Outcome
        /// `cycle.start − 最近一条非小睡的 start`，分钟；搜索半径内没有非小睡时 nil。
        let onsetGapMinutes: Double?
        let recovery: Outcome
        /// recovery 指向的那条睡眠的描述（位置与 id）。
        let recoveryDetail: String
        let strain: Outcome
        /// 文档模型下的白天窗长度（小时）；算不出时 nil。
        let daytimeHours: Double?

        var outcomes: [Outcome] { [onset, recovery, strain] }
        var isCounterexample: Bool { outcomes.contains(where: \.isCounterexample) }
    }

    /// 总结论。
    enum Verdict: String, Sendable, Equatable {
        case documented = "方向对（文档模型成立）"
        case reversed = "方向反（周期 = 醒来 → 下次醒来）"
        case mixed = "混合"
        case undetermined = "无法判定"
    }

    struct Result: Sendable, Equatable {
        let checks: [CycleCheck]
        let verdict: Verdict
        /// 三项核对里「文档」的总次数。
        let documentedCount: Int
        /// 三项核对里「相反」的总次数。
        let reversedCount: Int
        /// 三项核对里「不符」的总次数。
        let violatedCount: Int
        /// strain 与同周期 / 上一周期白天步数的 Spearman 相关与配对数。
        let strainStepsSameWindow: Double?
        let strainStepsPreviousWindow: Double?
        let correlationPairs: Int

        var counterexamples: [CycleCheck] { checks.filter(\.isCounterexample) }
    }

    static func audit(
        cycles: [CycleRecord], sleeps: [SleepRecord], recoveries: [CycleID: RecoveryRecord],
        appleDailies: [CycleID: AppleDailyRecord]
    ) -> Result {
        let sorted = cycles.sorted { ($0.start, $0.cycleID.rawValue) < ($1.start, $1.cycleID.rawValue) }
        let mains = sleeps.filter { !$0.isNap }
        let sleepsByID = Dictionary(sleeps.map { ($0.sleepID, $0) }, uniquingKeysWith: { first, _ in first })
        var checks: [CycleCheck] = []
        checks.reserveCapacity(sorted.count)
        for (index, cycle) in sorted.enumerated() {
            let next = index + 1 < sorted.count ? sorted[index + 1] : nil
            checks.append(check(cycle: cycle, next: next, mains: mains, sleepsByID: sleepsByID, recovery: recoveries[cycle.cycleID]))
        }
        let outcomes = checks.flatMap(\.outcomes)
        let documented = outcomes.filter { $0 == .documented }.count
        let reversed = outcomes.filter { $0 == .reversed }.count
        let violated = outcomes.filter { if case .violated = $0 { true } else { false } }.count
        let verdict: Verdict = if violated > documented + reversed {
            // 多数核对两种模型都对不上：个别碰巧对上的不足以给方向（例如时刻整体错位时偶有一条睡眠端点落进 ±30 分钟）。
            .undetermined
        } else {
            switch (documented > 0, reversed > 0) {
            case (true, false): .documented
            case (false, true): .reversed
            case (true, true): .mixed
            case (false, false): .undetermined
            }
        }
        let correlation = strainStepsCorrelation(sorted: sorted, appleDailies: appleDailies)
        return Result(
            checks: checks, verdict: verdict,
            documentedCount: documented, reversedCount: reversed, violatedCount: violated,
            strainStepsSameWindow: correlation.same, strainStepsPreviousWindow: correlation.previous,
            correlationPairs: correlation.pairs
        )
    }

    // MARK: - 单个周期

    static func check(
        cycle: CycleRecord, next: CycleRecord?, mains: [SleepRecord], sleepsByID: [SleepID: SleepRecord], recovery: RecoveryRecord?
    ) -> CycleCheck {
        let tolerance = DayBoundary.onsetTolerance
        let cycleEnd = cycle.end ?? next?.start ?? cycle.start.addingTimeInterval(nominalCycleLength)
        let head = nearest(mains, to: cycle.start, by: \.start)
        let tailWake = nearest(mains, to: cycleEnd, by: \.end)

        // 1. 入睡
        let onset: Outcome
        let onsetGap: Double?
        let nearbyStart = head.flatMap { abs($0.start.timeIntervalSince(cycle.start)) <= searchRadius ? $0 : nil }
        let precedingWake = nearest(mains, to: cycle.start, by: \.end)
        onsetGap = nearbyStart.map { cycle.start.timeIntervalSince($0.start) / 60 }
        if let nearbyStart, abs(nearbyStart.start.timeIntervalSince(cycle.start)) <= tolerance {
            onset = .documented
        } else if let precedingWake, abs(precedingWake.end.timeIntervalSince(cycle.start)) <= tolerance {
            onset = .reversed
        } else if let onsetGap {
            onset = .violated("最近一次入睡与 cycle.start 相差 \(InspectFormat.number(onsetGap, 0)) 分钟")
        } else {
            onset = .notApplicable("前后 16 小时内没有非小睡")
        }

        // 2. recovery 指向：那条睡眠与周期首还是周期末相接（入睡或醒来任一端落在边界 ±30 分钟内）。
        //    两种周期边界都认：文档边界下周期末那一觉在 cycle.end 入睡，相反边界下它在 cycle.end 醒来。
        let recoveryOutcome: Outcome
        let recoveryDetail: String
        if let recovery {
            if let sleep = sleepsByID[recovery.sleepID] {
                let toHead = min(abs(sleep.start.timeIntervalSince(cycle.start)), abs(sleep.end.timeIntervalSince(cycle.start)))
                let toTail = min(abs(sleep.start.timeIntervalSince(cycleEnd)), abs(sleep.end.timeIntervalSince(cycleEnd)))
                if sleep.isNap {
                    recoveryOutcome = .violated("指向小睡")
                    recoveryDetail = "小睡 \(recovery.sleepID.rawValue)"
                } else if min(toHead, toTail) > tolerance {
                    recoveryOutcome = .violated("指向的睡眠与周期首尾都不相接")
                    recoveryDetail = "周期外 \(recovery.sleepID.rawValue)"
                } else if toHead <= toTail {
                    recoveryOutcome = .documented
                    recoveryDetail = "周期首那一觉 \(recovery.sleepID.rawValue)"
                } else {
                    recoveryOutcome = .reversed
                    recoveryDetail = "周期末那一觉 \(recovery.sleepID.rawValue)"
                }
            } else {
                recoveryOutcome = .notApplicable("指向的睡眠不在库里")
                recoveryDetail = "不在库里 \(recovery.sleepID.rawValue)"
            }
        } else {
            recoveryOutcome = .notApplicable("没有 recovery")
            recoveryDetail = "—"
        }

        // 3. strain 所属白天
        let strain: Outcome
        var daytimeHours: Double?
        let windowEnd = next?.start ?? cycle.end
        if cycle.isOpen {
            strain = .notApplicable("进行中，白天未完")
        } else if !cycle.scoreState.hasScore || cycle.strain == nil {
            strain = .notApplicable("周期未打分或无 strain")
        } else if let head, abs(head.start.timeIntervalSince(cycle.start)) <= tolerance, let windowEnd {
            let length = windowEnd.timeIntervalSince(head.end)
            daytimeHours = length / 3_600
            if head.end > cycle.start, length >= minimumDaytime {
                strain = .documented
            } else {
                strain = .violated("白天窗 [睡醒, 下一周期开始) 只有 \(InspectFormat.hours(length)) 小时")
            }
        } else if let tailWake, let end = cycle.end, abs(tailWake.end.timeIntervalSince(end)) <= tolerance {
            strain = .reversed
        } else {
            strain = .violated("周期首尾都对不上睡眠边界")
        }

        return CycleCheck(
            cycle: cycle, onset: onset, onsetGapMinutes: onsetGap, recovery: recoveryOutcome,
            recoveryDetail: recoveryDetail, strain: strain, daytimeHours: daytimeHours
        )
    }

    /// `key` 时刻离 `date` 最近的那条睡眠；并列按 sleepID 字典序取，与数组顺序无关。
    static func nearest(_ sleeps: [SleepRecord], to date: Date, by key: KeyPath<SleepRecord, Date>) -> SleepRecord? {
        sleeps.min { lhs, rhs in
            let lhsDistance = abs(lhs[keyPath: key].timeIntervalSince(date))
            let rhsDistance = abs(rhs[keyPath: key].timeIntervalSince(date))
            return (lhsDistance, lhs.sleepID.rawValue) < (rhsDistance, rhs.sleepID.rawValue)
        }
    }

    // MARK: - 旁证：strain 与白天步数

    /// 已打分、已闭合周期的 strain 与本周期 / 上一周期白天步数的 Spearman 相关。配对少于 `InspectStatistics.minimumCorrelationPairs` 时 nil。
    static func strainStepsCorrelation(
        sorted: [CycleRecord], appleDailies: [CycleID: AppleDailyRecord]
    ) -> (same: Double?, previous: Double?, pairs: Int) {
        var same: [(Double, Double)] = []
        var previous: [(Double, Double)] = []
        for (index, cycle) in sorted.enumerated() {
            guard !cycle.isOpen, cycle.scoreState.hasScore, let strain = cycle.strain else { continue }
            if let steps = appleDailies[cycle.cycleID]?.steps {
                same.append((strain, steps))
            }
            if index > 0, let steps = appleDailies[sorted[index - 1].cycleID]?.steps {
                previous.append((strain, steps))
            }
        }
        return (InspectStatistics.spearman(same), InspectStatistics.spearman(previous), same.count)
    }
}
