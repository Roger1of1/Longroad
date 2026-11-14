import Foundation
import ModelEngine
import VitalsCore

/// 报告的两个夜数（裁定 R-P7-4、R-P7-5）。纯函数，调用方从库里取行。
///
/// - **7 日窗有效夜**：`rows[t−6...t]`（按行下标，占位行算一行、不算有效）里 SWC 带的有效夜——与 `SWCBand` 的 7 日均值同一口径
///  （检测器可用 = 已打分且非 WHOOP 校准夜、有 ln rMSSD——只有 SDNN 的表的夜是 ln SDNN（`FeatureRow.swcHRV`，车道 I T38 第二部分）、
///   有效标签与 `EngineParameters.SWC.excludedLabels` 无交集；有效标签 = 行的标签 ∪ 引擎的事后改标，由调用方并进行里——since
///   Insights 1.4.0 exactly the overrides of the engine's 7-night mean at the target, the target's own provisional EXOGENOUS
///   included, `Ingestion.InsightsNightRows.nightCounts`）。硬件更换下界不看：带在更换那一行重置、之后至少 14 个有效夜才重新建立，带建立时 7 日窗整段都在
///   更换之后；带没建立时报告没有置信（haze 全），这个数用不到。
/// - **累计有效 HRV 夜**（基线深度，「暂定」< 21）：库里到目标为止 recovery 已打分、非校准夜、HRV 为正的周期数——「有多少夜的 HRV 在学你的
///   范围」；标签排除只作用于 7 日窗（出行夜的读数照样是你的读数）。
public enum ReportNightCounter {

    /// SWC 带的有效夜（见类型注释）。
    public static func isValidBandNight(_ row: FeatureRow) -> Bool {
        row.isDetectorEligible && row.swcHRV != nil && row.labels.isDisjoint(with: EngineParameters.SWC.excludedLabels)
    }

    /// `rows` 末尾（目标在最后一行）至多 `EngineParameters.SWC.rollingWindowCycles` 行里的有效夜。
    public static func validNightsInWeek(rows: [FeatureRow]) -> Int {
        rows.suffix(EngineParameters.SWC.rollingWindowCycles).filter(isValidBandNight).count
    }

    /// 一条 recovery 是否算一个有效 HRV 夜（已打分、非校准夜、rMSSD > 0 或只有 SDNN 的表的 SDNN > 0；与 `FeatureRow.swcHRV` 非 nil
    /// 同一判据，车道 I T38 第二部分）。
    public static func isValidHRVNight(_ recovery: RecoveryRecord) -> Bool {
        recovery.scoreState.hasScore && !recovery.userCalibrating && ((recovery.hrvRMSSD ?? 0) > 0 || (recovery.hrvSDNN ?? 0) > 0)
    }

    /// `recoveries` 里的有效 HRV 夜数（调用方只传目标及更早周期的）。
    public static func validHRVNights(recoveries: some Sequence<RecoveryRecord>) -> Int {
        recoveries.reduce(0) { $0 + (isValidHRVNight($1) ? 1 : 0) }
    }
}
