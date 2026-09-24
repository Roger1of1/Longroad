import Foundation
import Testing
@testable import EngineReplayLab

@Suite("ReplayReport：嵌入、排版")
struct ReplayReportTests {

    private typealias Section = ReplayReport.Section

    @Test("有标记时只替换该节两个标记之间，标记外的人写分析与别的节不动")
    func embedReplacesBetweenMarkers() {
        let frozen = "\(Section.preAdoption.beginMarker)\n2.1.0 的表\n\(Section.preAdoption.endMarker)\n"
        let document = "# 标题\n\n\(frozen)\n人写的分析\n\n\(Section.adopted.beginMarker)\n旧表\n\(Section.adopted.endMarker)\n\n结尾的建议\n"
        let updated = ReplayReport.embed("新表\n", into: document)
        #expect(updated == "# 标题\n\n\(frozen)\n人写的分析\n\n\(Section.adopted.beginMarker)\n新表\n\(Section.adopted.endMarker)\n\n结尾的建议\n")
        // 再嵌一次结果不变（幂等）。
        #expect(ReplayReport.embed("新表\n", into: updated) == updated)
    }

    @Test("没有该节的标记时追加在末尾（已有的第 8 节不当成它）")
    func embedAppendsWithoutMarkers() {
        let frozen = "# 标题\n\(Section.preAdoption.beginMarker)\n旧\n\(Section.preAdoption.endMarker)\n"
        let updated = ReplayReport.embed("表\n", into: frozen)
        #expect(updated == frozen + "\n\(Section.adopted.beginMarker)\n表\n\(Section.adopted.endMarker)\n")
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
