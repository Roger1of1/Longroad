import Foundation
import Testing
@testable import VitalsCore

/// 阶段 5 copy-en：禁用词匹配口径（裁定 R-P5-A7）、翻译齐全、数字规则（R-P5-A9）。各区域的目录测试都走这里的判定。
@Suite("文案规则")
struct CopyRulesTests {

    @Test("英文按整词（含词组）不分大小写：treatment 命中、retreat 不中、I'll 不中 ill、confidence sequence 是词组")
    func englishWholeWords() {
        let hits = { (text: String) in CopyRules.forbiddenHits(in: text, language: .en, lists: CopyRules.allLists) }
        #expect(hits("A new Treatment plan") == ["treatment"])
        #expect(hits("Take a retreat today") == [])
        #expect(hits("I'll walk later") == [])
        #expect(hits("Signs of the FLU.") == ["flu"])
        #expect(hits("COVID-19 season") == ["covid"])
        #expect(hits("the confidence sequence says") == ["confidence sequence"])
        #expect(hits("confidence in the sequence") == [])
        #expect(hits("You should rest") == ["should"])
        #expect(hits("your age went up") == ["your age went up"])
        #expect(hits("Take it easy today") == [])
        #expect(hits("a warm bedroom") == [] && hits("a cold bedroom") == ["cold"], "「感冒」的英文词不分义项：文案不用 cold")
        #expect(hits("This is not a diagnosis") == ["diagnosis"])
        #expect(hits("helps prevent strain") == ["prevent"])
        #expect(hits("an acute alert") == ["acute"])
    }

    @Test("中文按子串（拉丁缩写不分大小写）；三张表各管各的")
    func chineseSubstrings() {
        #expect(CopyRules.forbiddenHits(in: "可能是感染早期", language: .zhHans, lists: [.wellness]) == ["感染"])
        #expect(CopyRules.forbiddenHits(in: "这不是医疗判断", language: .zhHans, lists: [.wellness]) == ["医疗"])
        #expect(CopyRules.forbiddenHits(in: "你应该多睡", language: .zhHans, lists: [.tone]) == ["应该"])
        #expect(CopyRules.forbiddenHits(in: "平均运行长度 arl", language: .zhHans, lists: [.statistics]) == ["ARL"])
        #expect(CopyRules.forbiddenHits(in: "微生命", language: .zhHans, lists: [.wellness, .tone]) == [], "统计表不在范围内就不查")
        #expect(CopyRules.forbiddenHits(in: "今天别上强度", language: .zhHans, lists: CopyRules.allLists) == [])
        // 两种语言的表都非空、没有重复、全是小写或中文（英文匹配前统一小写）。
        for list in ForbiddenList.allCases {
            for language in CopyLanguage.allCases {
                let terms = list.terms(language)
                #expect(!terms.isEmpty && Set(terms).count == terms.count, "\(list) \(language)")
                if language == .en { #expect(terms.allSatisfy { $0 == $0.lowercased() }, "\(list)") }
            }
        }
        // 规格 8.5 的中文禁用词都在 tone 表里；FDA 口径的病名与诊疗动词两种语言都在 wellness 表里。
        #expect(Set(["应该", "必须", "风险", "死亡", "疾病", "你的年龄增加了"]).isSubset(of: ForbiddenList.tone.terms(.zhHans)))
        #expect(Set(["infection", "illness", "flu", "cold", "covid", "fever", "hypertension", "afib", "arrhythmia", "diagnosis", "disease",
                     "medical", "diagnose", "treat", "cure", "prevent"]).isSubset(of: ForbiddenList.wellness.terms(.en)))
        #expect(Set(["感染", "疾病", "流感", "感冒", "新冠", "发烧", "高血压", "房颤", "心律失常", "诊断", "医疗", "治疗", "治愈", "预防"])
            .isSubset(of: ForbiddenList.wellness.terms(.zhHans)))
    }

    @Test("翻译齐全：空串、只有空白、占位符不配对、键重复都报出来")
    func translationIssues() {
        let good = [CopyEntry("a", LocalizedCopy(en: "Walk {N} min", zhHans: "走 {N} 分钟"))]
        #expect(CopyRules.translationIssues(good).isEmpty)
        let bad = [
            CopyEntry("empty", LocalizedCopy(en: "Walk", zhHans: "")),
            CopyEntry("blank", LocalizedCopy(en: "  ", zhHans: "走")),
            CopyEntry("placeholder", LocalizedCopy(en: "Walk {N} min", zhHans: "走 N 分钟")),
            CopyEntry("dup", LocalizedCopy(en: "A", zhHans: "甲")),
            CopyEntry("dup", LocalizedCopy(en: "B", zhHans: "乙")),
        ]
        let issues = CopyRules.translationIssues(bad)
        #expect(issues.contains { $0.hasPrefix("empty: zh-Hans") })
        #expect(issues.contains { $0.hasPrefix("blank: en") })
        #expect(issues.contains { $0.hasPrefix("placeholder: 占位符不配对") })
        #expect(issues.contains { $0.hasPrefix("dup: 键重复") })
        #expect(CopyRules.placeholders(in: "{X} 前躺下 {X} {M}") == ["M", "X"])
    }

    @Test("数字：占位符里的不算，十进制数字算，汉字数词不算")
    func digitsOutsidePlaceholders() {
        #expect(!CopyRules.containsDigitsOutsidePlaceholders("Walk {N} min"))
        #expect(CopyRules.containsDigitsOutsidePlaceholders("Walk 25 min"))
        #expect(!CopyRules.containsDigitsOutsidePlaceholders("一路往上，前方有一段虚线"))
        #expect(CopyRules.containsDigitsOutsidePlaceholders("连续 ３ 晚"), "全角数字也是 Nd")
    }

    @Test("CopyRules：格式说明符不算数字；「%lld min」过、「25 min」不过；位置占位符里的数字不算；%% 是字面百分号")
    func digitsOutsideFormatSpecifiers() {
        #expect(!CopyRules.containsDigitsOutsideFormatSpecifiers("%lld min"))
        #expect(CopyRules.containsDigitsOutsideFormatSpecifiers("25 min"))
        #expect(!CopyRules.containsDigitsOutsideFormatSpecifiers("%1$@ and %2$lld"))
        #expect(!CopyRules.containsDigitsOutsideFormatSpecifiers("Then %@ once, %.1f%% done"))
        #expect(CopyRules.containsDigitsOutsideFormatSpecifiers("%@ in 3 steps"))
        #expect(CopyRules.containsDigitsOutsideFormatSpecifiers("连续 ３ 晚"), "全角数字也是 Nd")
        #expect(CopyRules.formatSpecifiers(in: "%2$lld 与 %1$@，%%") == ["%2$lld", "%1$@"])
        #expect(CopyRules.formatSpecifiers(in: "Walk {N} min").isEmpty, "后端 {N} 占位符不是格式说明符")
    }
}
