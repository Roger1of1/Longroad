import Foundation
import Testing
import VitalsCore
@testable import AppCore

/// 隐私政策正文（阶段 6 Task 7）：两种语言节数与段数相同、每个主题一节、过三张禁用表（免责句除外，与方法页同一口径）、不出现旧名
/// DualVitals、关键承诺逐字在；`docs/privacy-policy.md` 与它逐字一致（改一处要改两处）。
@Suite("隐私政策正文（app 内页面与 docs/privacy-policy.md）")
struct PrivacyPolicyContentTests {

    /// 仓库根目录（本文件在 Tests/AppCoreTests/ 下）。
    private static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    @Test("每个主题恰好一节；两种语言节数相同、每节段数相同、标题与正文都非空；标题不重复")
    func everyTopicHasOneSectionInBothLanguages() {
        let topics = PrivacyPolicyContent.sections.map(\.topic)
        #expect(Set(topics) == Set(PrivacyPolicyTopic.allCases))
        #expect(topics.count == PrivacyPolicyTopic.allCases.count, "一个主题只写一节")
        for language in CopyLanguage.allCases {
            #expect(PrivacyPolicyContent.sections.map { $0.title(language) }.count == PrivacyPolicyContent.sections.count)
            let titles = PrivacyPolicyContent.sections.map { $0.title(language) }
            #expect(Set(titles).count == titles.count, "\(language.rawValue) 标题重复")
            for section in PrivacyPolicyContent.sections {
                #expect(!section.title(language).isEmpty)
                let paragraphs = section.paragraphs(language)
                #expect(!paragraphs.isEmpty && paragraphs.allSatisfy { !$0.isEmpty }, "\(section.topic.rawValue) 没有正文")
            }
        }
        for section in PrivacyPolicyContent.sections {
            #expect(section.paragraphs(.en).count == section.paragraphs(.zhHans).count, "\(section.topic.rawValue) 两种语言段数不同")
        }
        #expect(CopyRules.translationIssues(Self.catalog).isEmpty, "\(CopyRules.translationIssues(Self.catalog))")
    }

    @Test("禁用表：正文两种语言过 wellness、tone、statistics 三张；「医疗 / medical」只在页尾免责句；无感叹号、无 emoji")
    func passesForbiddenLists() {
        for entry in Self.catalog where entry.key != "privacy.disclaimer" {
            for language in CopyLanguage.allCases {
                let text = entry.copy.text(language)
                let hits = CopyRules.forbiddenHits(in: text, language: language, lists: ForbiddenList.allCases)
                #expect(hits.isEmpty, "\(entry.key) \(language.rawValue)：\(hits)")
                #expect(!text.contains("!") && !text.contains("！"), "\(entry.key) \(language.rawValue) 有感叹号")
                #expect(!text.unicodeScalars.contains { $0.properties.isEmojiPresentation }, "\(entry.key) \(language.rawValue) 有 emoji")
            }
        }
        // 页尾免责与方法页同一句：它是唯一允许的例外，且只中「医疗 / medical」这一个词（FDA 一般健康口径的「不是医疗器械」）。
        #expect(PrivacyPolicyContent.disclaimer == MethodsContent.disclaimer)
        #expect(CopyRules.forbiddenHits(in: PrivacyPolicyContent.disclaimer.en, language: .en, lists: [.wellness]) == ["medical"])
        #expect(CopyRules.forbiddenHits(in: PrivacyPolicyContent.disclaimer.zhHans, language: .zhHans, lists: [.wellness]) == ["医疗"])
    }

    @Test("产品名一律 Longroad：两种语言的正文与 docs/privacy-policy.md 都不出现 DualVitals")
    func usesTheCurrentProductName() throws {
        for entry in Self.catalog {
            for language in CopyLanguage.allCases {
                #expect(!entry.copy.text(language).localizedCaseInsensitiveContains("DualVitals"), "\(entry.key) \(language.rawValue)")
            }
        }
        #expect(!(try Self.document()).localizedCaseInsensitiveContains("DualVitals"))
        let english = PrivacyPolicyContent.sections.flatMap { $0.paragraphs(.en) }.joined(separator: " ")
        let chinese = PrivacyPolicyContent.sections.flatMap { $0.paragraphs(.zhHans) }.joined()
        #expect(english.contains("Longroad") && chinese.contains("Longroad"))
    }

    @Test("关键承诺逐字在：没有服务器、只在这台 iPhone、不用于广告、排除 iCloud 备份、钥匙串例外、删除全部、试用与访问结束、夜间数据只来自 Apple Watch")
    func keyPromises() throws {
        func body(_ topic: PrivacyPolicyTopic, _ language: CopyLanguage) throws -> String {
            try #require(PrivacyPolicyContent.sections.first { $0.topic == topic }).paragraphs(language).joined(separator: " ")
        }
        #expect(try body(.overview, .en).contains("no servers"))
        #expect(try body(.overview, .zhHans).contains("没有服务器"))
        #expect(try body(.overview, .en).contains("no ads"))
        #expect(try body(.healthData, .en).contains("never for advertising"))
        #expect(try body(.healthData, .zhHans).contains("从不用于广告"))
        #expect(try body(.healthData, .en).contains("never writes"))
        // 只戴 Apple Watch 时的夜间读项（`HealthReadAudience.appleWatchNights`）与女性档案的三类（`femaleProfile`）。
        for item in ["heart rate variability", "respiratory rate", "blood oxygen", "wrist temperature", "active energy", "physical effort",
                     "contraception", "pregnancy", "lactation", "wheelchair", "VO2 max", "Cycle Tracking"] {
            #expect(try body(.healthData, .en).contains(item), "读项缺「\(item)」")
        }
        for item in ["心率变异性", "呼吸率", "血氧", "腕温", "活动能量", "体能消耗", "避孕", "妊娠", "哺乳", "轮椅", "周期跟踪"] {
            #expect(try body(.healthData, .zhHans).contains(item), "读项缺「\(item)」")
        }
        // Blood pressure is not read (AgeEngine 3.7.0, Roger, 2 November 2026): no section and no copy of the policy says it is.
        for section in PrivacyPolicyContent.sections {
            #expect(!section.paragraphs(.en).joined(separator: " ").localizedCaseInsensitiveContains("blood pressure"), "\(section.topic.rawValue)")
            #expect(!section.paragraphs(.zhHans).joined().contains("血压"), "\(section.topic.rawValue)")
        }
        let document = try Self.document()
        #expect(!document.localizedCaseInsensitiveContains("blood pressure") && !document.contains("血压"))
        #expect(try body(.appleWatchOnly, .en).contains("from Apple Watch, through Apple Health"))
        #expect(try body(.appleWatchOnly, .en).contains("doesn't connect to any other device or online service"))
        #expect(try body(.appleWatchOnly, .zhHans).contains("不连接任何其他设备或在线服务"))
        #expect(try body(.storage, .en).contains("excluded from iCloud Backup"))
        #expect(try body(.storage, .zhHans).contains("排除在 iCloud 备份之外"))
        #expect(try body(.backupsAndDiagnostics, .en).contains("never exports anything on its own"))
        #expect(try body(.backupsAndDiagnostics, .en).contains("no health readings"))
        // The report counts the notifications sent per month (research PR-3), and the policy says so.
        #expect(try body(.backupsAndDiagnostics, .en).contains("how many strain alerts and weekly summaries it sent each month"))
        #expect(try body(.backupsAndDiagnostics, .zhHans).contains("每个月发了几条负荷提醒和每周小结"))
        #expect(try body(.purchases, .en).contains("14-day free trial"))
        #expect(try body(.purchases, .zhHans).contains("14 天免费试用"))
        #expect(try body(.purchases, .en).contains("payment details or Apple ID"))
        // Three tiers (20 November 2026): the subscriptions renew until cancelled, and deleting the data does not cancel them.
        #expect(try body(.purchases, .en).contains("renews automatically until you cancel it"))
        #expect(try body(.purchases, .zhHans).contains("自动续订"))
        #expect(try body(.deletingData, .en).contains("doesn't cancel or undo your App Store subscription or purchase"))
        #expect(!(try body(.purchases, .en)).contains("one-time purchase. The"), "no longer a one-time-purchase app")
        #expect(try body(.accessEnds, .en).contains("stays there until you delete it"))
        // 访问结束写成来源中立（附录 C 裁定 R-P6-36）：不说「停止拉 WHOOP 数据」。
        #expect(!(try body(.accessEnds, .en)).contains("WHOOP"))
        #expect(try body(.deletingData, .en).contains("Delete All Data"))
        #expect(try body(.deletingData, .zhHans).contains("删除全部数据"))
        #expect(try body(.deletingData, .en).contains("next time it's installed"))
        #expect(try body(.generalWellness, .en).contains("general wellness"))
        #expect(PrivacyPolicyContent.disclaimer.en.contains("Not a medical device"))
    }

    @Test("The public release is Apple-Watch-only (23 October 2026): no title or paragraph names WHOOP, in either language")
    func publicTextNamesNoWHOOP() {
        for entry in Self.catalog {
            for language in CopyLanguage.allCases {
                #expect(!entry.copy.text(language).contains("WHOOP"), "\(entry.key) \(language.rawValue)")
            }
        }
    }

    @Test("数字两种语言同步：每段中文里的数字，英文对应段里也有")
    func numbersMatchAcrossLanguages() {
        for section in PrivacyPolicyContent.sections {
            for paragraph in section.paragraphs {
                for number in Self.numbers(in: paragraph.zhHans) {
                    #expect(paragraph.en.contains(number), "\(section.topic.rawValue)：英文缺「\(number)」")
                }
            }
        }
    }

    @Test("docs/privacy-policy.md 与正文逐字一致：两种语言的每个标题、每一段、更新日期与免责句都原样在文件里；文件头写明改一处要改两处")
    func documentMatchesContent() throws {
        let document = try Self.document()
        for language in CopyLanguage.allCases {
            #expect(document.contains(PrivacyPolicyContent.lastUpdated.text(language)), "缺更新日期 \(language.rawValue)")
            #expect(document.contains(PrivacyPolicyContent.disclaimer.text(language)), "缺免责句 \(language.rawValue)")
            for section in PrivacyPolicyContent.sections {
                #expect(document.contains("### " + section.title(language)), "缺标题 \(section.topic.rawValue) \(language.rawValue)")
                for paragraph in section.paragraphs(language) {
                    #expect(document.contains(paragraph), "\(section.topic.rawValue) \(language.rawValue) 的段落与 docs 不一致：\(paragraph.prefix(40))")
                }
            }
        }
        #expect(document.contains("PrivacyPolicyContent"))
        #expect(document.contains("改一处要改两处"))
    }

    // MARK: - 夹具

    /// 隐私政策全部句子（标题、正文、更新日期、免责）。
    static var catalog: [CopyEntry] {
        PrivacyPolicyContent.sections.flatMap { section in
            [CopyEntry("privacy.\(section.topic.rawValue).title", section.title)]
                + section.paragraphs.enumerated().map { CopyEntry("privacy.\(section.topic.rawValue).\($0.offset)", $0.element) }
        } + [
            CopyEntry("privacy.lastUpdated", PrivacyPolicyContent.lastUpdated),
            CopyEntry("privacy.disclaimer", PrivacyPolicyContent.disclaimer),
        ]
    }

    static func document() throws -> String {
        try String(contentsOf: root.appendingPathComponent("docs/privacy-policy.md"), encoding: .utf8)
    }

    /// 段落里的数（连续的 ASCII 数字）。
    static func numbers(in text: String) -> [String] {
        var result: [String] = []
        var current = ""
        for character in text {
            if character.isASCII, character.isNumber {
                current.append(character)
            } else if !current.isEmpty {
                result.append(current)
                current = ""
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }
}
