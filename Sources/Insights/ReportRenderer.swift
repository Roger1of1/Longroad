import Foundation
import VitalsCore

/// 把数据产品渲染成句子（语言显式传入；纯函数，同一输入逐字同一输出）。Task 3 是骨架：目录与报告的骨架句，T19–T25 往里加。
/// 句子里的数字只来自占位符（整数按十进制、不分组，不随区域设置变）。
public enum ReportRenderer {

    /// 目录（T19–T25 往里加句子）。
    public static func catalog() -> [CopyEntry] {
        ReportCopy.catalog
    }

    /// 一份报告的骨架句，按固定顺序：haze 原因、置信、基线暂定、没有明显原因、身体不适、常见的日常原因。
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
        if report.readiness?.driver == .noClearDriver {
            lines.append(ReportCopy.noClearDriver.text(language))
        }
        if report.offSignal.userMarkedUnwell {
            lines.append(ReportCopy.userMarkedUnwell.text(language))
        }
        if report.offSignal.showsGenericReasons {
            lines.append(ReportCopy.genericEverydayReasons.text(language))
        }
        return lines
    }
}
