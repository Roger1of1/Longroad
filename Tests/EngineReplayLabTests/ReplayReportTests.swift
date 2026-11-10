import Foundation
import Testing
@testable import EngineReplayLab

@Suite("ReplayReport：嵌入、排版")
struct ReplayReportTests {

    private typealias Section = ReplayReport.Section

    /// 冻结的十三节：第 8 节（2.1.0）、第 9 节（2.2.0）、第 10 节（2.3.0）、第 11 节（2.7.0）、第 12 节（2.8.0）、第 13 节（2.10.0）、
    /// 第 14 节（2.11.0）、第 15 节（R-F3 的网格，阶段 6 人群）、第 16 节（阶段 7 人群的现行基线）、第 17 节（Task 5 的跨源行）、
    /// 第 18 节（Task 6 的 SRI 通道）与第 19 节（Task 14 的协变量边缘化，2.12.0），后四节各有调参与留出两段。
    private static let frozen = "\(Section.preAdoption.beginMarker)\n2.1.0 的表\n\(Section.preAdoption.endMarker)\n"
        + "\n9.4 人写的核验\n\n\(Section.adopted.beginMarker)\n2.2.0 的表\n\(Section.adopted.endMarker)\n"
        + "\n10.4 人写的核验\n\n\(Section.r4Aligned.beginMarker)\n2.3.0 的表\n\(Section.r4Aligned.endMarker)\n"
        + "\n11.3 人写的发现\n\n\(Section.freezeCap.beginMarker)\n2.7.0 的表\n\(Section.freezeCap.endMarker)\n"
        + "\n12.4 人写的解释\n\n\(Section.partialUpdateFix.beginMarker)\n2.8.0 的表\n\(Section.partialUpdateFix.endMarker)\n"
        + "\n13.2 人写的解释\n\n\(Section.swcDailyRolling.beginMarker)\n2.10.0 的表\n\(Section.swcDailyRolling.endMarker)\n"
        + "\n14.2 人写的解释\n\n\(Section.hrvLongTerm.beginMarker)\n2.11.0 的表\n\(Section.hrvLongTerm.endMarker)\n"
        + "\n15.2 人写的解释\n\n\(Section.hrvTuning.beginMarker)\nR-F3 的表\n\(Section.hrvTuning.endMarker)\n"
        + "\n16 人写的读法\n\n\(Section.p7Baseline.beginMarker)\nV₀ 的表\n\(Section.p7Baseline.endMarker)\n"
        + "\n\(Section.p7BaselineHoldout.beginMarker)\nV₀ 的留出表\n\(Section.p7BaselineHoldout.endMarker)\n"
        + "\n17 人写的读法\n\n\(Section.p7CrossSource.beginMarker)\n跨源的表\n\(Section.p7CrossSource.endMarker)\n"
        + "\n\(Section.p7CrossSourceHoldout.beginMarker)\n跨源的留出表\n\(Section.p7CrossSourceHoldout.endMarker)\n"
        + "\n18 人写的读法\n\n\(Section.p7SRI.beginMarker)\nSRI 的表\n\(Section.p7SRI.endMarker)\n"
        + "\n\(Section.p7SRIHoldout.beginMarker)\nSRI 的留出表\n\(Section.p7SRIHoldout.endMarker)\n"
        + "\n19 人写的读法\n\n\(Section.p7Covariates.beginMarker)\n2.12.0 的表\n\(Section.p7Covariates.endMarker)\n"
        + "\n\(Section.p7CovariatesHoldout.beginMarker)\n2.12.0 的留出表\n\(Section.p7CovariatesHoldout.endMarker)\n"

    @Test("有标记时只替换第 22 节两个标记之间，标记外的人写分析与冻结的第 8–19 节不动")
    func embedReplacesBetweenMarkers() {
        let latest = Section.p7Hysteresis
        let document = "# 标题\n\n\(Self.frozen)\n人写的分析\n\n\(latest.beginMarker)\n旧表\n\(latest.endMarker)\n\n结尾的建议\n"
        let updated = ReplayReport.embed("新表\n", into: document)
        #expect(updated == "# 标题\n\n\(Self.frozen)\n人写的分析\n\n\(latest.beginMarker)\n新表\n\(latest.endMarker)\n\n结尾的建议\n")
        // 再嵌一次结果不变（幂等）。
        #expect(ReplayReport.embed("新表\n", into: updated) == updated)
    }

    @Test("没有第 22 节的标记时追加在末尾（已有的第 8–19 节不当成它）")
    func embedAppendsWithoutMarkers() {
        let document = "# 标题\n" + Self.frozen
        let updated = ReplayReport.embed("表\n", into: document)
        #expect(updated == document + "\n\(Section.p7Hysteresis.beginMarker)\n表\n\(Section.p7Hysteresis.endMarker)\n")
    }

    @Test("各节的标记互不包含（按子串定位不会认错节），小标题前缀各不相同")
    func sectionMarkersAreDistinct() {
        let sections = Section.allCases
        #expect(sections == [
            .preAdoption, .adopted, .r4Aligned, .freezeCap, .partialUpdateFix, .swcDailyRolling, .hrvLongTerm, .hrvTuning,
            .p7Baseline, .p7BaselineHoldout, .p7CrossSource, .p7CrossSourceHoldout, .p7SRI, .p7SRIHoldout, .p7Covariates, .p7CovariatesHoldout, .p7Hysteresis, .p7HysteresisHoldout, .p7AcuteGrid, .p7AcuteRound4, .p7A3, .p7A3Holdout,
            .p7AppleCohort, .p7AppleCohortHoldout, .p7AppleDevice, .p7AppleDeviceHoldout, .p7AppleAblation, .p7AppleGate, .p7AppleGateHoldout, .p7AppleT37, .p7AppleT37Holdout, .p7MenstrualGrid,
            .p7Associations, .p7AssociationsHoldout, .p7AppleSlope, .p7AppleSlopeHoldout,
            .p7OffSignal, .p7OffSignalHoldout, .p7MenstrualRecords, .p7Labels, .p7LabelsHoldout,
            .p7OffSignal2, .p7OffSignal2Holdout, .p7OffSignal2Fresh, .p7LongTermInference, .p7LongTermInferenceHoldout,
            .p7DaytimeGate, .p7DaytimeGateHoldout, .p7Cardio, .p7CardioHoldout, .p7AppleT37b, .p7AppleT37bHoldout, .p7AppleLoad, .p7AppleLoadHoldout,
            .p7Final, .p7FinalHoldout, .p7FinalApple, .p7FinalAppleHoldout, .acComparators, .acAppleGap,
            .realism, .realismHoldout, .realismApple, .realismAppleHoldout, .rd2LevelShift,
            .appleAcuteGapGrid, .appleAcuteGapHoldout, .appleAcuteGapFresh, .dailyAge, .pictureCombinations,
            .pictureCombinationsHoldout,
        ])
        for a in sections {
            for b in sections where a != b {
                #expect(!a.beginMarker.contains(b.beginMarker) && !a.endMarker.contains(b.endMarker))
            }
        }
        #expect(Set(sections.map(\.headingPrefix)) == [
            "", "9.", "10.", "11.", "12.", "13.", "14.", "15.", "16.", "16h.", "17.", "17h.", "18.", "18h.", "19.", "19h.", "22.", "22h.", "20.", "20.4.", "20.5.", "20.5h.",
            "23.", "23h.", "24.", "24h.", "25.", "26.", "26h.", "27.", "27h.", "21.G.",
            "28.", "28h.", "29.", "29h.", "30.", "30h.", "21.Q.", "31.", "31h.", "30b.", "30bh.", "30bf.", "32.", "32h.", "33.", "33h.", "34.", "34h.", "35.", "35h.", "36.", "36h.", "37.", "37h.", "37a.", "37ah.", "38.", "39.",
            "40.", "40h.", "40a.", "40ah.", "41.", "42.", "42h.", "42f.", "43.", "44.", "44h.",
        ])
        #expect(Set(sections.map(\.headingPrefix)).count == sections.count)
        // 阶段 7 的节标记按计划「replay-results-p7-<任务号>」命名。
        #expect(Section.p7Baseline.beginMarker.contains("replay-results-p7-2:begin"))
        #expect(Section.p7BaselineHoldout.beginMarker.contains("replay-results-p7-2-holdout:begin"))
        #expect(Section.p7CrossSource.beginMarker.contains("replay-results-p7-5:begin"))
        #expect(Section.p7CrossSourceHoldout.beginMarker.contains("replay-results-p7-5-holdout:begin"))
        #expect(Section.p7SRI.beginMarker.contains("replay-results-p7-6:begin"))
        #expect(Section.p7SRIHoldout.beginMarker.contains("replay-results-p7-6-holdout:begin"))
        #expect(Section.p7Covariates.beginMarker.contains("replay-results-p7-14:begin"))
        #expect(Section.p7MenstrualGrid.beginMarker.contains("replay-results-p7-12-grid:begin"))
        #expect(Section.p7CovariatesHoldout.beginMarker.contains("replay-results-p7-14-holdout:begin"))
        #expect(Section.p7Hysteresis.beginMarker.contains("replay-results-p7-16:begin"))
        #expect(Section.p7HysteresisHoldout.beginMarker.contains("replay-results-p7-16-holdout:begin"))
        #expect(Section.p7AcuteGrid.beginMarker.contains("replay-results-p7-10:begin"))
        #expect(Section.p7AcuteRound4.beginMarker.contains("replay-results-p7-11-round4:begin"))
        #expect(Section.p7A3.beginMarker.contains("replay-results-p7-11:begin"))
        #expect(Section.p7A3Holdout.beginMarker.contains("replay-results-p7-11-holdout:begin"))
        #expect(Section.p7AppleCohort.beginMarker.contains("replay-results-p7-29:begin"))
        #expect(Section.p7AppleDevice.beginMarker.contains("replay-results-p7-33:begin"))
        #expect(Section.p7AppleDeviceHoldout.beginMarker.contains("replay-results-p7-33-holdout:begin"))
        #expect(Section.p7AppleAblation.beginMarker.contains("replay-results-p7-33c:begin"))
        #expect(Section.p7AppleGate.beginMarker.contains("replay-results-p7-33d:begin"))
        #expect(Section.p7AppleGateHoldout.beginMarker.contains("replay-results-p7-33d-holdout:begin"))
        #expect(Section.p7AppleT37.beginMarker.contains("replay-results-p7-37:begin"))
        #expect(Section.p7AppleT37Holdout.beginMarker.contains("replay-results-p7-37-holdout:begin"))
        #expect(Section.p7Associations.beginMarker.contains("replay-results-p7-25:begin"))
        #expect(Section.p7AssociationsHoldout.beginMarker.contains("replay-results-p7-25-holdout:begin"))
    }

    @Test("第 22 节的生成段有 begin / end 标记且重跑不覆盖人写的节：调参与留出两段各自替换，人写的第 22 节正文与冻结的第 8–19 节不动")
    func phase7SectionsEmbedIndependently() {
        let document = "# 标题\n\n\(Self.frozen)\n## 22. 坡度档滞回\n\n22.1 人写的解释\n"
        let first = ReplayReport.embed("### 22.Z. 坡度档 v1\n", into: document, section: .p7Hysteresis)
        let both = ReplayReport.embed("### 22h.Z. 坡度档 v1\n", into: first, section: .p7HysteresisHoldout)
        #expect(both.hasPrefix(document))
        #expect(both.contains(Section.p7Hysteresis.beginMarker) && both.contains(Section.p7Hysteresis.endMarker))
        #expect(both.contains(Section.p7HysteresisHoldout.beginMarker) && both.contains(Section.p7HysteresisHoldout.endMarker))
        // 重跑调参子表：只换它自己两个标记之间，留出子表、人写的节与冻结的节原样。
        let rerun = ReplayReport.embed("### 22.Z. 坡度档 v2\n", into: both, section: .p7Hysteresis)
        #expect(rerun.contains("### 22.Z. 坡度档 v2") && !rerun.contains("### 22.Z. 坡度档 v1"))
        #expect(rerun.contains("### 22h.Z. 坡度档 v1") && rerun.hasPrefix(document))
        #expect(rerun.replacingOccurrences(of: "v2", with: "v1") == both)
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
