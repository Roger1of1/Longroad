import Foundation

/// 诊断报告的最后一道闸（阶段 5 C 线）：报告本来就只由白名单字段拼成（`DiagnosticsReportBuilder`），这里再按样式扫一遍文本，
/// 像标识符、时刻或令牌的片段一律换成 `[redacted]` 并计数——白名单哪天漏了口子，漏出去的也不是原样。纯函数。
///
/// 规则（按顺序应用）：
/// 1. `Bearer <令牌>`；
/// 2. 邮箱；
/// 3. UUID（WHOOP 的睡眠号、锻炼号，HealthKit 的样本号）；
/// 4. ISO 8601 的时刻（`2026-09-24T07:31`）与钟点（`07:31`、`7:31:05`）——报告的时刻只到「日」；
/// 5. 令牌样的长串：≥ 24 个字符的 `[A-Za-z0-9_\-+/=.]` 连续串里既有字母又有数字（JWT 片段、base64 / 十六进制摘要、游标）；
///    纯字母的驼峰标识（事件种类如 `actionTriggerCalibration`）不算；
/// 6. ≥ 7 位的连续数字（WHOOP 周期号、Unix 时间戳）；报告里的计数与日期都到不了 7 位。
public enum DiagnosticsRedactor {
    /// 替换进去的记号。
    public static let marker = "[redacted]"

    /// 扫一遍：替换后的文本与替换了几处。
    public static func redact(_ text: String) -> (text: String, redactions: Int) {
        var output = text
        var count = 0
        for pattern in patterns {
            let matches = output.matches(of: pattern).reversed()
            for match in matches {
                output.replaceSubrange(match.range, with: marker)
                count += 1
            }
        }
        let tokens = tokenRanges(in: output).reversed()
        for range in tokens {
            output.replaceSubrange(range, with: marker)
            count += 1
        }
        for match in output.matches(of: longDigits).reversed() {
            output.replaceSubrange(match.range, with: marker)
            count += 1
        }
        return (output, count)
    }

    // MARK: - 私有

    /// 规则 1–4（Swift Regex 不是 Sendable，每次调用现建）。
    private static var patterns: [Regex<Substring>] {
        [
            /Bearer\s+\S+/,
            /[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}/,
            /[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}/,
            /\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(?::\d{2}(?:\.\d+)?)?(?:Z|[+\-]\d{2}:?\d{2})?/,
            /\b\d{1,2}:\d{2}(?::\d{2})?\b/,
        ]
    }

    /// 规则 6。
    private static var longDigits: Regex<Substring> { /\d{7,}/ }

    /// 规则 5：令牌样的长串（既有字母又有数字）。
    private static func tokenRanges(in text: String) -> [Range<String.Index>] {
        text.matches(of: /[A-Za-z0-9_\-+\/=.]{24,}/).compactMap { match in
            let run = text[match.range]
            guard run.contains(where: \.isLetter), run.contains(where: \.isNumber) else { return nil }
            return match.range
        }
    }
}
