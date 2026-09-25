import Foundation
import VitalsCore

/// 点小人才出现的那一行年龄（规格 6.4、10.2），结构化、与语言无关（阶段 5 copy-en，裁定 R-P5-A6）。
///
/// 结算表的 `ageLine` 列存的是冻结的**存储形**（`storedText`：阶段 3 起不变的中文格式「比实际 −3 岁 (35–39)」「校准中」；
/// 负号 U+2212、区间 en dash），不改 schema。显示时从存储形无损解析回来（`init?(storedText:)`），再按语言渲染（`text(_:)`）：
/// - 英文：`Your age −3 yrs (35–39)`、`Your age +2 yrs (38–43)`、`Your age ±0 yrs (36–40)`；`Calibrating`。
/// - 中文：与存储形逐字相同。
public enum AgeLine: Sendable, Equatable {
    /// 基准年龄校准中（规格 6.4 冷启动）。
    case calibrating
    /// 显示的整数 Δ（负 = 比实际年轻）与括号里的区间端点（绝对年龄，含显示点）。
    case estimate(delta: Int, lower: Int, upper: Int)

    /// 存储形（结算表 `ageLine` 列，格式冻结）。
    public var storedText: String {
        switch self {
        case .calibrating:
            Self.storedCalibrating
        case .estimate(let delta, let lower, let upper):
            "比实际 \(Self.signedDelta(delta)) 岁 (\(lower)\(Self.rangeDash)\(upper))"
        }
    }

    /// 从存储形解析；不是 `storedText` 能产生的串（空串、将来的格式）为 nil——调用方原样显示它（`display(storedText:language:)`）。
    public init?(storedText: String) {
        if storedText == Self.storedCalibrating {
            self = .calibrating
            return
        }
        guard let parsed = Self.parse(storedText, prefix: "比实际 ", unit: " 岁 (") else { return nil }
        self = parsed
        guard storedText == self.storedText else { return nil }
    }

    /// 这一行在 `language` 下的文字。
    public func text(_ language: CopyLanguage) -> String {
        switch self {
        case .calibrating:
            AgeLineText.calibrating.text(language)
        case .estimate(let delta, let lower, let upper):
            AgeLineText.estimate.text(language, [
                "delta": Self.signedDelta(delta),
                "range": String(lower) + Self.rangeDash + String(upper),
            ])
        }
    }

    /// 从显示出来的文字（任一语言的 `text(_:)`）解析回来；认不出为 nil。读屏用（`AgeLineSpeech`）：app 屏与组件只拿到快照里渲染好的字。
    public init?(displayed: String) {
        for language in CopyLanguage.allCases {
            if displayed == AgeLineText.calibrating.text(language) {
                self = .calibrating
                return
            }
        }
        for language in CopyLanguage.allCases {
            let template = AgeLineText.estimate.text(language)
            let parts = template.components(separatedBy: "{delta}")
            guard parts.count == 2 else { continue }
            let rangeParts = parts[1].components(separatedBy: "{range}")
            guard rangeParts.count == 2 else { continue }
            // 模板形如「前缀{delta}中缀({range})」：中缀以 "(" 结尾，区间后面是 ")"。
            guard let parsed = Self.parse(displayed, prefix: parts[0], unit: rangeParts[0]),
                  parsed.text(language) == displayed else { continue }
            self = parsed
            return
        }
        return nil
    }

    /// 存储形 → 这一语言下的显示；存储形解析不了（将来的格式、空串）原样返回。
    public static func display(storedText: String, language: CopyLanguage) -> String {
        AgeLine(storedText: storedText)?.text(language) ?? storedText
    }

    // MARK: - 内部

    static let storedCalibrating = "校准中"
    static let rangeDash = "\u{2013}"

    /// −3 / +3 / ±0（负号 U+2212）。
    static func signedDelta(_ delta: Int) -> String {
        if delta < 0 { return "\u{2212}\(-delta)" }
        if delta > 0 { return "+\(delta)" }
        return "±0"
    }

    /// 「前缀 带符号整数 中缀 下界–上界)」→ 结构；中缀以 "(" 结尾。任何一处对不上为 nil（调用方再用渲染结果逐字核对）。
    private static func parse(_ text: String, prefix: String, unit: String) -> AgeLine? {
        guard text.hasPrefix(prefix), text.hasSuffix(")") else { return nil }
        let body = text.dropFirst(prefix.count).dropLast()
        guard let unitRange = body.range(of: unit) else { return nil }
        let deltaText = String(body[body.startIndex..<unitRange.lowerBound])
        let rangeText = String(body[unitRange.upperBound...])
        let delta: Int
        if deltaText == "±0" {
            delta = 0
        } else if deltaText.hasPrefix("\u{2212}"), let magnitude = Int(deltaText.dropFirst()), magnitude > 0 {
            delta = -magnitude
        } else if deltaText.hasPrefix("+"), let magnitude = Int(deltaText.dropFirst()), magnitude > 0 {
            delta = magnitude
        } else {
            return nil
        }
        let bounds = rangeText.components(separatedBy: rangeDash)
        guard bounds.count == 2, let lower = Int(bounds[0]), let upper = Int(bounds[1]) else { return nil }
        return .estimate(delta: delta, lower: lower, upper: upper)
    }
}
