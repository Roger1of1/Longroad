import Foundation
import VitalsCore

/// The words of the age line (stage 5 copy-en, ruling R-P5-A6): two lines. `{delta}` is the signed whole difference Δ (−3 / +2 /
/// ±0, minus sign U+2212).
///
/// Since 25 December 2026 (D-UI-25) the line says what the number is, "Body age", and shows no range; until then it was "Your
/// age −3 yrs (35–39)", and the Chinese was the stored form word for word. The stored form keeps the range and does not change
/// (`AgeLine.storedText`).
///
/// 年龄行是规格 10.6「无数字原则」的两处例外之一（点小人 3 秒），不按字幕上限截断（组件里放不下就缩小）。
public enum AgeLineText {

    /// No settled number yet (spec 6.4). It says the same whether or not the app has an early number: the widget shows settled
    /// ones only.
    public static let calibrating = LocalizedCopy(en: "Learning your body age", zhHans: "还在了解你的身体年龄")
    /// The body age beside the real age.
    public static let estimate = LocalizedCopy(en: "Body age {delta} yrs", zhHans: "身体年龄 {delta} 岁")

    /// 目录（目录测试逐条核对两种语言齐全、占位符配对）。
    public static let catalog: [CopyEntry] = [
        CopyEntry("ageLine.calibrating", calibrating),
        CopyEntry("ageLine.estimate", estimate),
    ]
}
