import Foundation
import Testing
import VitalsCore

/// 引导的字（阶段 6 Task 5；附录 C R-P6-34、R-P6-36，裁定 R-P6-21、R-P6-33）：价值说明（one page with three rows since 23 October
/// 2026）的标题、导语与三排的句子都在；引导里除了夜间数据一步的连接
/// 字样（`onboarding.whoop.*`、`onboarding.night.*`）与步数写入一步（`onboarding.whoopWrites.*`）之外不点名 WHOOP、不假定用户有 WHOOP；
/// 冷启动时间线说「明早的数据」，不说打分；产品名是 Longroad。通用的六条（两种语言、占位符成对、死键、禁用表、感叹号与 emoji、
/// `onboarding.tour.*` 无数字）见 `UIStringCatalogTests`。Field Notebook 的引导（D-UI-10 第 17 条）另查 owner 的几个回答落到了字上：
/// 页码不带总数（A8）、巡览用首页的名字（D-UI-25；坡度此前说阻力，A9）、专注一页按「Start focus」说（A1）、收尾说早期估计、不再说点小人看年龄行（A4、A10）。
@Suite("引导的目录")
struct OnboardingCatalogTests {

    static func entries() throws -> [StringCatalogFile.Entry] {
        try UIStringCatalogTests.catalog().semanticEntries.filter { $0.key.hasPrefix("onboarding.") }
    }

    /// 可以点名 WHOOP 的键：夜间数据一步（连接 WHOOP、改用 Apple Watch）、连接视图、步数写入一步。
    static func mayNameWhoop(_ key: String) -> Bool {
        ["onboarding.whoop.", "onboarding.night.", "onboarding.whoopWrites."].contains { key.hasPrefix($0) }
    }

    @Test("目录：价值说明一页的标题与导语、坡度那一排的句子都在；天空那一排没有句子（L12）、示例上没有注（D-UI-23）；专注那一排与小字已离开（U-10），改在专注第一次用时讲")
    func tourPagesExist() throws {
        let catalog = try UIStringCatalogTests.catalog()
        for key in ["onboarding.tour.title", "onboarding.tour.lead", "onboarding.tour.slope.title"] {
            #expect(catalog.entries[key]?.en?.value.isEmpty == false, "缺 \(key)")
        }
        // Roger, 28 November 2026 (the UI text audit's L12): the sky's card has no title (its three skies stay), and the example's
        // notes were Home's own, not the tour's picture words. Since 1 December 2026 the example has no notes at all (D-UI-23:
        // Roger removed the notes from the scene Home, and the tour shows what Home shows), so neither the tour's old note keys
        // nor the notes' own (`scene.annotation.*`) are in the catalog.
        for key in [
            "onboarding.tour.weather.title", "onboarding.tour.note.sky", "onboarding.tour.note.slope", "onboarding.tour.weather.note",
            "onboarding.tour.slope.note",
        ] {
            #expect(catalog.entries[key] == nil, "\(key) is back")
        }
        #expect(!catalog.entries.keys.contains { $0.hasPrefix("scene.annotation.") }, "the notes' words are back")
        for page in ["slope", "weather"] {
            // One page since 23 October 2026 (Roger: too much text): the cells under each row replace the pages' bodies.
            #expect(catalog.entries["onboarding.tour.\(page).body"] == nil, "三页时代的正文还在：\(page)")
        }
        // U-10 (21 November 2026): the focus row and its fine print left the tour; focus is taught at its first use.
        #expect(!catalog.entries.keys.contains { $0.hasPrefix("onboarding.tour.focus.") }, "专注那一排的字还在")
        for key in ["focus.firstUse.body", "focus.firstUse.fine"] {
            #expect(catalog.entries[key]?.en?.value.isEmpty == false, "缺 \(key)")
        }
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

    /// The hill's row said "resistance / 阻力" (A9) until 25 December 2026. Home names the hill recovery and the sky energy now (D-UI-25),
    /// and the tour is where those names are learned, so it says the same two. The sky's row still has no title (L12), so each of its
    /// three cells carries the word itself.
    @Test("目录：巡览用首页的名字：山坡是恢复，天空是精力（D-UI-25）；专注第一次用时的那句不再说点画面开始（A1）")
    func tourCopyFollowsOwnerAnswers() throws {
        let catalog = try UIStringCatalogTests.catalog()
        let slope = try #require(catalog.entries["onboarding.tour.slope.title"])
        #expect(slope.en?.value.contains("recovery") == true)
        #expect(slope.zhHans?.value.contains("恢复") == true)
        for (sky, energy) in [("clear", "high"), ("cloudy", "medium"), ("rain", "low")] {
            let cell = try #require(catalog.entries["onboarding.tour.weather.\(sky)"])
            let reading = try #require(catalog.entries["home.energy.band.\(energy)"])
            #expect(cell.en?.value == reading.en?.value && cell.zhHans?.value == reading.zhHans?.value, "\(sky) is not named as Home names it")
        }
        for entry in try Self.entries() where entry.key.hasPrefix("onboarding.tour.") {
            for (unit, words) in [(entry.en, ["effort", "resistance"]), (entry.zhHans, ["阻力"])] {
                for word in words {
                    #expect(unit?.value.range(of: word, options: .caseInsensitive) == nil, "\(entry.key) 说了 \(word)")
                }
            }
        }
        for key in ["focus.firstUse.body", "focus.firstUse.fine"] {
            let entry = try #require(catalog.entries[key])
            #expect(entry.en?.value.range(of: "hillside", options: .caseInsensitive) == nil, "\(key) 还在说点画面")
            #expect(entry.zhHans?.value.contains("点一下画面") == false, "\(key) 中文还在说点画面")
        }
    }

    /// A body age takes seven nights and a cardio fitness reading (AgeEngine 3.7.1). Until 25 December 2026 both timelines had it in "the
    /// months after"; somebody with nights on the watch can have it the day they install.
    @Test("目录：收尾不再说点小人看年龄行（A4）; body age comes after a week, not in the months after, on both timelines")
    func finalePutsBodyAgeAfterAWeek() throws {
        let catalog = try UIStringCatalogTests.catalog()
        for (weeks, months) in [
            ("onboarding.finale.weeks.body", "onboarding.finale.later.body"),
            ("detail.firstRun.when.weeks.body", "detail.firstRun.when.months.body"),
        ] {
            let soon = try #require(catalog.entries[weeks])
            #expect(soon.en?.value.contains("After a week of nights, your body age appears") == true, "\(weeks)")
            #expect(soon.zhHans?.value.contains("睡满一周，身体年龄") == true, "\(weeks)")
            let later = try #require(catalog.entries[months])
            #expect(later.en?.value.range(of: "body age", options: .caseInsensitive) == nil, "\(months)")
            #expect(later.zhHans?.value.contains("身体年龄") == false, "\(months)")
        }
        for entry in try Self.entries() where entry.key.hasPrefix("onboarding.finale.") {
            #expect(entry.en?.value.range(of: "age line", options: .caseInsensitive) == nil, "\(entry.key) 还在说年龄行")
            #expect(entry.en?.value.range(of: "tap the figure", options: .caseInsensitive) == nil, "\(entry.key) 还在说点小人")
            #expect(entry.zhHans?.value.contains("年龄行") == false, "\(entry.key) 中文还在说年龄行")
        }
    }

    @Test("目录：收尾的两种形式（UI plan lane 3）：有记录时的标题、导语与各站都在，两种语言；数夜的三处有单复数")
    func finaleHistoryForms() throws {
        let catalog = try UIStringCatalogTests.catalog()
        let keys = [
            "onboarding.finale.checking", "onboarding.finale.history.title.today", "onboarding.finale.history.lead.today",
            "onboarding.finale.history.title.tomorrow", "onboarding.finale.history.lead.tomorrow",
            "onboarding.finale.history.lead.incomplete", "onboarding.finale.history.today",
            "onboarding.finale.history.reading %lld", "onboarding.finale.history.read %lld", "onboarding.finale.history.inAMoment",
            "onboarding.finale.history.allSet", "onboarding.finale.history.fromToday", "onboarding.finale.history.fromFirstPicture",
            "onboarding.finale.history.onRecord %lld", "onboarding.finale.history.soFar %lld", "onboarding.finale.history.ownNormal",
            "onboarding.finale.history.togo %lld", "onboarding.finale.history.togo.body", "onboarding.finale.history.enough",
            "onboarding.finale.history.enough.body", "onboarding.finale.history.stale.body",
        ]
        for key in keys {
            let entry = try #require(catalog.entries[key], "缺 \(key)")
            #expect(entry.en?.value.isEmpty == false && entry.zhHans?.value.isEmpty == false, "\(key) 两种语言都要有")
        }
        #expect(catalog.entries["onboarding.finale.history.title.today"]?.en?.value == "Your first picture arrives today")
        #expect(catalog.entries["onboarding.finale.history.title.today"]?.zhHans?.value == "第一张画，今天就到")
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
