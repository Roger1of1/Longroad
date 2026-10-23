import Foundation
import Testing
import VitalsCore

/// 引导的字（阶段 6 Task 5；附录 C R-P6-34、R-P6-36，裁定 R-P6-21、R-P6-33）：价值说明（one page with three rows since 23 October
/// 2026）的标题、导语与三排的句子都在；引导里除了夜间数据一步的连接
/// 字样（`onboarding.whoop.*`、`onboarding.night.*`）与步数写入一步（`onboarding.whoopWrites.*`）之外不点名 WHOOP、不假定用户有 WHOOP；
/// 冷启动时间线说「明早的数据」，不说打分；产品名是 Longroad。通用的六条（两种语言、占位符成对、死键、禁用表、感叹号与 emoji、
/// `onboarding.tour.*` 无数字）见 `UIStringCatalogTests`。Field Notebook 的引导（D-UI-10 第 17 条）另查 owner 的几个回答落到了字上：
/// 页码不带总数（A8）、坡度说阻力（A9）、专注一页按「Start focus」说（A1）、收尾说早期估计、不再说点小人看年龄行（A4、A10）。
@Suite("引导的目录")
struct OnboardingCatalogTests {

    static func entries() throws -> [StringCatalogFile.Entry] {
        try UIStringCatalogTests.catalog().semanticEntries.filter { $0.key.hasPrefix("onboarding.") }
    }

    /// 可以点名 WHOOP 的键：夜间数据一步（连接 WHOOP、改用 Apple Watch）、连接视图、步数写入一步。
    static func mayNameWhoop(_ key: String) -> Bool {
        ["onboarding.whoop.", "onboarding.night.", "onboarding.whoopWrites."].contains { key.hasPrefix($0) }
    }

    @Test("目录：价值说明一页的标题与导语、三排（slope、weather、focus）的句子都在，有个人实验的一句（R-P6-21）；三页时代的正文已删")
    func tourPagesExist() throws {
        let catalog = try UIStringCatalogTests.catalog()
        for key in ["onboarding.tour.title", "onboarding.tour.lead"] {
            #expect(catalog.entries[key]?.en?.value.isEmpty == false, "缺 \(key)")
        }
        for page in ["slope", "weather", "focus"] {
            let key = "onboarding.tour.\(page).title"
            #expect(catalog.entries[key]?.en?.value.isEmpty == false, "缺 \(key)")
            // One page since 23 October 2026 (Roger: too much text): the cells under each row replace the pages' bodies.
            #expect(catalog.entries["onboarding.tour.\(page).body"] == nil, "三页时代的正文还在：\(page)")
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

    @Test("目录：页眉只写「Page N」，不带总数（A8）——一个整数占位符、不说「of」，旧的「Step X of Y」键已删")
    func pageNumberHasNoTotal() throws {
        let catalog = try UIStringCatalogTests.catalog()
        let page = try #require(catalog.entries["onboarding.page %lld"])
        for unit in [page.en, page.zhHans] {
            let value = try #require(unit?.value)
            #expect(value.contains("%lld"), "「\(value)」带页码占位符")
            #expect(value.filter { $0 == "%" }.count == 1, "「\(value)」只有一个占位符（没有总数）")
        }
        #expect(page.en?.value.range(of: " of ", options: .caseInsensitive) == nil, "英文不写「of N」")
        #expect(page.zhHans?.value.contains("共") == false, "中文不写「共 N 页」")
        #expect(catalog.entries["onboarding.progress %lld %lld"] == nil, "旧的进度点读法（Step X of Y）已删")
    }

    @Test("目录：坡度一页说「resistance / 阻力」，不说「effort」（A9）；专注一页按「Start focus」说，不再点画面开始（A1）")
    func tourCopyFollowsOwnerAnswers() throws {
        let catalog = try UIStringCatalogTests.catalog()
        let slope = try #require(catalog.entries["onboarding.tour.slope.title"])
        #expect(slope.en?.value.contains("resistance") == true)
        #expect(slope.zhHans?.value.contains("阻力") == true)
        for entry in try Self.entries() where entry.key.hasPrefix("onboarding.tour.slope.") {
            #expect(entry.en?.value.range(of: "effort", options: .caseInsensitive) == nil, "\(entry.key) 说了 effort")
        }
        for key in ["onboarding.tour.focus.title"] {
            let entry = try #require(catalog.entries[key])
            #expect(entry.en?.value.contains("Start focus") == true, "\(key) 按「Start focus」说")
            #expect(entry.en?.value.range(of: "hillside", options: .caseInsensitive) == nil, "\(key) 还在说点画面")
            #expect(entry.zhHans?.value.contains("开始专注") == true, "\(key) 中文按「开始专注」说")
            #expect(entry.zhHans?.value.contains("点一下画面") == false, "\(key) 中文还在说点画面")
        }
    }

    @Test("目录：收尾不再说点小人看年龄行（A4），身体年龄先给早期估计（A10）")
    func finaleTalksAboutEarlyEstimate() throws {
        let catalog = try UIStringCatalogTests.catalog()
        let later = try #require(catalog.entries["onboarding.finale.later.body"])
        #expect(later.en?.value.contains("early estimate") == true)
        #expect(later.zhHans?.value.contains("早期估计") == true)
        for entry in try Self.entries() where entry.key.hasPrefix("onboarding.finale.") {
            #expect(entry.en?.value.range(of: "age line", options: .caseInsensitive) == nil, "\(entry.key) 还在说年龄行")
            #expect(entry.en?.value.range(of: "tap the figure", options: .caseInsensitive) == nil, "\(entry.key) 还在说点小人")
            #expect(entry.zhHans?.value.contains("年龄行") == false, "\(entry.key) 中文还在说年龄行")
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
