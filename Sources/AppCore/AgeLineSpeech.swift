import Foundation

/// 年龄行的读屏读法（规格 10.2「点一下小人」；阶段 3 收尾的无障碍补丁）。纯函数。
///
/// 屏上的年龄行由年龄引擎一次定稿（`AgeLineFormatter`：「比实际 −3 岁 (35–39)」或「校准中」，负号 U+2212、区间 en dash）。
/// 读屏逐字读这些符号不可靠（U+2212 与 en dash 常被跳过或读成「横线」），这里只把符号换成读法——负号「负」、正号「正」、
/// 「±」「正负」、区间括号「，区间 … 岁」、en dash「到」——**不改数字、不重算**（与 app 屏「只读同一个字符串」同一原则）。
public enum AgeLineSpeech {

    /// 屏上的年龄行 → 读屏读的一句。
    public static func spoken(_ line: String) -> String {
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

    /// 小人的「显示年龄」无障碍动作触发后的公告：有年龄行就读出它；设置里隐藏了、或还没有年龄行（结算前）如实说。
    public static func announcement(ageLine: String, hidden: Bool) -> String {
        if hidden { return "年龄行已在设置里隐藏" }
        if ageLine.isEmpty { return "还没有年龄行" }
        return "年龄行：" + spoken(ageLine)
    }
}
