import Foundation
import VitalsCore

/// 年龄行的文案（阶段 5 copy-en，裁定 R-P5-A6）：两句模板。`{delta}` 是带符号的整数 Δ（−3 / +2 / ±0，负号 U+2212），
/// `{range}` 是「下界–上界」（en dash）。中文与存储形逐字相同（`AgeLine.storedText`）。
///
/// 年龄行是规格 10.6「无数字原则」的两处例外之一（点小人 3 秒），不按字幕上限截断（组件里放不下就缩小）。
public enum AgeLineText {

    /// 校准中（规格 6.4）。
    public static let calibrating = LocalizedCopy(en: "Calibrating", zhHans: "校准中")
    /// 比实际 Δ 岁（区间）。
    public static let estimate = LocalizedCopy(en: "Your age {delta} yrs ({range})", zhHans: "比实际 {delta} 岁 ({range})")

    /// 目录（目录测试逐条核对两种语言齐全、占位符配对）。
    public static let catalog: [CopyEntry] = [
        CopyEntry("ageLine.calibrating", calibrating),
        CopyEntry("ageLine.estimate", estimate),
    ]
}
