import Foundation
import Testing
import VitalsCore

/// Field Notebook 的读数区与详情页的字（D-UI-8；D-UI-10 第 9、18 条）：`home.*` 与 `detail.*` 不在通用测试的无数字区域里——读数要出数字——
/// 但数字一律经占位符进来（量值来自报告；「近 7 晚」「8 周」这类常数取引擎常量作占位符，不写死，一处改处处跟着改）。来源中立（R-P6-36
/// 延伸到读数区）：只戴 Apple Watch 的人屏上不出现 WHOOP，所以只有详情页的数据来源行 `detail.source.*`（「Data by WHOOP」）可以点名 WHOOP；
/// 产品名是 Longroad，不出现 DualVitals（R-P6-33）。同样的规则在 `tools/strings.py`（`add` 当场拦、`check` 再查一遍）。
/// 通用的六条（两种语言、占位符成对、死键、禁用表、感叹号与 emoji、源码字面量）见 `UIStringCatalogTests`。
@Suite("读数区与详情页的目录")
struct ReadoutCatalogTests {

    /// 读数区（首页的四条读数与今天一行）与详情页的键前缀。
    static let readoutPrefixes = ["home.", "detail."]
    /// 可以点名 WHOOP 的键：详情页的数据来源行（D-UI-10 第 9 条）。
    static let sourcePrefix = "detail.source."

    /// 一条值的问题（空 = 合格）；不是读数区的键不归这里管。
    static func problems(key: String, value: String) -> [String] {
        guard readoutPrefixes.contains(where: key.hasPrefix) else { return [] }
        var found: [String] = []
        if CopyRules.containsDigitsOutsideFormatSpecifiers(value) {
            found.append("\(key)：「\(value)」的数字要经占位符进来（常数取引擎常量，不写死）")
        }
        if !key.hasPrefix(sourcePrefix), value.range(of: "whoop", options: .caseInsensitive) != nil {
            found.append("\(key)：「\(value)」点名了 WHOOP（读数区来源中立，只有 \(sourcePrefix)* 可以）")
        }
        if value.range(of: "dualvitals", options: .caseInsensitive) != nil {
            found.append("\(key)：「\(value)」用了旧名")
        }
        return found
    }

    @Test("前缀：home 与 detail 是语义键的前缀（可跟格式说明符），且不在无数字区域里（读数要出数字）")
    func prefixesAreSemanticAndOutsideTheNoDigitAreas() {
        #expect(StringCatalogFile.isWellFormedSemanticKey("home.entry.slope"))
        #expect(StringCatalogFile.isWellFormedSemanticKey("detail.slope.window %lld"))
        #expect(StringCatalogFile.isSemantic("detail.source.whoop"))
        #expect(!StringCatalogFile.isSemantic("homepage.entry"), "前缀后面要跟点")
        for prefix in Self.readoutPrefixes {
            let overlapping = UIStringCatalogTests.noDigitPrefixes.filter { prefix.hasPrefix($0) || $0.hasPrefix(prefix) }
            #expect(overlapping.isEmpty, "\(prefix) 与无数字区域 \(overlapping) 重叠")
        }
    }

    @Test("规则有牙：写死的数字、来源行之外的 WHOOP、旧名都报；占位符、%%、来源行里的 WHOOP 不报")
    func rulesHaveTeeth() {
        #expect(!Self.problems(key: "detail.slope.window", value: "Last 7 nights").isEmpty)
        #expect(!Self.problems(key: "home.entry.road", value: "近 7 晚").isEmpty)
        #expect(Self.problems(key: "detail.slope.window %lld", value: "Last %lld nights").isEmpty)
        #expect(Self.problems(key: "home.entry.road %lld", value: "%lld%% of today's road").isEmpty)
        #expect(Self.problems(key: "detail.bodyAge.cardio.unit", value: "VO₂ max").isEmpty, "下标 ₂（U+2082）不是 Nd，与 tools/strings.py 的 isdecimal 同口径")
        #expect(Self.problems(key: "detail.pair %@ %lld", value: "%2$lld nights to %1$@").isEmpty)
        #expect(!Self.problems(key: "home.firstRun.fetching", value: "Getting your history from WHOOP").isEmpty)
        #expect(!Self.problems(key: "detail.slope.note", value: "来自 WHOOP 的夜").isEmpty)
        #expect(Self.problems(key: "detail.source.whoop", value: "Data by WHOOP").isEmpty)
        #expect(!Self.problems(key: "home.title", value: "DualVitals").isEmpty)
        #expect(Self.problems(key: "scene.anything", value: "Open WHOOP 2").isEmpty, "不是读数区的键不归这里管")
    }

    @Test("目录：home.* 与 detail.* 的值（两种语言）数字只经占位符、来源中立、不用旧名")
    func catalogEntriesFollowTheRules() throws {
        let entries = try UIStringCatalogTests.catalog().semanticEntries.filter { entry in
            Self.readoutPrefixes.contains(where: entry.key.hasPrefix)
        }
        for entry in entries {
            for unit in [entry.en, entry.zhHans] {
                let found = Self.problems(key: entry.key, value: unit?.value ?? "")
                #expect(found.isEmpty, "\(found)")
            }
        }
    }
}
