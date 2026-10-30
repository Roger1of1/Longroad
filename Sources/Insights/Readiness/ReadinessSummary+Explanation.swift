import Foundation
import VitalsCore

extension ReadinessSummary {

    /// 按 `inputs` 重给解释的五样（计划 Task 20）：带位置、带、贡献因素、`driver`、档位变化；档（显示、持续、逐日）、显示调整、7 日均值与
    /// `bandUnavailable` 原样。贡献因素按**这一份**的显示档排——`ReportStickiness` 粘住的档也照它排，方向与画面一致。nil = 照 T19（五样全清）。
    public func explained(by inputs: ReadinessInputs?) -> ReadinessSummary {
        let ranked = inputs.map { ContributorRanker.rank(displayTier: displayTier, inputs: $0) }
        return ReadinessSummary(
            displayTier: displayTier,
            sustainedTier: sustainedTier,
            rawTier: rawTier,
            displayAdjustment: displayAdjustment,
            bandPosition: inputs.flatMap { ContributorRanker.bandPosition(rolling7: rolling7LnRMSSD, band: $0.hrvBand) },
            rolling7LnRMSSD: rolling7LnRMSSD,
            band: inputs?.hrvBand,
            contributors: ranked?.contributors ?? [],
            driver: ranked?.driver ?? .noClearDriver,
            tierChange: inputs.flatMap { ContributorRanker.tierChange(today: displayTier, previous: $0.previousDisplayTiers) },
            bandUnavailable: bandUnavailable
        )
    }
}

extension DailyReport {

    /// 同一份报告换上准备度的解释（`ReadinessSummary.explained(by:)`；AppCore 在结算后的补齐里调，T20）。没有准备度（haze 全）原样。
    public func explained(by inputs: ReadinessInputs?) -> DailyReport {
        guard let readiness else { return self }
        return revised(readiness: readiness.explained(by: inputs), haze: haze, confidence: confidence, revision: revision)
    }
}
