import Foundation
import Testing
@testable import EngineReplayLab

@Suite("ReplayReport：嵌入、排版")
struct ReplayReportTests {

    private typealias Section = ReplayReport.Section

    /// 冻结的七节：第 8 节（2.1.0）、第 9 节（2.2.0）、第 10 节（2.3.0）、第 11 节（2.7.0）、第 12 节（2.8.0）、第 13 节（2.10.0）与第 14 节（2.11.0）。
    private static let frozen = "\(Section.preAdoption.beginMarker)\n2.1.0 的表\n\(Section.preAdoption.endMarker)\n"
        + "\n9.4 人写的核验\n\n\(Section.adopted.beginMarker)\n2.2.0 的表\n\(Section.adopted.endMarker)\n"
        + "\n10.4 人写的核验\n\n\(Section.r4Aligned.beginMarker)\n2.3.0 的表\n\(Section.r4Aligned.endMarker)\n"
        + "\n11.3 人写的发现\n\n\(Section.freezeCap.beginMarker)\n2.7.0 的表\n\(Section.freezeCap.endMarker)\n"
        + "\n12.4 人写的解释\n\n\(Section.partialUpdateFix.beginMarker)\n2.8.0 的表\n\(Section.partialUpdateFix.endMarker)\n"
        + "\n13.2 人写的解释\n\n\(Section.swcDailyRolling.beginMarker)\n2.10.0 的表\n\(Section.swcDailyRolling.endMarker)\n"
        + "\n14.2 人写的解释\n\n\(Section.hrvLongTerm.beginMarker)\n2.11.0 的表\n\(Section.hrvLongTerm.endMarker)\n"

    @Test("有标记时只替换第 15 节两个标记之间，标记外的人写分析与冻结的第 8–14 节不动")
    func embedReplacesBetweenMarkers() {
        let latest = Section.hrvTuning
        let document = "# 标题\n\n\(Self.frozen)\n人写的分析\n\n\(latest.beginMarker)\n旧表\n\(latest.endMarker)\n\n结尾的建议\n"
        let updated = ReplayReport.embed("新表\n", into: document)
        #expect(updated == "# 标题\n\n\(Self.frozen)\n人写的分析\n\n\(latest.beginMarker)\n新表\n\(latest.endMarker)\n\n结尾的建议\n")
        // 再嵌一次结果不变（幂等）。
        #expect(ReplayReport.embed("新表\n", into: updated) == updated)
    }

    @Test("没有第 15 节的标记时追加在末尾（已有的第 8–14 节不当成它）")
    func embedAppendsWithoutMarkers() {
        let document = "# 标题\n" + Self.frozen
        let updated = ReplayReport.embed("表\n", into: document)
        #expect(updated == document + "\n\(Section.hrvTuning.beginMarker)\n表\n\(Section.hrvTuning.endMarker)\n")
    }

    @Test("八节的标记互不包含（按子串定位不会认错节），小标题前缀各不相同")
    func sectionMarkersAreDistinct() {
        let sections = Section.allCases
        #expect(sections == [
            .preAdoption, .adopted, .r4Aligned, .freezeCap, .partialUpdateFix, .swcDailyRolling, .hrvLongTerm, .hrvTuning,
        ])
        for a in sections {
            for b in sections where a != b {
                #expect(!a.beginMarker.contains(b.beginMarker) && !a.endMarker.contains(b.endMarker))
            }
        }
        #expect(Set(sections.map(\.headingPrefix)) == ["", "9.", "10.", "11.", "12.", "13.", "14.", "15."])
    }

    @Test("数字排版固定小数位、不分组；分位数线性插值")
    func formatting() {
        #expect(ReplayReport.fixed(1234.5678) == "1234.57")
        #expect(ReplayReport.fixed(nil) == "—")
        #expect(ReplayReport.fixed(Double.nan) == "—")
        #expect(ReplayReport.percent(0.645) == "65%" || ReplayReport.percent(0.645) == "64%")
        #expect(ReplayReport.quantile([1, 2, 3, 4], 0.5) == 2.5)
        #expect(ReplayReport.quantile([], 0.5) == nil)
        #expect(ReplayReport.table(["a", "b"], [["1", "2"]]) == "| a | b |\n|---|---|\n| 1 | 2 |\n")
    }

    @Test("Wilson 区间：教科书数值（5/10 → 0.237–0.763，0/10 上界 0.278），n = 0 为 nil")
    func wilsonInterval() throws {
        let half = try #require(ReplayReport.wilsonInterval(successes: 5, total: 10))
        #expect(abs(half.lowerBound - 0.2366) < 1e-4 && abs(half.upperBound - 0.7634) < 1e-4)
        let none = try #require(ReplayReport.wilsonInterval(successes: 0, total: 10))
        #expect(none.lowerBound == 0 && abs(none.upperBound - 0.2775) < 1e-4)
        #expect(ReplayReport.wilsonInterval(successes: 0, total: 0) == nil)
        #expect(ReplayReport.percentRange(0.643...0.716) == "64–72%")
    }

    @Test("规格目标的判定方向")
    func targetComparison() {
        #expect(SpecTarget.acuteRed.isMet(by: 3))
        #expect(!SpecTarget.acuteRed.isMet(by: 3.01))
        #expect(SpecTarget.infectionSensitivity.isMet(by: 0.7))
        #expect(!SpecTarget.infectionSensitivity.isMet(by: 0.69))
    }
}
