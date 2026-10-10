import AppCore
import Testing

/// 年龄行的读屏读法（规格 10.2「点一下小人」；无障碍）。app 屏「显示年龄」动作的公告随点小人一起删了（A4，例外 E2）。
@Suite("年龄行的读屏")
struct AgeLineSpeechTests {

    @Test("只换符号的读法，不改数字：负号、正号、正负号、区间的 en dash 与括号")
    func spokenKeepsNumbers() {
        #expect(AgeLineSpeech.spoken("比实际 −3 岁 (35–39)", language: .zhHans) == "比实际负3岁，区间35到39岁")
        #expect(AgeLineSpeech.spoken("比实际 +2 岁 (40–45)", language: .zhHans) == "比实际正2岁，区间40到45岁")
        #expect(AgeLineSpeech.spoken("比实际 ±0 岁 (37–39)", language: .zhHans) == "比实际正负0岁，区间37到39岁")
        #expect(AgeLineSpeech.spoken("校准中", language: .zhHans) == "校准中")
    }
}
