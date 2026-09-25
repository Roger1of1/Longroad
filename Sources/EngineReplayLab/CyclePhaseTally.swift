import AgeEngine
import Foundation
import Ingestion
import ModelEngine
import VitalsCore

/// V 表（阶段 7 Task 1）：按记录状态 × 真实相位分格的红色事件、黄簇、感染检出与坡度档占比，以及 LUTEAL 标签对真黄体的精确率与召回率。
/// 可相加。空跑给暴露、红色、黄簇、档位与标签；急性注入给感染检出（按簇首夜的相位）。
///
/// 计数口径与 `NullTally` 相同：红色事件 = 距上一次红色 ≤ 7 行的并为一次（归到事件首个红色夜的相位），黄簇 = 相邻黄夜并为一簇
///（归到簇首夜），档位 = `StatusItem.tier`（与结算同一条链）。
public struct CyclePhaseTally: Sendable, Equatable {
    public var cells: [CyclePhaseCell: CyclePhaseCounts] = [:]
    /// LUTEAL 标签的准确度，按记录状态（只对女性）。
    public var lutealLabels: [CycleRecordStatus: LutealLabelAccuracy] = [:]

    public init() {}

    /// 一个用户。`phase` 给出生活计划夜的真实相位（`SyntheticUser.cyclePhase(night:)`）；男性恒为 `unknown`。
    public init(
        status: CycleRecordStatus, phase: (Int) -> CyclePhase, nullTrace: UserRunTrace, acuteTrace: UserRunTrace?
    ) {
        func cell(_ night: Int) -> CyclePhaseCell {
            CyclePhaseCell(status: status, phase: status == .male ? .unknown : phase(night))
        }
        var lastRedRow: Int?
        var previousYellow = false
        var labels = LutealLabelAccuracy()
        for day in nullTrace.days {
            let key = cell(day.night)
            var counts = cells[key] ?? CyclePhaseCounts()
            if day.layers.acuteCUSUM { counts.cusumDays += 1 }
            if day.layers.acuteRules { counts.acuteRulesDays += 1 }
            if day.cusumIsRed {
                if lastRedRow.map({ day.row - $0 > NullTally.redMergeRows }) ?? true {
                    counts.redEvents += 1
                }
                lastRedRow = day.row
            }
            if day.isYellow, !previousYellow { counts.yellowClusters += 1 }
            previousYellow = day.isYellow
            if day.layers.swcBand {
                counts.swcDays += 1
                let tier = StatusItem.tier(
                    band: day.band, acuteIsYellow: day.isYellow, cusumIsRed: day.cusumIsRed, labels: day.labels, isScored: day.isScored
                )
                if let tier {
                    counts.tierDays[tier, default: 0] += 1
                } else {
                    counts.missingTierDays += 1
                }
            }
            cells[key] = counts

            let isPlaceholder = nullTrace.rows.indices.contains(day.row)
                && nullTrace.rows[day.row].cycleID.rawValue.hasPrefix(FeatureRowBuilder.missingCycleIDPrefix)
            if status != .male, !isPlaceholder {
                let labeled = day.labels.contains(.luteal)
                let truth = key.phase == .luteal
                labels = labels + LutealLabelAccuracy(
                    labeled: labeled ? 1 : 0, trueLuteal: truth ? 1 : 0, truePositive: labeled && truth ? 1 : 0
                )
            }
        }
        if status != .male {
            lutealLabels[status] = labels
        }

        guard let acuteTrace else { return }
        let redNights = acuteTrace.days.filter(\.cusumIsRed).map(\.night)
        for effect in acuteTrace.effects {
            guard case .acute(let cluster) = effect, cluster.kind == .infection else { continue }
            let key = cell(cluster.startNight)
            var counts = cells[key] ?? CyclePhaseCounts()
            counts.infections += 1
            if EffectEvaluator.delay(eventNights: redNights, window: EffectEvaluator.window(of: effect)) != nil {
                counts.infectionsDetected += 1
            }
            cells[key] = counts
        }
    }

    /// 全部格的确认层激活天之和（= 空跑的确认层激活天）。
    public var cusumDays: Int {
        cells.values.reduce(0) { $0 + $1.cusumDays }
    }

    public static func + (lhs: CyclePhaseTally, rhs: CyclePhaseTally) -> CyclePhaseTally {
        var sum = lhs
        sum.cells.merge(rhs.cells, uniquingKeysWith: +)
        sum.lutealLabels.merge(rhs.lutealLabels, uniquingKeysWith: +)
        return sum
    }
}
