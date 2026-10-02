import Foundation
import Ingestion
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// 阶段 7 Task 15 的实验室部分（执行口径见计划 T15、裁定 R-P7-H8）：W2 表的格、选格与采纳判定、实时补标的回放、第 31 节的排版。
@Suite("标签的 W2 表（计划 Task 15）")
struct LabelVariantTests {

    @Test("格：现行、T15₀、高原八格；次序与 `AltitudeSettings.grid` 相同；标识互不相同")
    func cells() {
        #expect(LabelVariant.all.count == 10)
        #expect(Set(LabelVariant.all.map { $0.id }).count == 10)
        #expect(LabelVariant.control.settings == .legacy && LabelVariant.withoutAltitude.settings == .withoutAltitude)
        let altitudes = LabelVariant.altitudeCells.compactMap { $0.settings.altitude }
        #expect(altitudes == AltitudeSettings.grid)
        #expect(LabelVariant.altitudeCells.allSatisfy { $0.settings.clockShift && $0.settings.feelingUnwell })
    }

    /// 一格：激活 10 人年，红 `red` / 人年；高原段 100 段、窗内红色 `altitudeRed`；空跑起段 `segments` 次 / 10 人年。
    private func tally(red: Int = 24, altitudeRed: Int, segments: Int = 0, detected: Int = 70) -> LabelVariantTally {
        var tally = LabelVariantTally()
        tally.null.cusumDays = 3_653
        tally.null.redEvents = red
        tally.null.behaviorDays = 3_653
        tally.null.longTermDays = 3_653
        tally.infections = DetectionTally(total: 100, detected: detected, delays: Array(repeating: 1, count: detected), backgroundHits: 0)
        var counts = ConfounderSegmentCounts()
        counts.segments = 100
        counts.redEvents = altitudeRed
        tally.confounders.segments[.altitudeSameZone] = counts
        tally.nullAltitudeSegments = segments
        tally.nullRows = 3_653
        return tally
    }

    @Test("选格：只在可行格里取高原段红色最低；0.5 / 100 段内并列取 D、K、R 更严的；起段超预算或检出掉超过 1 个百分点的不可行")
    func selection() {
        var tallies: [LabelVariant: LabelVariantTally] = [.control: tally(altitudeRed: 45), .withoutAltitude: tally(altitudeRed: 44)]
        let reds = [20, 22, 18, 30, 18.3, 25, 26, 40]
        for (variant, red) in zip(LabelVariant.altitudeCells, reds) {
            var cell = tally(altitudeRed: 0)
            cell.confounders.segments[.altitudeSameZone]?.redEvents = Int((red * 10).rounded())
            cell.confounders.segments[.altitudeSameZone]?.segments = 1_000
            tallies[variant] = cell
        }
        // A3（18.0）与 A5（18.3）并列（差 < 0.5）→ 取更严的 A5（D 4 > D 3）。
        #expect(LabelVariantSelection.selectAltitude(tallies)?.id == "A5")
        // A5 空跑起段 6 次 / 10 人年 = 0.6 > 0.5 → 不可行 → A3。
        tallies[LabelVariant.altitudeCells[4]]?.nullAltitudeSegments = 6
        #expect(LabelVariantSelection.selectAltitude(tallies)?.id == "A3")
        // A3 检出 68% < 70% − 1 → 不可行 → A1（20.0）。
        tallies[LabelVariant.altitudeCells[2]] = {
            var cell = tally(altitudeRed: 0, detected: 68)
            cell.confounders.segments[.altitudeSameZone]?.redEvents = 180
            cell.confounders.segments[.altitudeSameZone]?.segments = 1_000
            return cell
        }()
        #expect(LabelVariantSelection.selectAltitude(tallies)?.id == "A1")
        #expect(LabelVariantSelection.withoutAltitudePasses(tallies, isHoldout: false))
        tallies[.withoutAltitude] = tally(red: 40, altitudeRed: 44)
        #expect(!LabelVariantSelection.withoutAltitudePasses(tallies, isHoldout: false), "红色 4.0 > 3.00")
        let report = ReplayReport.labelsMarkdown(
            LabelVariantGrid.Result(configuration: .smoke, variants: LabelVariant.all, tallies: tallies), command: "test", section: .p7Labels
        )
        #expect(report.contains("### 31.W2. ") && report.contains("### 31.W3. ") && report.contains("按预注册选中 **A1"))
    }

    @Test("真跑一位有高原行的用户（缩小版）：现行不打任何新标签；最松的格在高原行里打上 ALTITUDE，且实时输出里段首夜不带（K = 2 的事后补标）")
    func realUser() throws {
        let seed: UInt64 = 20_260_923
        let configuration = ReplayConfiguration(
            populationSeeds: [seed], usersPerSeed: 1, dayRange: 420...420, calibrationSimulations: 200, scenarios: [.null, .altitudeTrips]
        )
        let index = try #require((0..<80).first { index in
            let user = SyntheticUser.generate(populationSeed: seed, userIndex: index, dayRange: 420...420)
            return AltitudeTrip.trips(for: user).contains { $0.meters > 3_000 && $0.nights.count >= 4 && $0.nights.upperBound < 400 }
        })
        let loosest = try #require(LabelVariant.altitudeCells.first)
        let tallies = LabelVariantGrid.evaluateUser(
            seed: seed, userIndex: index, configuration: configuration, variants: [.control, loosest]
        )
        let control = try #require(tallies[.control])
        let cell = try #require(tallies[loosest])
        #expect(control.altitudeSegments.altitudeLabeledNights == 0)
        #expect(cell.altitudeSegments.altitudeLabeledNights > 0)
        #expect(cell.altitudeSegments.segmentsLabeledEarly > 0, "K = 2：第二夜实时带上")
    }
}
