import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures

@Suite("D 的三个来源：SWC 下带、单夜骤降、连续高强度（规格 8.2 D、6.5；R-A5、R-A6）")
struct EasyDaySourceTests {

    @Test("hrvBelowBand / hrvDailyDrop：带下成立；Kiviniemi 且 d = −0.25 成立；Kiviniemi 但 d = −0.20 不成立（规格 6.5）")
    func hrvSources() {
        let t = 100
        func today(_ engine: EngineSlice?) -> TriggerEvaluation {
            F.evaluate(F.replacing(F.series(90...t), at: t) { $0.engine = engine })
        }

        // 带下成立；带内 / 带上不成立；带未建立不可评估。
        #expect(today(F.engine(band: .below)).sources.contains(.hrvBelowBand))
        for band in [BandPosition.within, .above] {
            let evaluation = today(F.engine(band: band))
            #expect(!evaluation.sources.contains(.hrvBelowBand) && !evaluation.notEvaluable.contains(.hrvBelowBand))
        }
        let unavailable = today(F.engine(band: .unavailable))
        #expect(unavailable.notEvaluable.contains(.hrvBelowBand) && !unavailable.sources.contains(.hrvBelowBand))

        // Kiviniemi 日级触发须同时 d ≤ −0.23（R-A5）：−0.25 成立、恰 −0.23 成立、−0.20 不成立。
        let drop = today(F.engine(kiviniemi: true, deviation: -0.25))
        #expect(drop.sources.contains(.hrvDailyDrop))
        #expect(isApproximatelyEqual(drop.quantities.lnRMSSDDeviation, -0.25))
        #expect(today(F.engine(kiviniemi: true, deviation: -0.23)).sources.contains(.hrvDailyDrop))
        let small = today(F.engine(kiviniemi: true, deviation: -0.20))
        #expect(!small.sources.contains(.hrvDailyDrop) && !small.notEvaluable.contains(.hrvDailyDrop))
        #expect(isApproximatelyEqual(small.quantities.lnRMSSDDeviation, -0.20))
        // 大幅下降但没有 Kiviniemi 触发：不成立。
        #expect(!today(F.engine(kiviniemi: false, deviation: -0.6)).sources.contains(.hrvDailyDrop))
        // 当夜没有 ln rMSSD 观测：不可评估。
        let noObservation = today(F.engine(kiviniemi: true, deviation: nil))
        #expect(noObservation.notEvaluable.contains(.hrvDailyDrop) && !noObservation.sources.contains(.hrvDailyDrop))
        #expect(noObservation.quantities.lnRMSSDDeviation == nil)

        // 没有引擎输出：两个 HRV 源都不可评估。
        let blind = today(nil)
        #expect(blind.notEvaluable.contains(.hrvBelowBand) && blind.notEvaluable.contains(.hrvDailyDrop))

        // 引擎切片的映射：ln rMSSD 观测位与偏离量同源。
        let slice = F.engine(kiviniemi: true, deviation: -0.3)
        #expect(slice.hasLnRMSSDObservation && slice.lnRMSSDDeviation == -0.3 && slice.kiviniemiTrigger)
        #expect(!F.engine(deviation: nil).hasLnRMSSDObservation)
    }

    @Test("consecutiveHardDays：前两个白天都 ≥ P90 成立、只一个不成立；P90 样本 < 14 不可评估")
    func consecutiveHardDays() {
        let t = 100
        // 平常的白天 strain 在 5…14 之间轮转。
        let base = F.series(40...t) { index, draft in draft.strain = 5 + Double(index % 10) }
        func hard(_ today: Double, _ yesterday: Double) -> [ActionDay] {
            let withYesterday = F.replacing(base, at: t - 1) { $0.strain = yesterday }
            return F.replacing(withYesterday, at: t) { $0.strain = today }
        }
        let both = hard(18, 18)
        let evaluation = F.evaluate(both)
        #expect(evaluation.sources.contains(.consecutiveHardDays))
        // P90 = 前一白天 strain 在 [t − 59, t] 上的 0.9 分位（含今天与昨天这两个 18）。
        let window = both.filter { ((t - 59)...t).contains($0.dayIndex) }.compactMap(\.precedingDayStrain)
        #expect(window.count == 60)
        #expect(evaluation.quantities.strainP90 == DeterministicStats.percentile(window, 0.9))
        #expect((evaluation.quantities.strainP90 ?? 99) < 18)

        // 只有一个白天高：不成立（可评估）。
        for (today, yesterday) in [(18.0, 5.0), (5.0, 18.0)] {
            let one = F.evaluate(hard(today, yesterday))
            #expect(!one.sources.contains(.consecutiveHardDays) && !one.notEvaluable.contains(.consecutiveHardDays))
        }

        // 昨天不在历史里 / 任一 strain 缺：不可评估。
        let noYesterday = F.evaluate(both.filter { $0.dayIndex != t - 1 })
        #expect(noYesterday.notEvaluable.contains(.consecutiveHardDays))
        let missingStrain = F.evaluate(F.replacing(both, at: t) { $0.strain = nil })
        #expect(missingStrain.notEvaluable.contains(.consecutiveHardDays))
        #expect(!missingStrain.sources.contains(.consecutiveHardDays))

        // P90 样本 < 14：不可评估；恰 14 可评估。
        let thirteen = F.series((t - 12)...t) { index, draft in draft.strain = index >= t - 1 ? 18 : 5 + Double(index % 10) }
        let thirteenEvaluation = F.evaluate(thirteen)
        #expect(thirteenEvaluation.notEvaluable.contains(.consecutiveHardDays))
        #expect(thirteenEvaluation.quantities.strainP90 == nil)
        let fourteen = F.series((t - 13)...t) { index, draft in draft.strain = index >= t - 1 ? 18 : 5 + Double(index % 10) }
        #expect(F.evaluate(fourteen).sources.contains(.consecutiveHardDays))
    }
}
