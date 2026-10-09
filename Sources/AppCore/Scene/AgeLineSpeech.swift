import AgeEngine
import Foundation
import VitalsCore

/// 年龄行的读屏读法（规格 10.2「点一下小人」；阶段 3 收尾的无障碍补丁；阶段 5 copy-en 起两种语言）。纯函数。
///
/// 屏上的年龄行是 app 进程按语言渲染好的一行（`AgeLine.text(_:)`：「比实际 −3 岁 (35–39)」/「Your age −3 yrs (35–39)」或
///「校准中」/「Calibrating」，负号 U+2212、区间 en dash）。读屏逐字读这些符号不可靠（U+2212 与 en dash 常被跳过或读成「横线」），
/// 这里把它解析回结构（`AgeLine(displayed:)`，认得两种语言的写法），再按语言说成一句：中文「比实际负3岁，区间35到39岁」（与阶段 3
/// 的读法逐字相同）、英文「Your age minus 3 years, range 35 to 39」——**不改数字、不重算**。认不出的行：中文按符号逐个换读法，
/// 英文原样读。
public enum AgeLineSpeech {

    /// 屏上的年龄行 → 读屏读的一句。
    public static func spoken(_ line: String, language: CopyLanguage) -> String {
        guard let parsed = AgeLine(displayed: line) else {
            return language == .zhHans ? symbolsSpoken(line) : line
        }
        switch parsed {
        case .calibrating:
            return AgeLineText.calibrating.text(language)
        case .estimate(let delta, let lower, let upper):
            return Words.estimate.text(language, [
                "delta": signedDeltaSpoken(delta, language: language),
                "lower": String(lower),
                "upper": String(upper),
            ])
        }
    }

    /// 小人的「显示年龄」无障碍动作触发后的公告：有年龄行就读出它；设置里隐藏了、或还没有年龄行（结算前）如实说。
    public static func announcement(ageLine: String, hidden: Bool, language: CopyLanguage) -> String {
        if hidden { return Words.hidden.text(language) }
        if ageLine.isEmpty { return Words.none.text(language) }
        return Words.announcement.text(language, ["line": spoken(ageLine, language: language)])
    }

    /// 全部句子（目录测试核对两种语言齐全、占位符配对）。
    public static let catalog: [CopyEntry] = [
        CopyEntry("ageLineSpeech.estimate", Words.estimate),
        CopyEntry("ageLineSpeech.minus", Words.minus),
        CopyEntry("ageLineSpeech.plus", Words.plus),
        CopyEntry("ageLineSpeech.zero", Words.zero),
        CopyEntry("ageLineSpeech.hidden", Words.hidden),
        CopyEntry("ageLineSpeech.none", Words.none),
        CopyEntry("ageLineSpeech.announcement", Words.announcement),
    ]

    // MARK: - 内部

    enum Words {
        static let estimate = LocalizedCopy(
            en: "Your age {delta} years, range {lower} to {upper}", zhHans: "比实际{delta}岁，区间{lower}到{upper}岁"
        )
        static let minus = LocalizedCopy(en: "minus {n}", zhHans: "负{n}")
        static let plus = LocalizedCopy(en: "plus {n}", zhHans: "正{n}")
        static let zero = LocalizedCopy(en: "plus or minus 0", zhHans: "正负0")
        static let hidden = LocalizedCopy(en: "The age line is hidden in Settings", zhHans: "年龄行已在设置里隐藏")
        static let none = LocalizedCopy(en: "No age line yet", zhHans: "还没有年龄行")
        static let announcement = LocalizedCopy(en: "Age line: {line}", zhHans: "年龄行：{line}")
    }

    private static func signedDeltaSpoken(_ delta: Int, language: CopyLanguage) -> String {
        if delta < 0 { return Words.minus.text(language, ["n": String(-delta)]) }
        if delta > 0 { return Words.plus.text(language, ["n": String(delta)]) }
        return Words.zero.text(language)
    }

    /// 认不出的中文行：只把符号换成读法（阶段 3 的逐符号读法）。
    private static func symbolsSpoken(_ line: String) -> String {
        var spoken = ""
        for character in line {
            switch character {
            case " ": continue
            case "\u{2212}", "-": spoken += "负"
            case "+": spoken += "正"
            case "±": spoken += "正负"
            case "(": spoken += "，区间"
            case "\u{2013}": spoken += "到"
            case ")": spoken += "岁"
            default: spoken.append(character)
            }
        }
        return spoken
    }
}
