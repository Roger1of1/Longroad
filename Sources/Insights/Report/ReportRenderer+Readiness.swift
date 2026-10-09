import Foundation
import VitalsCore

/// 准备度解释的句子（计划 Task 20）：详情层用。数字只来自占位符，按单位格式化（POSIX 区域、不分组，不随系统语言变）。
extension ReportRenderer {

    /// 贡献因素的句子，按报告里的顺序。Steady 日的那一条前面加「值得注意」；非 Steady、没有贡献因素 → 一句「今天没有明显原因」。
    /// 没有准备度（haze 为全）→ 空。
    public static func contributorLines(for readiness: ReadinessSummary?, language: CopyLanguage) -> [String] {
        guard let readiness else { return [] }
        if readiness.contributors.isEmpty {
            return readiness.displayTier == .steady ? [] : [ReportCopy.noClearDriver.text(language)]
        }
        return readiness.contributors.compactMap { contributor in
            guard let sentence = contributorSentence(contributor, language: language) else { return nil }
            return readiness.displayTier == .steady
                ? ReportCopy.readinessWorthNoting.text(language) + (language == .en ? ": " : "：") + sentence
                : sentence
        }
    }

    /// 一条贡献因素的句子；测到的缺值或缺范围为 nil。
    public static func contributorSentence(_ contributor: Contributor, language: CopyLanguage) -> String? {
        if let copy = ReportCopy.contributorLogged(contributor.signal) {
            return copy.text(language)
        }
        guard let copy = ReportCopy.contributorMeasured(contributor.signal),
              let value = contributor.value, let range = contributor.range else { return nil }
        let format = { (x: Double) in formatted(x, unit: contributor.unit, language: language) }
        return copy.text(language, ["value": format(value), "low": format(range.lowerBound), "high": format(range.upperBound)])
    }

    /// 按单位格式化：毫秒、心率取整；小时、呼吸率、负荷一位小数；皮温偏离两位小数带符号；钟面分钟按当地钟面（`ClockText`）。
    static func formatted(_ value: Double, unit: MetricUnit?, language: CopyLanguage) -> String {
        func decimal(_ x: Double, _ digits: Int, sign: Bool = false) -> String {
            var style = FloatingPointFormatStyle<Double>.number.locale(Locale(identifier: "en_US_POSIX"))
                .precision(.fractionLength(digits)).grouping(.never)
            if sign { style = style.sign(strategy: .always(includingZero: false)) }
            return x.formatted(style)
        }
        switch unit {
        case .milliseconds?, .beatsPerMinute?: return decimal(value, 0)
        case .degreesCelsiusDelta?: return decimal(value, 2, sign: true)
        case .minuteOfDay?: return ClockText.text(minuteOfDay: Int(value.rounded()), language: language)
        default: return decimal(value, 1)
        }
    }
}
