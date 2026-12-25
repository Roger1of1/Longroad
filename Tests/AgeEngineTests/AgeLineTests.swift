import Foundation
import Testing
import VitalsCore
@testable import AgeEngine

/// 年龄行的语言中立结构（阶段 5 copy-en，裁定 R-P5-A6）：结算表存冻结的存储形（中文格式），显示时解析回结构、按语言渲染。
/// Since 25 December 2026 (D-UI-25) the shown line has no range, so the two part ways in Chinese too: the stored form is still
/// pinned word for word below, and the shown one has its own test.
@Suite("年龄行：存储形、解析、两种语言")
struct AgeLineTests {

    @Test("存储形逐字不变（阶段 3 起的格式：负号 U+2212、区间 en dash）")
    func storedFormIsFrozen() {
        #expect(AgeLine.estimate(delta: -3, lower: 35, upper: 39).storedText == "比实际 \u{2212}3 岁 (35\u{2013}39)")
        #expect(AgeLine.estimate(delta: 2, lower: 40, upper: 45).storedText == "比实际 +2 岁 (40\u{2013}45)")
        #expect(AgeLine.estimate(delta: 0, lower: 37, upper: 39).storedText == "比实际 ±0 岁 (37\u{2013}39)")
        #expect(AgeLine.calibrating.storedText == "校准中" && AgeLineFormatter.calibratingText == "校准中")
    }

    @Test("The shown line names body age and shows no range, in both languages", arguments: [
        (-3, "Body age \u{2212}3 yrs", "身体年龄 \u{2212}3 岁"), (2, "Body age +2 yrs", "身体年龄 +2 岁"), (0, "Body age ±0 yrs", "身体年龄 ±0 岁"),
    ])
    func shownForm(delta: Int, english: String, chinese: String) {
        let line = AgeLine.estimate(delta: delta, lower: 35, upper: 45)
        #expect(line.text(.en) == english)
        #expect(line.text(.zhHans) == chinese)
        // Whatever the stored ends are, they are not in it.
        #expect(line.text(.en) == AgeLine.estimate(delta: delta, lower: 20, upper: 60).text(.en))
    }

    @Test("While it calibrates the line says what is going on, not the word \"calibrating\" (plan of 24 December 2026, section 2.4)")
    func calibratingForm() {
        #expect(AgeLine.calibrating.text(.en) == "Learning your body age")
        #expect(AgeLine.calibrating.text(.zhHans) == "还在了解你的身体年龄")
    }

    @Test("解析往返：Δ −12…+12 × 各种区间，存储形都能无损解析回来，再按两种语言渲染")
    func roundTrip() {
        for delta in -12...12 {
            for (lower, upper) in [(20, 30), (35, 39), (-2, 5), (99, 120)] {
                let line = AgeLine.estimate(delta: delta, lower: lower, upper: upper)
                #expect(AgeLine(storedText: line.storedText) == line, "\(line.storedText)")
                for language in CopyLanguage.allCases {
                    #expect(AgeLine.display(storedText: line.storedText, language: language) == line.text(language))
                }
            }
        }
        #expect(AgeLine(storedText: "校准中") == .calibrating)
    }

    @Test("解析不了的（空串、将来的格式、写法不规范）为 nil，显示时原样给出存储形")
    func unparseable() {
        for text in ["", "比实际 3 岁 (35–39)", "比实际 +0 岁 (35–39)", "比实际 −3 岁 (35-39)", "比实际 −03 岁 (35–39)", "年龄 −3", "Your age −3 (35–39)"] {
            #expect(AgeLine(storedText: text) == nil, "\(text)")
            #expect(AgeLine.display(storedText: text, language: .en) == text)
        }
        #expect(AgeLine.display(storedText: "比实际 −3 岁 (35–39)", language: .en) == "Body age −3 yrs")
        #expect(AgeLine.display(storedText: "校准中", language: .en) == "Learning your body age")
    }

    @Test("格式器：结构化结果与存储形一致（`line` = `ageLine(...).storedText`）")
    func formatterAgrees() {
        let estimate = BaselineAgeEstimate(
            delta: -3.4,
            interval: AgeInterval(systematic: -5.4 ... -1.4, statisticalHalfWidth: 0, biasHalfWidth: 0),
            displayedDelta: -3,
            isCalibrating: false,
            contributions: [],
            weekIndex: 1
        )
        let structured = AgeLineFormatter.ageLine(actualAgeYears: 40, estimate: estimate, statusAdjustment: 0)
        #expect(structured == .estimate(delta: -3, lower: 35, upper: 39))
        #expect(AgeLineFormatter.line(actualAgeYears: 40, estimate: estimate, statusAdjustment: 0) == structured.storedText)
    }

    @Test("目录：两种语言齐全、占位符配对、不中禁用表")
    func catalog() {
        #expect(CopyRules.translationIssues(AgeLineText.catalog).isEmpty)
        for entry in AgeLineText.catalog {
            for language in CopyLanguage.allCases {
                #expect(CopyRules.forbiddenHits(in: entry.copy.text(language), language: language, lists: CopyRules.allLists).isEmpty)
            }
        }
    }
}
