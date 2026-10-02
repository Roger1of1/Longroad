import Foundation
import Insights
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// 车道 I T37 第二部分（裁定 R-P7-I23，预注册见车道 I 计划 T37「第二部分」）：第一部分之后的采纳与 T16 自己的约束在 Apple 队列上复验。
@Suite("T37 第二部分：Apple 队列上的复验（车道 I，R-P7-I23）")
struct AppleT37bTests {

    private static let seed: UInt64 = 20_260_923

    @Test("预设：与 apple 同种子、同规模；WHOOP 与 Apple 各一份空跑、急性注入、ln rMSSD −0.12；不跑冻结上限；留出只换种子")
    func presets() {
        let configuration = ReplayConfiguration.appleT37b
        let apple = ReplayConfiguration.apple
        #expect(configuration.populationSeeds == apple.populationSeeds && configuration.usersPerSeed == apple.usersPerSeed)
        #expect(configuration.dayRange == apple.dayRange && configuration.calibrationSimulations == apple.calibrationSimulations)
        #expect(configuration.population == .phase7 && configuration.levelFreezeCaps.isEmpty)
        let expected: [ReplayScenario] = [.null, .acute, .hrvDecline, .appleNull, .appleAcute, ReplayScenario(effects: .hrvDecline, data: .appleWatch)]
        #expect(configuration.scenarios == expected.sorted())
        let holdout = ReplayConfiguration.appleT37bHoldout
        #expect(holdout.populationSeeds == ReplayConfiguration.holdoutSeeds && holdout.scenarios == configuration.scenarios)
    }

    /// 一条规则的合计：一年的 SWC 激活天、`flips` 次翻档、一段 −0.12 爬坡（56 个激活天，注入跑 `care` 天 Care、成对空跑 2 天）。
    private static func policy(flips: Int, care: Int, delay: Int?, careToGo: Int = 0) -> TierPolicyOutcome {
        var null = SlopeTierTally()
        null.swcDays = 365
        null.flips = flips
        null.careToGoSeen = careToGo
        let ramp = TierRampOutcome(
            kind: .hrvDecline, ramp: .init(swcDays: 56, targetDays: care), nullRamp: .init(swcDays: 56, targetDays: 2), entryDelay: delay
        )
        return TierPolicyOutcome(null: null, ramps: [ramp])
    }

    @Test("(b) 的判定 = T16 留出确认的同一条：(i)–(iii) 都满足且翻档少于同口径的 (0, 1)")
    func deviceConfirmation() {
        let current = Self.policy(flips: 20, care: 30, delay: 10)
        typealias Confirmation = TierPolicyPreregistration.DeviceConfirmation
        #expect(Confirmation(current: current, production: Self.policy(flips: 12, care: 30, delay: 12)).passes)
        #expect(Confirmation(current: current, production: Self.policy(flips: 12, care: 30, delay: 13)).passes, "延迟 +3 夜仍过")
        #expect(!Confirmation(current: current, production: Self.policy(flips: 12, care: 29, delay: 12)).passes, "差低 1.8 个百分点：(i) 不过")
        #expect(!Confirmation(current: current, production: Self.policy(flips: 12, care: 30, delay: 14)).passes, "延迟 +4 夜：(ii) 不过")
        #expect(!Confirmation(current: current, production: Self.policy(flips: 12, care: 30, delay: nil)).passes, "窗内没进 Care 按 +∞")
        #expect(!Confirmation(current: current, production: Self.policy(flips: 12, care: 30, delay: 12, careToGo: 1)).passes, "(iii)")
        #expect(!Confirmation(current: current, production: Self.policy(flips: 20, care: 30, delay: 12)).passes, "翻档不少于 (0, 1)")
        let row = Confirmation(current: current, production: Self.policy(flips: 12, care: 30, delay: 12)).production
        #expect(row.settings == .production && row.flipsPerYear.map { abs($0 - 12 * 365.25 / 365) < 1e-9 } == true, "激活人年 = 激活天 ÷ 365.25")
    }

    @Test("缩小版成对回放：Apple 口径的 T16 两行与 Y 表两格都有数、likely 逐日一致；WHOOP 口径的 (b) 与 Z 表的预注册逐位相同；第 35 节各表都出")
    func smallPairedRun() {
        let configuration = ReplayConfiguration(
            populationSeeds: [Self.seed], usersPerSeed: SlowTests.scale(quick: 3, full: 8), dayRange: 380...390,
            calibrationSimulations: 100, scenarios: ReplayConfiguration.appleT37b.scenarios
        )
        let results = ReplayLab.runSequentially(configuration)
        for outcome in results.outcomes {
            #expect(Set(outcome.appleTierPolicies.keys) == [.current, .production])
            #expect(Set(outcome.appleOffSignals.points.keys) == [.likelyOnly, .production])
        }
        let apple = results.appleOffSignals.points
        let production = apple[.production] ?? OffSignalCounts()
        #expect(production.cusumDays > 0 && production.likelyMismatchDays == 0)
        #expect(production.likelyDays == apple[.likelyOnly]?.likelyDays, "likely 与设置无关")
        #expect(apple[.likelyOnly]?.possibleDays == 0)
        #expect(production.infectionClusters > 0, "Apple 急性注入有簇")
        #expect(results.appleTierPolicy(.production).ramps.contains { $0.kind == .hrvDecline }, "Apple 的 −0.12 注入有爬坡痕迹")
        #expect(results.appleTierPolicy(.production).null.swcDays > 0)

        // WHOOP 口径：重构后的计量与 Z 表的预注册逐位相同。
        let preregistration = TierPolicyPreregistration(results: results)
        let whoop = TierPolicyPreregistration.DeviceConfirmation(
            current: results.tierPolicy(.current), production: results.tierPolicy(.production)
        )
        #expect(whoop.current == preregistration.row(.noHysteresis))
        #expect(whoop.production == preregistration.row(.production))
        #expect(whoop.passes == preregistration.confirms(.production))

        let report = ReplayReport.appleT37bMarkdown(results, command: "test", section: .p7AppleT37b)
        for table in ["AG", "AT", "AU", "AV", "AW"] {
            #expect(report.contains("### 35.\(table). "), "\(table)")
        }
        #expect(!report.contains("### AT."), "小标题都带节前缀")
        #expect(report.contains("(a) 按性别硬预算") && report.contains("(b) T16") && report.contains("(c) T21"))
        let holdout = ReplayReport.appleT37bMarkdown(results, command: "test", section: .p7AppleT37bHoldout)
        #expect(holdout.contains("### 35h.AW. ") && holdout.contains("possible ≤ 13"))
    }
}
