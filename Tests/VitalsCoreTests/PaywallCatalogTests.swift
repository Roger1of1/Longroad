import Foundation
import Testing
import VitalsCore

/// 付费墙与锁定叠层的字（阶段 6 Task 4；裁定 R-P6-8，指南 3.1.1）：`paywall.*` 与 `locked.*` 不在通用测试的无数字区域里，这里另守——
/// 数字只许在占位符里（试用天数、价格都来自常量与 App Store，不写死）；试用条款的四项披露都在、价格键带 `%@`；来源中立（R-P6-36）；
/// 产品名是 Longroad（R-P6-33）。通用的六条（两种语言、占位符成对、死键、禁用表、感叹号与 emoji）见 `UIStringCatalogTests`。
@Suite("付费墙与锁定的目录")
struct PaywallCatalogTests {

    static func entries() throws -> [StringCatalogFile.Entry] {
        try UIStringCatalogTests.catalog().semanticEntries.filter { $0.key.hasPrefix("paywall.") || $0.key.hasPrefix("locked.") }
    }

    @Test("目录：paywall.* 与 locked.* 的值只有占位符里有数字；试用条款的价格键带 %@ 价格占位")
    func digitsOnlyInPlaceholders() throws {
        let entries = try Self.entries()
        #expect(!entries.isEmpty)
        for entry in entries {
            for unit in [entry.en, entry.zhHans] {
                #expect(!CopyRules.containsDigitsOutsideFormatSpecifiers(unit?.value ?? ""), "\(entry.key)：「\(unit?.value ?? "")」有数字")
            }
        }
        let catalog = try UIStringCatalogTests.catalog()
        let price = try #require(catalog.entries["paywall.terms.price %@"], "试用条款的价格键")
        #expect(CopyRules.formatSpecifiers(in: price.en?.value ?? "") == ["%@"])
        #expect(CopyRules.formatSpecifiers(in: price.zhHans?.value ?? "") == ["%@"])
    }

    @Test("目录：试用条款四项披露都在（时长、到期停什么、之后的一次性价格、不扣费），时长的天数是占位符")
    func trialTermsDisclosuresExist() throws {
        let catalog = try UIStringCatalogTests.catalog()
        for key in ["paywall.terms.length %lld", "paywall.terms.afterTrial", "paywall.terms.price %@", "paywall.terms.noCharge"] {
            #expect(catalog.entries[key]?.en?.value.isEmpty == false, "缺 \(key)")
        }
        let length = try #require(catalog.entries["paywall.terms.length %lld"])
        #expect(CopyRules.formatSpecifiers(in: length.en?.value ?? "") == ["%lld"])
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
