import Foundation
import Testing
@testable import VitalsCore

/// 阶段 5 copy-en：语言在边界上决定一次（裁定 R-P5-A3）、双语载体、钟点写法（R-P5-A8）。
@Suite("文案语言与双语载体")
struct CopyLanguageTests {

    @Test("首选本地化 → 语言：按序取第一个认得的，大小写与 _ 不敏感；都认不得回退英文")
    func resolve() {
        #expect(CopyLanguage.resolve(preferredLocalizations: ["en"]) == .en)
        #expect(CopyLanguage.resolve(preferredLocalizations: ["zh-Hans"]) == .zhHans)
        #expect(CopyLanguage.resolve(preferredLocalizations: ["zh-Hans-CN", "en"]) == .zhHans)
        #expect(CopyLanguage.resolve(preferredLocalizations: ["zh_CN"]) == .zhHans)
        #expect(CopyLanguage.resolve(preferredLocalizations: ["zh-SG"]) == .zhHans)
        #expect(CopyLanguage.resolve(preferredLocalizations: ["en-GB", "zh-Hans"]) == .en)
        #expect(CopyLanguage.resolve(preferredLocalizations: ["Base", "zh-hans"]) == .zhHans, "Base 跳过")
        #expect(CopyLanguage.resolve(preferredLocalizations: ["zh-Hant", "zh-TW", "fr"]) == .en, "繁体与别的语言都不认，回退英文")
        #expect(CopyLanguage.resolve(preferredLocalizations: []) == .en)
        #expect(CopyLanguage.fallback == .en)
        #expect(CopyLanguage.allCases.map(\.rawValue) == ["en", "zh-Hans"], "rawValue 是 .lproj 的语言标识符")
    }

    @Test("双语载体：按语言取字；占位符按名代入，没给的原样保留")
    func localizedCopy() {
        let copy = LocalizedCopy(en: "Walk {N} min", zhHans: "走 {N} 分钟")
        #expect(copy.text(.en) == "Walk {N} min" && copy.text(.zhHans) == "走 {N} 分钟")
        #expect(copy.text(.en, ["N": "25"]) == "Walk 25 min")
        #expect(copy.text(.zhHans, ["N": "25", "X": "unused"]) == "走 25 分钟")
        #expect(LocalizedCopy(en: "{a}{b}", zhHans: "{b}{a}").text(.en, ["a": "{b}", "b": "2"]) == "22", "按名字升序代入，结果确定")
    }

    @Test("钟点：英文美式 12 小时制、整点不写分钟；中文 24 小时两位；模一天")
    func clockText() {
        #expect(ClockText.text(minuteOfDay: 23 * 60, language: .en) == "11 PM")
        #expect(ClockText.text(minuteOfDay: 22 * 60 + 30, language: .en) == "10:30 PM")
        #expect(ClockText.text(minuteOfDay: 0, language: .en) == "12 AM")
        #expect(ClockText.text(minuteOfDay: 30, language: .en) == "12:30 AM")
        #expect(ClockText.text(minuteOfDay: 12 * 60, language: .en) == "12 PM")
        #expect(ClockText.text(minuteOfDay: 9 * 60 + 5, language: .en) == "9:05 AM")
        #expect(ClockText.text(minuteOfDay: 23 * 60, language: .zhHans) == "23:00")
        #expect(ClockText.text(minuteOfDay: 30, language: .zhHans) == "00:30")
        #expect(ClockText.text(minuteOfDay: 9 * 60 + 5, language: .zhHans) == "09:05")
        #expect(ClockText.text(minuteOfDay: 1_440, language: .zhHans) == "00:00" && ClockText.text(minuteOfDay: -30, language: .en) == "11:30 PM")
        // 全部 48 个半点：两种语言都各不相同、英文最长 8 个字符（「10:30 PM」「12:30 AM」）、只用 ASCII 空格（ICU 的 U+202F 不出现）。
        for language in CopyLanguage.allCases {
            let all = stride(from: 0, to: 1_440, by: 30).map { ClockText.text(minuteOfDay: $0, language: language) }
            #expect(Set(all).count == 48)
            #expect(all.allSatisfy { $0.count <= (language == .en ? 8 : 5) })
            #expect(all.allSatisfy { !$0.unicodeScalars.contains { $0.value == 0x202F || $0.value == 0x00A0 } })
        }
    }

    @Test("长度预算（裁定 R-P5-A1）：中文 12 / 20 / 20，英文 22 / 36 / 40；成本句只数字母与数字")
    func budgets() {
        #expect(CopyBudget.subtitleSmall.limit(.zhHans) == 12 && CopyBudget.subtitleSmall.limit(.en) == 22)
        #expect(CopyBudget.subtitleMedium.limit(.zhHans) == 20 && CopyBudget.subtitleMedium.limit(.en) == 36)
        #expect(CopyBudget.costSentence.limit(.zhHans) == 20 && CopyBudget.costSentence.limit(.en) == 40)
        #expect(CopyBudget.subtitleSmall.length(of: "今天走 45 分钟，够了") == 12)
        #expect(CopyBudget.costSentence.length(of: "坐了 95 分钟，心率略高，起身后落得快") == 16)
        #expect(CopyBudget.subtitleSmall.fits("Get to bed by 10:30 PM", .en) && !CopyBudget.subtitleSmall.fits("Get to bed by 10:30 PM", .zhHans))
    }
}
