import Foundation
import ModelEngine

/// 长期层 ln rMSSD（裁定 R-F2）与急性层的交互：空跑与急性注入各自的 ln rMSSD 长期发现数，及其中落在确认层红色之后
/// `EngineParameters.Behavior.suppressionAfterRedDays`（14）天内的——行为层「急性红色后 14 天屏蔽」（规格 7.3）要不要也给这条通道，
/// 看的就是急性注入比空跑多出的发现是不是集中在红色之后。可跨用户相加。
public struct HRVLongTermTally: Sendable, Equatable {

    /// 一次回放的计数。
    public struct Counts: Sendable, Equatable {
        /// 长期层激活天数（率的分母）。
        public var longTermDays = 0
        public var worsening = 0
        public var improving = 0
        /// 发现当天或之前 14 天内有确认层红色（同一次回放）。
        public var worseningAfterRed = 0
        public var improvingAfterRed = 0

        public init() {}

        public init(days: [DayTrace]) {
            var lastRedRow: Int?
            for day in days {
                if day.cusumIsRed { lastRedRow = day.row }
                if day.layers.longTerm { longTermDays += 1 }
                let afterRed = lastRedRow.map { day.row - $0 <= EngineParameters.Behavior.suppressionAfterRedDays } ?? false
                for finding in day.longTermFindings where finding.key == .lnRMSSD {
                    if finding.isImprovement {
                        improving += 1
                        if afterRed { improvingAfterRed += 1 }
                    } else {
                        worsening += 1
                        if afterRed { worseningAfterRed += 1 }
                    }
                }
            }
        }

        public static func + (lhs: Counts, rhs: Counts) -> Counts {
            var sum = lhs
            sum.longTermDays += rhs.longTermDays
            sum.worsening += rhs.worsening
            sum.improving += rhs.improving
            sum.worseningAfterRed += rhs.worseningAfterRed
            sum.improvingAfterRed += rhs.improvingAfterRed
            return sum
        }
    }

    public var null = Counts()
    public var acute = Counts()

    public init(null: Counts = Counts(), acute: Counts = Counts()) {
        self.null = null
        self.acute = acute
    }

    public static func + (lhs: HRVLongTermTally, rhs: HRVLongTermTally) -> HRVLongTermTally {
        HRVLongTermTally(null: lhs.null + rhs.null, acute: lhs.acute + rhs.acute)
    }
}

/// 长期层 ln rMSSD 的反事实（在引擎已出的 ln rMSSD 发现上再加一道门，发现集合只会变小；不改引擎）：MCID 取更高的值、
/// 或加行为层同款的「急性红色后 14 天屏蔽」。更低的 MCID 离线评估不了——而且不需要：n_week ≤ 7 时 MDC95_week ≥ 0.087，
/// 比 0.087 低的 MCID 都不起作用（见 `EngineParameters.LongTerm.mcid` 的 R-F2 注释）。
public struct HRVLongTermVariant: Sendable, Hashable {

    public enum Rule: Sendable, Hashable {
        /// 现行（R-F2：MCID 0.075）。
        case current
        /// |Δ̂| 还要 > 这个值（ln）。
        case minimumChange(Double)
        /// 发现当天或之前这么多天内有确认层红色则不报（行为层的屏蔽，规格 7.3）。
        case redShield(days: Int)
    }

    public let rule: Rule

    public init(rule: Rule) {
        self.rule = rule
    }

    public static let catalog: [HRVLongTermVariant] = [
        HRVLongTermVariant(rule: .current),
        HRVLongTermVariant(rule: .minimumChange(0.10)),
        HRVLongTermVariant(rule: .minimumChange(0.12)),
        HRVLongTermVariant(rule: .redShield(days: EngineParameters.Behavior.suppressionAfterRedDays)),
    ]

    public var name: String {
        switch rule {
        case .current: "现行（MCID 0.075，幅度门实际由 MDC95_week 0.087–0.115 决定）"
        case .minimumChange(let value): "MCID \(value.formatted(.number.precision(.fractionLength(2)).locale(Locale(identifier: "en_US_POSIX"))))"
        case .redShield(let days): "现行 + 急性红色后 \(days) 天屏蔽"
        }
    }

    /// 该变体下的 ln rMSSD 长期发现（按天序）。
    public func events(in days: [DayTrace]) -> [DetectionEvent] {
        var lastRedRow: Int?
        var events: [DetectionEvent] = []
        for day in days {
            if day.cusumIsRed { lastRedRow = day.row }
            for finding in day.longTermFindings where finding.key == .lnRMSSD {
                let pass: Bool
                switch rule {
                case .current:
                    pass = true
                case .minimumChange(let value):
                    pass = abs(finding.cumulativeChange) > value
                case .redShield(let shieldDays):
                    pass = !(lastRedRow.map { day.row - $0 <= shieldDays } ?? false)
                }
                if pass {
                    events.append(DetectionEvent(row: day.row, night: day.night, key: .lnRMSSD, isImprovement: finding.isImprovement))
                }
            }
        }
        return events
    }
}

/// 一个 ln rMSSD 长期层变体的计数：空跑与急性注入的发现数与暴露天数，加三个 ln rMSSD 注入场景的检出（可跨用户相加）。
public struct HRVVariantTally: Sendable, Equatable {
    public var nullEvents = 0
    public var nullExposureDays = 0
    public var acuteEvents = 0
    public var acuteExposureDays = 0
    public var detections: [EffectGroup: DetectionTally] = [:]

    public init() {}

    public static func + (lhs: HRVVariantTally, rhs: HRVVariantTally) -> HRVVariantTally {
        var sum = lhs
        sum.nullEvents += rhs.nullEvents
        sum.nullExposureDays += rhs.nullExposureDays
        sum.acuteEvents += rhs.acuteEvents
        sum.acuteExposureDays += rhs.acuteExposureDays
        sum.detections.merge(rhs.detections, uniquingKeysWith: +)
        return sum
    }
}
