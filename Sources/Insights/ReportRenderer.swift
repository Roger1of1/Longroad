import Foundation
import VitalsCore

/// 把数据产品渲染成句子（语言显式传入；纯函数，同一输入逐字同一输出）。Task 3 是骨架：目录与报告的骨架句，T19–T25 往里加。
/// 句子里的数字只来自占位符（整数按十进制、不分组，不随区域设置变）。
public enum ReportRenderer {

    /// 目录（T19–T25 往里加句子）。
    public static func catalog() -> [CopyEntry] {
        ReportCopy.catalog + ReportCopy.revisionCatalog + ReportCopy.feelCatalog + ReportCopy.seriesCatalog + ReportCopy.readinessCatalog
            + ReportCopy.digestCatalog + ReportCopy.associationBehaviorCatalog + ReportCopy.exportCatalog + ReportCopy.offSignalCatalog
    }

    /// 一份报告的句子，按固定顺序：haze 原因、置信、基线暂定、有点不对劲（Task 21）、身体不适、测到或记下的日常原因（Task 21）、
    /// 常见的日常原因、感觉与今晨判断的对照（Task 22）、修订（Task 19）。
    ///
    /// 「今天没有明显原因」由 T20 的贡献因素排序给出：T19 的报告还没排过贡献因素（`contributors` 为空、`driver` 取 `.noClearDriver`），
    /// 这时说「没有明显原因」就是没看就下结论，所以 T20 之前不渲染这一句（裁定 R-P7-E1）。
    public static func lines(for report: DailyReport, language: CopyLanguage) -> [String] {
        var lines = report.haze.reasons.map { ReportCopy.haze($0).text(language) }
        if let confidence = report.confidence {
            lines.append(ReportCopy.confidence(confidence).text(language))
        }
        if report.baseline.isTentative {
            lines.append(ReportCopy.baselineTentative.text(language, [
                "nights": String(report.baseline.validHRVNights),
                "needed": String(InsightsConstants.Readiness.tentativeBelowValidNights),
            ]))
        }
        switch report.offSignal.grade {
        case .possible: lines.append(ReportCopy.offSignalPossible.text(language))
        case .likely: lines.append(ReportCopy.offSignalLikely.text(language))
        case .none: break
        }
        if report.offSignal.userMarkedUnwell {
            lines.append(ReportCopy.userMarkedUnwell.text(language))
        }
        lines.append(contentsOf: report.offSignal.everydayReasons.map { ReportCopy.everydayReason($0).text(language) })
        if report.offSignal.showsGenericReasons {
            lines.append(ReportCopy.genericEverydayReasons.text(language))
        }
        if let feel = report.feel {
            lines.append(ReportCopy.feelAgreement(feel.agreement).text(language))
        }
        if let revision = report.revision {
            lines.append(ReportCopy.revision(revision).text(language))
        }
        return lines
    }
}
