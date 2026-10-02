import Foundation
import VitalsCore

/// 一个用户在一种取档规则（`TierPolicyVariant`）下的 Z 表计数：生产口径空跑的档位稳定性（`SlopeTierTally`），与四种慢变化注入的
/// 爬坡痕迹（`TierRampOutcome`，按 `TierRampOutcome.kinds` 的顺序；配置里没有的场景不在）。
public struct TierPolicyOutcome: Sendable, Equatable {
    public var null: SlopeTierTally
    public var ramps: [TierRampOutcome]
    /// 空跑里 SWC 激活、档位与生产档位（引擎的持续带）不同的天数（C5 变体改了多少天）。
    public var changedFromProductionDays: Int

    public init(null: SlopeTierTally = SlopeTierTally(), ramps: [TierRampOutcome] = [], changedFromProductionDays: Int = 0) {
        self.null = null
        self.ramps = ramps
        self.changedFromProductionDays = changedFromProductionDays
    }

    public static func + (lhs: TierPolicyOutcome, rhs: TierPolicyOutcome) -> TierPolicyOutcome {
        TierPolicyOutcome(
            null: lhs.null + rhs.null, ramps: lhs.ramps + rhs.ramps,
            changedFromProductionDays: lhs.changedFromProductionDays + rhs.changedFromProductionDays
        )
    }

    /// 每个变体一份。空跑与注入跑的档位都用同一个变体重算（成对比较只差效应本身）。`data` 选数据口径：缺省生产口径（WHOOP，Z 表）；
    /// `.appleWatch` 用 Apple 口径的空跑与同口径的注入（车道 I T37 第二部分 (b)，裁定 R-P7-I23）。
    public static func outcomes(
        traces: [ReplayScenario: UserRunTrace], variants: [TierPolicyVariant], data: ReplayScenario.DataVariant = .production
    ) -> [TierPolicyVariant: TierPolicyOutcome] {
        guard let nullTrace = traces[ReplayScenario(effects: .none, data: data)] else { return [:] }
        let injected: [UserRunTrace] = [ReplayScenario.Effects.hrvDecline, .hrvFastDecline, .hrvRise, .restingHeartRateRise].compactMap {
            traces[ReplayScenario(effects: $0, data: data)]
        }
        let productionTiers = nullTrace.days.map(\.productionTier)
        var result: [TierPolicyVariant: TierPolicyOutcome] = [:]
        for variant in variants {
            let nullTiers = variant.tiers(days: nullTrace.days)
            let ramps = injected.flatMap { trace in
                TierRampOutcome.outcomes(trace: trace, tiers: variant.tiers(days: trace.days), nullTrace: nullTrace, nullTiers: nullTiers)
            }
            let changed = nullTrace.days.indices.filter { nullTrace.days[$0].layers.swcBand && nullTiers[$0] != productionTiers[$0] }.count
            result[variant] = TierPolicyOutcome(
                null: SlopeTierTally(days: nullTrace.days, tiers: nullTiers), ramps: ramps, changedFromProductionDays: changed
            )
        }
        return result
    }
}
