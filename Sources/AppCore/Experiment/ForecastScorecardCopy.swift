import Foundation
import SceneEngine
import VitalsCore

/// 精神预报记分卡的句子（阶段 7 Task 26，裁定 R-P7-F6；用户需求 P2-11「显示过去预报的命中率」；校准清单第 73 条「命中率不高于
/// 照抄昨天 → 方法页如实写『预报目前不比简单规则好』」）。详情层（方法页）用：数字只来自占位符（百分比与条数），视图只排版。
///
/// - 没有记分卡（可评分的标签 < 20 条）：一句「攒够 N 条后给预报打分」——不拿几条标签凑一个命中率。
/// Since SceneEngine 3.7.0 (research handoff LP2) the scored labels are energy answers only, and the sentences say so.
/// - 有：一句命中率与两个基线并列，再一句结论——两个配对比较都 `better` 才说「比两个简单规则都准」；有一个 `notBetter` 就照直说
///   「预报目前不比简单规则好」；其余（多出来的还在噪声里）说「还说不上比简单规则准」。
public enum ForecastScorecardCopy {

    static let summary = LocalizedCopy(
        en: "Over your last {N} energy answers, the weather matched your energy {HIT} of the time. For comparison, always saying cloudy matched {CLOUDY}, and repeating your previous energy answer matched {PREVIOUS}.",
        zhHans: "最近 {N} 条精力回答里，天气与你的精力对上了 {HIT}。作为对照，一直报多云对上 {CLOUDY}，照抄上一条精力回答对上 {PREVIOUS}。"
    )
    static let better = LocalizedCopy(
        en: "So far the forecast does better than both simple rules.",
        zhHans: "到目前为止，预报比这两个简单规则都准。"
    )
    static let notClearlyBetter = LocalizedCopy(
        en: "So far the forecast isn't clearly better than a simple rule.",
        zhHans: "到目前为止，预报还说不上比简单规则准。"
    )
    static let notBetter = LocalizedCopy(
        en: "Right now the forecast is no better than a simple rule.",
        zhHans: "预报目前不比简单规则好。"
    )
    static let notEnough = LocalizedCopy(
        en: "The forecast gets a score once there are {N} energy answers to check it against.",
        zhHans: "攒够 {N} 条精力回答后，这里会给预报打分。"
    )

    /// 全部句子（目录测试逐条核对两种语言齐全、占位符配对、禁用词、数字只来自占位符）。
    public static var catalog: [CopyEntry] {
        [
            CopyEntry("forecast.scorecard.summary", summary),
            CopyEntry("forecast.scorecard.better", better),
            CopyEntry("forecast.scorecard.notClearlyBetter", notClearlyBetter),
            CopyEntry("forecast.scorecard.notBetter", notBetter),
            CopyEntry("forecast.scorecard.notEnough", notEnough),
        ]
    }

    /// 记分卡渲染成的句子（类型注释）。
    public static func lines(_ scorecard: ForecastScorecard?, language: CopyLanguage) -> [String] {
        guard let scorecard else {
            return [notEnough.text(language, ["N": count(SceneConstants.Forecast.Scorecard.minimumLabels + 1)])]
        }
        let first = summary.text(language, [
            "N": count(scorecard.labels),
            "HIT": percent(scorecard.forecast.rate),
            "CLOUDY": percent(scorecard.alwaysCloudy.rate),
            "PREVIOUS": percent(scorecard.persistence.rate),
        ])
        return [first, verdict(scorecard).text(language)]
    }

    /// 结论句（类型注释）。
    static func verdict(_ scorecard: ForecastScorecard) -> LocalizedCopy {
        let comparisons = [scorecard.versusAlwaysCloudy, scorecard.versusPersistence]
        if comparisons.contains(.notBetter) { return notBetter }
        if comparisons.allSatisfy({ $0 == .better }) { return better }
        return notClearlyBetter
    }

    private static let posix = Locale(identifier: "en_US_POSIX")

    private static func count(_ value: Int) -> String {
        value.formatted(.number.grouping(.never).locale(posix))
    }

    /// 百分比取整（0.524 → 「52%」），两种语言同一写法。
    private static func percent(_ fraction: Double) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0)).locale(posix))
    }
}
