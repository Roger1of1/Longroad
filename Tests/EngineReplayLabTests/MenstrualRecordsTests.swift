import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

/// 阶段 7 Task 12 第二次预注册（裁定 R-P7-M13）的实验室部分：健康 app 记录的读取模型、两档记录比例的格、选择与采纳判定、21.Q 的排版。
@Suite("月经处理：第二次预注册（读得到健康 app 记录，R-P7-M13）")
struct MenstrualRecordsTests {

    private static let seed: UInt64 = 20_260_923

    @Test("格：每档四个候选 Q1–Q4（新相位 × 四种处理、按健康 app 记录读）；两档、M、Q 与 V0 的网格序互不相同")
    func cells() {
        for share in MenstrualVariant.healthRecordShares {
            let candidates = MenstrualVariant.healthRecordCandidates(share: share)
            let ids = candidates.map { $0.id }
            let handlings = candidates.map { $0.tuning.handling }
            #expect(ids == ["Q1", "Q2", "Q3", "Q4"])
            #expect(handlings == MenstrualHandling.allCases)
            #expect(candidates.allSatisfy { $0.tuning.phaseRule == .anchoredCycle && $0.statusSource == .healthRecords(share: share) })
        }
        let all = [MenstrualVariant.control] + MenstrualVariant.candidates + MenstrualVariant.approvedWhatIf
            + MenstrualVariant.healthRecordShares.flatMap { MenstrualVariant.healthRecordCandidates(share: $0) }
        let orders = Set(all.map { $0.order })
        #expect(orders.count == all.count)
        #expect(MenstrualVariant.healthRecordShares == [0.5, 1.0])
        #expect(ReplayConfiguration.menstrualSelectionSeeds == [20_261_004, 20_261_005, 20_261_006])
        #expect(ReplayConfiguration.menstrualConfirmationSeeds == [20_261_007, 20_261_008, 20_261_009])
        let used = Set(ReplayConfiguration.tuningSeeds + ReplayConfiguration.holdoutSeeds + ReplayConfiguration.freshSeeds)
        #expect(Set(ReplayConfiguration.menstrualSelectionSeeds + ReplayConfiguration.menstrualConfirmationSeeds).isDisjoint(with: used))
        #expect(ReplayConfiguration.menstrualSelection.usersPerSeed == ReplayConfiguration.full.usersPerSeed)
    }

    @Test("记录模型：只有激素避孕与宫内节育器使用者会记；p = 0.5 记了的人在 p = 1.0 一定记了；p = 1.0 全记；区间按真值种类")
    func loggingModel() {
        let users = (0..<120).map { SyntheticUser.generate(populationSeed: Self.seed, userIndex: $0, dayRange: 400...400) }
        var contraception = 0
        var loggedAtHalf = 0
        for user in users {
            let half = MenstrualVariant.loggedContraception(user, share: 0.5)
            let full = MenstrualVariant.loggedContraception(user, share: 1.0)
            switch user.traits.reproductive?.kind {
            case .hormonalContraception, .intrauterineCopper, .intrauterineHormonal:
                contraception += 1
                if half { loggedAtHalf += 1 }
                #expect(full, "p = 1.0 全记")
            case .natural, nil:
                #expect(!half && !full)
            }
            #expect(!half || full, "p = 0.5 记了的人在 p = 1.0 也记了")
            let q = MenstrualVariant.healthRecordCandidates(share: 0.5)[0]
            let status = q.reproductiveStatus(for: user)
            switch user.traits.reproductive?.kind {
            case .hormonalContraception:
                let expected: ReproductiveStatusCoverage = half
                    ? .available([ReproductiveStatusInterval(kind: .contraceptionOral, start: Date(timeIntervalSince1970: 0), end: nil)])
                    : .available([])
                #expect(status == expected)
            case .intrauterineCopper, .intrauterineHormonal:
                let kinds = status.intervals.map { $0.kind }
                let expectedKinds: [ReproductiveStatusInterval.Kind] = half ? [.contraceptionIntrauterine] : []
                #expect(kinds == expectedKinds)
                #expect(status.isAvailable)
            case .natural, nil:
                let empty: ReproductiveStatusCoverage = .available([])
                #expect(status == empty)
            }
        }
        #expect(contraception >= 10)
        #expect(loggedAtHalf > 0 && loggedAtHalf < contraception, "p = 0.5 有人记、有人没记")
    }

    /// 一格：确认层激活 10 人年；男性红 3.0、有记录女性红 2.0、激素避孕者红 `hormonalRed / 10`；激素避孕者按记没记分的 LUTEAL 夜。
    private func tally(
        trackedDetected: Int, loggedLabeled: Int = 0, unloggedLabeled: Int = 50, hormonalRed: Int = 20
    ) -> MenstrualVariantTally {
        var tally = MenstrualVariantTally()
        tally.null.cusumDays = 3_653
        tally.null.redEvents = 20
        tally.null.behaviorDays = 3_653
        tally.null.longTermDays = 3_653
        tally.infections = DetectionTally(total: 100, detected: 70, delays: Array(repeating: 1, count: 70), backgroundHits: 0)
        var male = CyclePhaseCounts()
        male.cusumDays = 3_653
        male.redEvents = 30
        var tracked = CyclePhaseCounts()
        tracked.cusumDays = 3_653
        tracked.redEvents = 20
        tracked.infections = 1_000
        tracked.infectionsDetected = trackedDetected
        var hormonal = CyclePhaseCounts()
        hormonal.cusumDays = 3_653
        hormonal.redEvents = hormonalRed
        tally.cyclePhases.cells[CyclePhaseCell(status: .male, phase: .unknown)] = male
        tally.cyclePhases.cells[CyclePhaseCell(status: .femaleTracked, phase: .luteal)] = tracked
        tally.cyclePhases.cells[CyclePhaseCell(status: .femaleHormonal, phase: .unknown)] = hormonal
        var logged = CyclePhaseTally()
        logged.lutealLabels[.femaleHormonal] = LutealLabelAccuracy(labeled: loggedLabeled, trueLuteal: 0, truePositive: 0)
        var unlogged = CyclePhaseTally()
        unlogged.lutealLabels[.femaleHormonal] = LutealLabelAccuracy(labeled: unloggedLabeled, trueLuteal: 0, truePositive: 0)
        tally.hormonalByLogging = [true: logged, false: unlogged]
        return tally
    }

    /// 两档的网格：V0 的有记录检出 60%、没记的激素避孕者 LUTEAL 100 夜；候选按 `detections` 与各档的改动。
    private func grid(
        _ detections: [Int], loggedLabeledAtFull: [Int] = [0, 0, 0, 0], unloggedLabeled: [Int] = [50, 50, 50, 50],
        hormonalRed: [Int] = [20, 20, 20, 20]
    ) -> [Double: MenstrualRecordsGrid.Cells] {
        var grid: [Double: MenstrualRecordsGrid.Cells] = [:]
        for share in MenstrualVariant.healthRecordShares {
            var cells: MenstrualRecordsGrid.Cells = [.control: tally(trackedDetected: 600, unloggedLabeled: 100)]
            for (index, variant) in MenstrualVariant.healthRecordCandidates(share: share).enumerated() {
                cells[variant] = tally(
                    trackedDetected: detections[index], loggedLabeled: share == 1.0 ? loggedLabeledAtFull[index] : 0,
                    unloggedLabeled: unloggedLabeled[index], hormonalRed: hormonalRed[index]
                )
            }
            grid[share] = cells
        }
        return grid
    }

    @Test("选择：两档都可行才算；目标看 p = 0.5 的有记录检出；0.5 个百分点内并列取改动更少；没记的人 LUTEAL 多于 V0 或激素避孕者红色高于男性都不可行")
    func selection() {
        // Q3 检出最高（72.0%）且两档可行。
        #expect(MenstrualRecordsSelection.select(grid([700, 703, 720, 690])) == .offsetNoR0)
        // Q3 在 p = 1.0 给记了避孕方式的人打了 LUTEAL → 不可行；Q1（70.0%）与 Q2（70.3%）并列 → 改动更少的 Q1。
        #expect(MenstrualRecordsSelection.select(grid([700, 703, 720, 690], loggedLabeledAtFull: [0, 0, 5, 0])) == .stratifiedR0)
        // Q3 没记的人 LUTEAL 150 > V0 的 100 → 不可行。
        #expect(MenstrualRecordsSelection.select(grid([700, 703, 720, 690], unloggedLabeled: [50, 50, 150, 50])) == .stratifiedR0)
        // Q3 激素避孕者红色 4.0 > 男性 3.0 → 不可行。
        #expect(MenstrualRecordsSelection.select(grid([700, 703, 720, 690], hormonalRed: [20, 20, 40, 20])) == .stratifiedR0)
        // 全都不可行 → nil（不采纳）。
        #expect(MenstrualRecordsSelection.select(grid([700, 703, 720, 690], loggedLabeledAtFull: [1, 1, 1, 1])) == nil)
        // 缺一档 → 不可行。
        var missing = grid([700, 703, 720, 690])
        missing[1.0] = nil
        #expect(MenstrualRecordsSelection.select(missing) == nil)
    }

    @Test("采纳：选择种子上选中、确认种子上两档的采纳预算与避孕三条全过；有一条不过就不采纳；21.Q 的排版带全部子节")
    func adoptionAndReport() {
        let selection = grid([700, 703, 720, 690])
        let passing = MenstrualRecordsGrid.Result(
            selectionConfiguration: .smoke, confirmationConfiguration: .smoke, selection: selection, confirmation: selection
        )
        #expect(passing.selected == .offsetNoR0)
        #expect(MenstrualRecordsSelection.adopted(passing) == .offsetNoR0)
        let failing = MenstrualRecordsGrid.Result(
            selectionConfiguration: .smoke, confirmationConfiguration: .smoke, selection: selection,
            confirmation: grid([700, 703, 720, 690], hormonalRed: [20, 20, 40, 20])
        )
        #expect(MenstrualRecordsSelection.adopted(failing) == nil)
        let checks = MenstrualRecordsSelection.confirmation(.offsetNoR0, in: failing.confirmation)
        let failed = checks.filter { !$0.passed }.map { $0.title }
        #expect(failed == [
            MenstrualRecordsSelection.Constraint.hormonalRedNotAboveMale.title, MenstrualRecordsSelection.Constraint.hormonalRedNotAboveMale.title,
        ])
        let report = ReplayReport.menstrualRecordsGrid(passing, command: "test")
        for letter in ["A", "B", "C", "D", "E", "F", "G", "H"] {
            #expect(report.contains("### 21.Q.\(letter). "), "缺 21.Q.\(letter)")
        }
        #expect(report.contains("预注册于计划 T12 第二次预注册（裁定 R-P7-M13），未改动"))
        #expect(report.contains("**采纳 Q3**"))
    }

    @Test("真跑一位记经期的激素避孕者（缩小版）：p = 1.0 的四个候选给她的 LUTEAL 都是 0（门控生效）；V0 两档的计数只差分组")
    func realUser() throws {
        let configuration = ReplayConfiguration(
            populationSeeds: [Self.seed], usersPerSeed: 1, dayRange: 400...400, calibrationSimulations: 200, scenarios: [.null, .acute]
        )
        let index = try #require((0..<80).first { index in
            let user = SyntheticUser.generate(populationSeed: Self.seed, userIndex: index, dayRange: 400...400)
            return user.traits.reproductive?.kind == .hormonalContraception && user.traits.menstrual?.isTracked == true
        })
        let cells = MenstrualRecordsGrid.evaluateUser(seed: Self.seed, userIndex: index, configuration: configuration)
        let full = try #require(cells[1.0])
        for variant in MenstrualVariant.healthRecordCandidates(share: 1.0) {
            let tally = try #require(full[variant])
            #expect(tally.hormonalLutealLabels(logged: true).labeled == 0, "\(variant.id)")
        }
        let controlHalf = try #require(cells[0.5]?[.control])
        let controlFull = try #require(full[.control])
        #expect(controlHalf.null == controlFull.null && controlHalf.cyclePhases == controlFull.cyclePhases)
        #expect(controlFull.hormonalLutealLabels(logged: true).labeled > 0, "V0 读不到避孕，照样给她打 LUTEAL")
    }
}
