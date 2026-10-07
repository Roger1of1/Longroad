import Foundation
import Testing
import VitalsCore

/// 引导的字（阶段 6 Task 5；附录 C R-P6-34、R-P6-36，裁定 R-P6-21、R-P6-33）：价值说明三页的标题与正文都在；引导里除了夜间数据一步的连接
/// 字样（`onboarding.whoop.*`、`onboarding.night.*`）与步数写入一步（`onboarding.whoopWrites.*`）之外不点名 WHOOP、不假定用户有 WHOOP；
/// 冷启动时间线说「明早的数据」，不说打分；产品名是 Longroad。通用的六条（两种语言、占位符成对、死键、禁用表、感叹号与 emoji、
/// `onboarding.tour.*` 无数字）见 `UIStringCatalogTests`。
@Suite("引导的目录")
struct OnboardingCatalogTests {

    static func entries() throws -> [StringCatalogFile.Entry] {
        try UIStringCatalogTests.catalog().semanticEntries.filter { $0.key.hasPrefix("onboarding.") }
    }

    /// 可以点名 WHOOP 的键：夜间数据一步（连接 WHOOP、改用 Apple Watch）、连接视图、步数写入一步。
    static func mayNameWhoop(_ key: String) -> Bool {
        ["onboarding.whoop.", "onboarding.night.", "onboarding.whoopWrites."].contains { key.hasPrefix($0) }
    }

    @Test("目录：价值说明三页（slope、weather、focus）的标题与正文都在，第三页有个人实验的一句（R-P6-21）")
    func tourPagesExist() throws {
        let catalog = try UIStringCatalogTests.catalog()
        for page in ["slope", "weather", "focus"] {
            for part in ["title", "body"] {
                let key = "onboarding.tour.\(page).\(part)"
                #expect(catalog.entries[key]?.en?.value.isEmpty == false, "缺 \(key)")
            }
        }
        #expect(catalog.entries["onboarding.tour.focus.experiment"]?.en?.value.isEmpty == false)
        #expect(catalog.entries["onboarding.tour.example"]?.en?.value.isEmpty == false, "示例场景的角标")
    }

    @Test("目录：引导来源中立——夜间数据与步数写入两步之外不点名 WHOOP（R-P6-36）；产品名是 Longroad，不出现 DualVitals（R-P6-33）")
    func sourceNeutralOutsideTheNightStep() throws {
        let entries = try Self.entries()
        #expect(!entries.isEmpty)
        for entry in entries {
            for unit in [entry.en, entry.zhHans] {
                let value = unit?.value ?? ""
                if !Self.mayNameWhoop(entry.key) {
                    #expect(value.range(of: "whoop", options: .caseInsensitive) == nil, "\(entry.key)：「\(value)」点名了 WHOOP")
                }
                #expect(value.range(of: "dualvitals", options: .caseInsensitive) == nil, "\(entry.key)：「\(value)」用了旧名")
            }
        }
    }

    @Test("目录：冷启动时间线等的是「明早的数据」，不是打分（R-P6-36）")
    func coldStartWaitsForData() throws {
        let catalog = try UIStringCatalogTests.catalog()
        let tomorrow = try #require(catalog.entries["onboarding.finale.tomorrow.body"])
        #expect(tomorrow.en?.value.contains("data") == true)
        #expect(tomorrow.zhHans?.value.contains("数据") == true)
        for entry in try Self.entries() where entry.key.hasPrefix("onboarding.finale.") {
            #expect(entry.en?.value.range(of: "score", options: .caseInsensitive) == nil, "\(entry.key) 说了打分")
            #expect(entry.zhHans?.value.contains("打分") == false, "\(entry.key) 说了打分")
        }
    }
}
