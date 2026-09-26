import Foundation
import ModelEngine
import VitalsCore

/// 空假设回放的计数与暴露天数（可跨用户相加）。率 = 次数 ÷ (该层激活天数 / 365.25)，即「每激活人年」。
///
/// 事件的合并口径（报告里与原始次数并列）：
/// - 红色事件：距上一次红色 ≤ 7 行的并为一次（规格 7.1「同一事件 7 天内最多再报 1 次升级」的推送层限流口径）。
/// - 黄色簇：相邻的黄夜并为一簇。越阈段：连续越阈的观测夜为一段（缺失夜不打断、未越阈的观测夜打断）。
/// - 长期层段：同一指标同一方向、相邻两次评估（≤ 35 天）都报的并为一段。行为层段：同一通道相邻两周都报的并为一段。
/// - 含发现的周：长期层或行为层至少一条发现落在该周（周一起），即「周报里有一条误报」的周数。
public struct NullTally: Sendable, Equatable {
    public var users = 0
    public var days = 0
    public var acuteRulesDays = 0
    public var cusumDays = 0
    public var longTermDays = 0
    public var behaviorDays = 0
    public var swcDays = 0

    public var reds = 0
    public var redEvents = 0
    public var yellowNights = 0
    public var yellowClusters = 0
    public var overThresholdNights = 0
    public var overThresholdEpisodes = 0
    public var exogenousNights = 0
    public var hotNights = 0
    public var immuneRevocations = 0

    public var longTermFindings: [LongTermCategory: Int] = [:]
    public var longTermEpisodes = 0
    public var behaviorFindings: [FeatureKey: Int] = [:]
    public var behaviorEpisodes = 0

    public var kiviniemiDays = 0
    public var bandBelowDays = 0
    public var findingWeeks = 0
    /// 推送给用户的无意义通知 = 红色事件 + 含误报的周报（规格 2「健康期误报推送每年不超过 6 条」、7.4「≤1 次/月」）。
    public var falsePushes: Int { redEvents + findingWeeks }

    public var longTermTotal: Int { longTermFindings.values.reduce(0, +) }
    public var behaviorTotal: Int { behaviorFindings.values.reduce(0, +) }

    public init() {}

    /// 一个用户一次空跑的计数。
    public init(trace: UserRunTrace, user: SyntheticUser) {
        users = 1
        days = trace.days.count
        var lastRedRow: Int?
        var previousYellow = false
        var inOverEpisode = false
        var findingWeekSet: Set<Int> = []
        for day in trace.days {
            if day.layers.acuteRules { acuteRulesDays += 1 }
            if day.layers.acuteCUSUM { cusumDays += 1 }
            if day.layers.longTerm { longTermDays += 1 }
            if day.layers.behavior { behaviorDays += 1 }
            if day.layers.swcBand {
                swcDays += 1
                if day.kiviniemiTrigger { kiviniemiDays += 1 }
                if day.band == .below { bandBelowDays += 1 }
            }
            if day.cusumIsRed {
                reds += 1
                if lastRedRow.map({ day.row - $0 > NullTally.redMergeRows }) ?? true {
                    redEvents += 1
                }
                lastRedRow = day.row
            }
            if day.isYellow {
                yellowNights += 1
                if !previousYellow { yellowClusters += 1 }
            }
            previousYellow = day.isYellow
            if day.isOverThreshold {
                overThresholdNights += 1
                if !inOverEpisode { overThresholdEpisodes += 1 }
                inOverEpisode = true
            } else if day.cusumResidual != nil {
                inOverEpisode = false
            }
            switch day.acute {
            case .exogenousSingleNight: exogenousNights += 1
            case .hotNight: hotNights += 1
            case .none, .illnessCandidate: break
            }
            for finding in day.longTermFindings {
                longTermFindings[LongTermCategory(key: finding.key, isImprovement: finding.isImprovement), default: 0] += 1
            }
            for finding in day.behaviorFindings {
                behaviorFindings[finding.key, default: 0] += 1
            }
            if !day.longTermFindings.isEmpty || !day.behaviorFindings.isEmpty,
               user.nights.indices.contains(day.night) {
                findingWeekSet.insert((user.nights[day.night].dayNumber + 3) / 7)
            }
        }
        findingWeeks = findingWeekSet.count
        immuneRevocations = NullTally.immuneClusters(in: trace.finalRelabels)
        longTermEpisodes = NullTally.episodes(
            trace.days.flatMap { day in day.longTermFindings.map { (LongTermCategory(key: $0.key, isImprovement: $0.isImprovement), day.row) } },
            maximumGap: 35
        )
        behaviorEpisodes = NullTally.episodes(
            trace.days.flatMap { day in day.behaviorFindings.map { ($0.key, day.row) } },
            maximumGap: 8
        )
    }

    /// 红色合并窗：规格 7.1 的 7 天升级限流。
    static let redMergeRows = EngineParameters.AcuteRules.redEscalationWindowDays

    /// 升序行下标里，距上一次 ≤ `windowRows` 行的并为一次；返回次数（与 `redEvents` 的计法相同）。
    static func mergedCount(rows: [Int], windowRows: Int) -> Int {
        var count = 0
        var last: Int?
        for row in rows {
            if last.map({ row - $0 > windowRows }) ?? true { count += 1 }
            last = row
        }
        return count
    }

    /// 同 `mergedCount`，返回每次合并事件的第一行（车道 I T33d 的提醒精度按事件首夜认簇）。
    static func mergedStarts(rows: [Int], windowRows: Int) -> [Int] {
        var starts: [Int] = []
        var last: Int?
        for row in rows {
            if last.map({ row - $0 > windowRows }) ?? true { starts.append(row) }
            last = row
        }
        return starts
    }

    /// 同一类别、相邻两次间隔 ≤ `maximumGap` 行的发现并为一段；返回段数。
    static func episodes<Category: Hashable & Sendable>(_ findings: [(Category, Int)], maximumGap: Int) -> Int {
        var lastRow: [Category: Int] = [:]
        var count = 0
        for (category, row) in findings.sorted(by: { $0.1 < $1.1 }) {
            if let previous = lastRow[category], row - previous <= maximumGap {
                lastRow[category] = row
                continue
            }
            count += 1
            lastRow[category] = row
        }
        return count
    }

    /// R3 撤销的簇数：终态改标里 TRANSIENT_IMMUNE 的连续段数。
    static func immuneClusters(in relabels: [Int: ContextLabel]) -> Int {
        let rows = relabels.filter { $0.value == .transientImmune }.map(\.key).sorted()
        var count = 0
        var previous: Int?
        for row in rows {
            if previous.map({ row != $0 + 1 }) ?? true { count += 1 }
            previous = row
        }
        return count
    }

    public static func + (lhs: NullTally, rhs: NullTally) -> NullTally {
        var sum = lhs
        sum.users += rhs.users
        sum.days += rhs.days
        sum.acuteRulesDays += rhs.acuteRulesDays
        sum.cusumDays += rhs.cusumDays
        sum.longTermDays += rhs.longTermDays
        sum.behaviorDays += rhs.behaviorDays
        sum.swcDays += rhs.swcDays
        sum.reds += rhs.reds
        sum.redEvents += rhs.redEvents
        sum.yellowNights += rhs.yellowNights
        sum.yellowClusters += rhs.yellowClusters
        sum.overThresholdNights += rhs.overThresholdNights
        sum.overThresholdEpisodes += rhs.overThresholdEpisodes
        sum.exogenousNights += rhs.exogenousNights
        sum.hotNights += rhs.hotNights
        sum.immuneRevocations += rhs.immuneRevocations
        sum.longTermFindings.merge(rhs.longTermFindings, uniquingKeysWith: +)
        sum.longTermEpisodes += rhs.longTermEpisodes
        sum.behaviorFindings.merge(rhs.behaviorFindings, uniquingKeysWith: +)
        sum.behaviorEpisodes += rhs.behaviorEpisodes
        sum.kiviniemiDays += rhs.kiviniemiDays
        sum.bandBelowDays += rhs.bandBelowDays
        sum.findingWeeks += rhs.findingWeeks
        return sum
    }

    /// 每激活人年的率；暴露为 0 时 nil。
    public static func rate(_ count: Int, perDays exposure: Int) -> Double? {
        guard exposure > 0 else { return nil }
        return Double(count) / (Double(exposure) / 365.25)
    }
}
