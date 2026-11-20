import Foundation
import Testing
import VitalsCore

/// 付费墙与锁定叠层的字（阶段 6 Task 4；裁定 R-P6-8，指南 3.1.1、3.1.2; three tiers since 20 November 2026）：`paywall.*` 与 `locked.*` 不在
/// 通用测试的无数字区域里，这里另守——数字只许在占位符里（试用天数、价格、取消的提前小时数都来自 App Store 与常量，不写死）；每个方案的
/// 条款都在、价格经 `%@` 进来；来源中立（R-P6-36）；产品名是 Longroad（R-P6-33）。通用的六条（两种语言、占位符成对、死键、禁用表、感叹号与
/// emoji）见 `UIStringCatalogTests`。
@Suite("付费墙与锁定的目录")
struct PaywallCatalogTests {

    static func entries() throws -> [StringCatalogFile.Entry] {
        try UIStringCatalogTests.catalog().semanticEntries.filter { $0.key.hasPrefix("paywall.") || $0.key.hasPrefix("locked.") }
    }

    @Test("目录：paywall.* 与 locked.* 的值只有占位符里有数字；每个方案的条款经 %@ 收价格")
    func digitsOnlyInPlaceholders() throws {
        let entries = try Self.entries()
        #expect(!entries.isEmpty)
        for entry in entries {
            for unit in [entry.en, entry.zhHans] {
                #expect(!CopyRules.containsDigitsOutsideFormatSpecifiers(unit?.value ?? ""), "\(entry.key)：「\(unit?.value ?? "")」有数字")
            }
        }
        let catalog = try UIStringCatalogTests.catalog()
        for key in Self.planTermsKeys {
            let entry = try #require(catalog.entries[key], "缺 \(key)")
            for value in [entry.en?.value ?? "", entry.zhHans?.value ?? ""] {
                #expect(CopyRules.formatSpecifiers(in: value).contains { $0.hasSuffix("@") }, "\(key)：「\(value)」没有价格占位")
            }
        }
    }

    /// The terms of each plan (guideline 3.1.2: the billed price, the period, the automatic renewal, how to cancel), each with the
    /// price as a placeholder; the trial's and the subscriptions' also carry the days and the hours as placeholders.
    static let planTermsKeys: [String] = [
        "paywall.terms.yearlyTrial %lld %@ %lld", "paywall.terms.yearly %@ %lld", "paywall.terms.monthly %@ %lld",
        "paywall.terms.lifetime %@", "paywall.terms.renews %@",
    ]

    @Test("目录：the trial's disclosures (its length, the price it renews into, the automatic renewal, cancelling 24 hours before, when the Apple Account is charged); the subscriptions say they renew and how to cancel")
    func trialTermsDisclosuresExist() throws {
        let catalog = try UIStringCatalogTests.catalog()
        let disclosures: [String] = [
            "paywall.terms.length %lld", "paywall.terms.yearlyTrial %lld %@ %lld", "paywall.terms.chargedAfterTrial", "paywall.terms.charged",
        ]
        for key in disclosures {
            #expect(catalog.entries[key]?.en?.value.isEmpty == false, "缺 \(key)")
        }
        let length = try #require(catalog.entries["paywall.terms.length %lld"])
        #expect(CopyRules.formatSpecifiers(in: length.en?.value ?? "") == ["%lld"])
        let trial = try #require(catalog.entries["paywall.terms.yearlyTrial %lld %@ %lld"])
        let english: String = trial.en?.value ?? ""
        #expect(english.contains("renews automatically"), "the trial says it renews automatically")
        #expect(english.contains("cancel at least"), "the trial says how long before its end to cancel")
        for key in ["paywall.terms.yearly %@ %lld", "paywall.terms.monthly %@ %lld"] {
            let value: String = catalog.entries[key]?.en?.value ?? ""
            #expect(value.contains("renews automatically") && value.contains("cancel at least"), "\(key)：「\(value)」")
        }
        #expect(catalog.entries["paywall.terms.lifetime %@"]?.en?.value.contains("Not a subscription") == true)
    }

    @Test("目录：nothing on the purchase screens still sells the retired one-time unlock or the $0 trial")
    func noRetiredOneTimeUnlock() throws {
        for entry in try Self.entries() {
            for unit in [entry.en, entry.zhHans] {
                let value = unit?.value ?? ""
                #expect(value.range(of: "unlock once", options: .caseInsensitive) == nil, "\(entry.key)：「\(value)」")
                #expect(value.range(of: "no automatic charge", options: .caseInsensitive) == nil, "\(entry.key)：「\(value)」")
                #expect(!value.contains("一次性解锁"), "\(entry.key)：「\(value)」")
            }
        }
    }


    @Test("目录：付费墙与锁定的字来源中立（不点名 WHOOP，R-P6-36）；产品名是 Longroad，不出现 DualVitals（R-P6-33）")
    func sourceNeutralAndRenamed() throws {
        for entry in try Self.entries() {
            for unit in [entry.en, entry.zhHans] {
                let value = unit?.value ?? ""
                #expect(value.range(of: "whoop", options: .caseInsensitive) == nil, "\(entry.key)：「\(value)」点名了 WHOOP")
                #expect(value.range(of: "dualvitals", options: .caseInsensitive) == nil, "\(entry.key)：「\(value)」用了旧名")
            }
        }
    }
}
