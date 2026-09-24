import Foundation
import Testing
@testable import EngineReplayLab

@Suite("ReplayReport：嵌入、排版")
struct ReplayReportTests {

    @Test("有标记时只替换两个标记之间，标记外的人写分析不动")
    func embedReplacesBetweenMarkers() {
        let document = "# 标题\n\n人写的分析\n\n\(ReplayReport.beginMarker)\n旧表\n\(ReplayReport.endMarker)\n\n结尾的建议\n"
        let updated = ReplayReport.embed("新表\n", into: document)
        #expect(updated == "# 标题\n\n人写的分析\n\n\(ReplayReport.beginMarker)\n新表\n\(ReplayReport.endMarker)\n\n结尾的建议\n")
        // 再嵌一次结果不变（幂等）。
        #expect(ReplayReport.embed("新表\n", into: updated) == updated)
    }

    @Test("没有标记时追加在末尾")
    func embedAppendsWithoutMarkers() {
        let updated = ReplayReport.embed("表\n", into: "# 标题\n")
        #expect(updated == "# 标题\n\n\(ReplayReport.beginMarker)\n表\n\(ReplayReport.endMarker)\n")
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

    @Test("规格目标的判定方向")
    func targetComparison() {
        #expect(SpecTarget.acuteRed.isMet(by: 3))
        #expect(!SpecTarget.acuteRed.isMet(by: 3.01))
        #expect(SpecTarget.infectionSensitivity.isMet(by: 0.7))
        #expect(!SpecTarget.infectionSensitivity.isMet(by: 0.69))
    }
}
