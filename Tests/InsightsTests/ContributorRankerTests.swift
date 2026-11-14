import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// 计划 Task 20（裁定 R-P7-29）：准备度解释——按偏离排、只收与显示档同方向的、至多三条、记下的至多一条且排在后面、没有就说没有明显原因。
@Suite("准备度解释：贡献因素、带位置、档位变化（计划 Task 20）")
struct ContributorRankerTests {

    private typealias M = ReadinessInputs.Measured

    /// 范围 [c − 1, c + 1]、值 c + d：偏离恰为 d。
    private func measured(_ signal: ContributorSignal, deviation d: Double, restWhenHigh: Bool = true, center c: Double = 50) -> M {
        M(signal: signal, value: c + d, range: (c - 1)...(c + 1), unit: .beatsPerMinute, restWhenHigh: restWhenHigh)
    }

    private func inputs(_ measured: [M], logged: [ContributorSignal] = [], previous: [StatusTier] = []) -> ReadinessInputs {
        ReadinessInputs(hrvBand: nil, measured: measured, logged: logged, previousDisplayTiers: previous)
    }

    @Test("Care：7 日 HRV 偏离 −1.4、睡眠 RHR +1.2 → 两条，按 |偏离| 排，都往休息推")
    func careTwoContributorsOrdered() {
        let result = ContributorRanker.rank(displayTier: .care, inputs: inputs([
            measured(.sleepingHeartRate, deviation: 1.2),
            measured(.hrvWeek, deviation: -1.4, restWhenHigh: false),
        ]))
        #expect(result.driver == .contributors)
        #expect(result.contributors.map(\.signal) == [.hrvWeek, .sleepingHeartRate])
        #expect(result.contributors.map(\.direction) == [.towardRest, .towardRest])
        #expect(result.contributors.map(\.evidence) == [.measured, .measured])
        #expect(abs((result.contributors.first?.deviation ?? 0) + 1.4) < 1e-12)
    }

    @Test("只有 |偏离| < 1 → 没有明显原因")
    func smallDeviationsGiveNoClearDriver() {
        let result = ContributorRanker.rank(displayTier: .care, inputs: inputs([
            measured(.sleepingHeartRate, deviation: 0.9), measured(.respiratoryRate, deviation: 0.5),
        ]))
        #expect(result.contributors.isEmpty)
        #expect(result.driver == .noClearDriver)
    }

    @Test("方向不一致的不收：Care 日「睡得比需要多」不作原因；Go 日只收往出发推的")
    func directionMustMatchTier() {
        let slept = measured(.sleepVersusNeed, deviation: 1.6, restWhenHigh: false)   // 睡得多 → 往出发推
        let care = ContributorRanker.rank(displayTier: .care, inputs: inputs([slept, measured(.sleepingHeartRate, deviation: 1.1)]))
        #expect(care.contributors.map(\.signal) == [.sleepingHeartRate])
        let go = ContributorRanker.rank(displayTier: .go, inputs: inputs([slept, measured(.sleepingHeartRate, deviation: 1.1)]))
        #expect(go.contributors.map(\.signal) == [.sleepVersusNeed])
        #expect(go.contributors.first?.direction == .towardGo)
    }

    @Test("至多三条；并列按 ContributorSignal 的声明顺序")
    func atMostThreeAndTiesByDeclarationOrder() {
        let result = ContributorRanker.rank(displayTier: .recover, inputs: inputs([
            measured(.skinTemperature, deviation: 2),
            measured(.respiratoryRate, deviation: 2),
            measured(.sleepingHeartRate, deviation: 2),
            measured(.bedtime, deviation: 1.5),
        ]))
        #expect(result.contributors.count == InsightsConstants.Readiness.maximumContributors)
        #expect(result.contributors.map(\.signal) == [.sleepingHeartRate, .respiratoryRate, .skinTemperature])
    }

    @Test("记下的与标签：至多一条、排在测到的之后、占第三个位置；测到的满三条就不出现；Go 日不出现")
    func loggedAtMostOneAfterMeasured() {
        let two = [measured(.sleepingHeartRate, deviation: 1.3), measured(.respiratoryRate, deviation: 1.1)]
        let logged: [ContributorSignal] = [.travel, .loggedAlcohol, .feelingUnwellTag]
        let result = ContributorRanker.rank(displayTier: .care, inputs: inputs(two, logged: logged))
        #expect(result.contributors.map(\.signal) == [.sleepingHeartRate, .respiratoryRate, .feelingUnwellTag])
        #expect(result.contributors.last?.evidence == .logged && result.contributors.last?.deviation == nil)
        let three = two + [measured(.bedtime, deviation: 1.05)]
        #expect(ContributorRanker.rank(displayTier: .care, inputs: inputs(three, logged: logged)).contributors.count == 3)
        let goLogged = ContributorRanker.rank(displayTier: .go, inputs: inputs([], logged: logged))
        #expect(goLogged.contributors.isEmpty && goLogged.driver == .noClearDriver)
        // 只有记下的：一条，driver = contributors。
        let onlyLogged = ContributorRanker.rank(displayTier: .care, inputs: inputs([], logged: [.loggedAlcohol]))
        #expect(onlyLogged.contributors.map(\.signal) == [.loggedAlcohol] && onlyLogged.driver == .contributors)
    }

    @Test("出行、高原、调时钟以标签出现；打卡、身体不适、饮酒、咖啡因以记下的出现")
    func evidenceKinds() {
        for signal: ContributorSignal in [.travel, .altitude, .clockShift] {
            #expect(ContributorRanker.evidence(of: signal) == .label)
        }
        for signal: ContributorSignal in [.feelCheckIn, .feelingUnwellTag, .loggedAlcohol, .loggedLateCaffeine] {
            #expect(ContributorRanker.evidence(of: signal) == .logged)
        }
        let label = ContributorRanker.rank(displayTier: .care, inputs: inputs([], logged: [.altitude]))
        #expect(label.contributors.first?.evidence == .label)
    }

    @Test("WHOOP 的 Recovery / Strain / 睡眠表现分从不作为信号出现")
    func noWhoopScoresAsSignals() {
        let raw = ContributorSignal.allCases.map(\.rawValue).joined(separator: " ").lowercased()
        for banned in ["recovery", "strain", "performance"] {
            #expect(!raw.contains(banned), "\(banned)")
        }
    }

    @Test("Steady：不作解释；|偏离| ≥ 1.5 给一条「值得注意」（两个方向都算），driver 仍是没有明显原因")
    func steadyGivesWorthNotingOnly() {
        let quiet = ContributorRanker.rank(displayTier: .steady, inputs: inputs([measured(.sleepingHeartRate, deviation: 1.4)]))
        #expect(quiet.contributors.isEmpty && quiet.driver == .noClearDriver)
        let notable = ContributorRanker.rank(displayTier: .steady, inputs: inputs(
            [measured(.sleepingHeartRate, deviation: 1.6), measured(.hrvWeek, deviation: 2.1, restWhenHigh: false)],
            logged: [.loggedAlcohol]
        ))
        #expect(notable.contributors.map(\.signal) == [.hrvWeek])
        #expect(notable.contributors.first?.direction == .towardGo)
        #expect(notable.driver == .noClearDriver)
    }

    @Test("带位置：(7 日 ln 均值 − 带中心) / 半宽，裁到 ±3；缺带或半宽为 0 为 nil")
    func bandPositionIsClamped() {
        #expect(ContributorRanker.bandPosition(rolling7: 4.1, band: 4.2...4.4).map { abs($0 + 2) < 1e-9 } == true)
        #expect(ContributorRanker.bandPosition(rolling7: 5.0, band: 4.2...4.4) == 3.0)
        #expect(ContributorRanker.bandPosition(rolling7: 3.0, band: 4.2...4.4) == -3.0)
        #expect(ContributorRanker.bandPosition(rolling7: 4.1, band: nil) == nil)
        #expect(ContributorRanker.bandPosition(rolling7: nil, band: 4.2...4.4) == nil)
        #expect(ContributorRanker.bandPosition(rolling7: 4.1, band: 4.3...4.3) == nil)
    }

    @Test("档位变化：新档连同之前同档的可评估日计持续日数；之前全同档或没有之前 → nil")
    func tierChangeHeldDays() {
        #expect(ContributorRanker.tierChange(today: .care, previous: [.steady, .steady]) == TierChange(from: .steady, to: .care, evaluableDaysHeld: 1))
        #expect(ContributorRanker.tierChange(today: .care, previous: [.go, .steady, .care, .care]) == TierChange(from: .steady, to: .care, evaluableDaysHeld: 3))
        #expect(ContributorRanker.tierChange(today: .steady, previous: [.steady, .steady]) == nil)
        #expect(ContributorRanker.tierChange(today: .steady, previous: []) == nil)
    }

    @Test("偏离与方向：半宽为 0 或值非有限不参与；HRV 在 ln 空间排、显示成毫秒")
    func measuredDeviationAndDisplay() {
        let flat = M(signal: .sleepingHeartRate, value: 60, range: 50...50, unit: .beatsPerMinute, restWhenHigh: true)
        #expect(flat.deviation == nil && flat.direction == nil)
        let hrv = M(
            signal: .hrvWeek, value: 4.1, range: 4.2...4.4, unit: .milliseconds, restWhenHigh: false,
            displayValue: exp(4.1), displayRange: exp(4.2)...exp(4.4)
        )
        let result = ContributorRanker.rank(displayTier: .care, inputs: inputs([hrv]))
        #expect(result.contributors.first?.value == exp(4.1))
        #expect(result.contributors.first?.range == exp(4.2)...exp(4.4))
        #expect(result.contributors.first.map { abs(($0.deviation ?? 0) + 2) < 1e-9 } == true)
    }

    @Test("确定性：输入顺序打乱结果不变")
    func deterministic() {
        let signals = [
            measured(.respiratoryRate, deviation: 1.2), measured(.sleepingHeartRate, deviation: 1.2),
            measured(.bedtime, deviation: 1.7), measured(.priorDayLoad, deviation: 1.01),
        ]
        let a = ContributorRanker.rank(displayTier: .care, inputs: inputs(signals, logged: [.travel, .loggedAlcohol]))
        let b = ContributorRanker.rank(displayTier: .care, inputs: inputs(Array(signals.reversed()), logged: [.loggedAlcohol, .travel]))
        #expect(a.contributors == b.contributors && a.driver == b.driver)
    }

    @Test("报告：没给解释输入时照 T19（无带位置、无贡献因素、driver 没有明显原因）；给了就填带、带位置、贡献因素、档位变化")
    func reportUsesReadinessInputs() throws {
        let base = ReportFixtures.inputs(output: ReportFixtures.output(band: .below, rolling: 4.1))
        let plain = try #require(DailyReportBuilder.build(base).readiness)
        #expect(plain.bandPosition == nil && plain.band == nil && plain.contributors.isEmpty && plain.tierChange == nil)
        #expect(plain.driver == .noClearDriver)

        let readiness = ReadinessInputs(
            hrvBand: 4.2...4.4,
            measured: [measured(.sleepingHeartRate, deviation: 1.3)],
            logged: [.loggedAlcohol],
            previousDisplayTiers: [.steady, .steady]
        )
        let explained = try #require(DailyReportBuilder.build(ReportInputs(
            settlementKind: base.settlementKind, generatedAt: base.generatedAt, versions: base.versions, row: base.row,
            output: base.output, mainSleep: base.mainSleep, apple: base.apple, isAgeCalibrating: base.isAgeCalibrating,
            validHRVNights: base.validHRVNights, validNightsInWeek: base.validNightsInWeek, offSignal: base.offSignal,
            readiness: readiness
        )).readiness)
        #expect(explained.displayTier == plain.displayTier)
        #expect(explained.band == 4.2...4.4)
        #expect(explained.bandPosition.map { abs($0 + 2) < 1e-9 } == true)
        #expect(explained.contributors.map(\.signal) == [.sleepingHeartRate, .loggedAlcohol])
        #expect(explained.driver == .contributors)
        #expect(explained.tierChange == TierChange(from: .steady, to: explained.displayTier, evaluableDaysHeld: 1))
    }

    @Test("句子：测到的代入值与范围（按单位格式化），记下的只陈述；Steady 的那一条带「值得注意」；非 Steady 没有贡献因素 → 没有明显原因")
    func sentences() {
        let rhr = Contributor(
            signal: .sleepingHeartRate, evidence: .measured, direction: .towardRest, deviation: 1.3, value: 57.4, range: 50...55,
            unit: .beatsPerMinute
        )
        let zh = ReportRenderer.contributorSentence(rhr, language: .zhHans)
        #expect(zh == "你睡眠时的心率是每分钟 57 次，你的范围是 50–55 次")
        let alcohol = Contributor(
            signal: .loggedAlcohol, evidence: .logged, direction: .towardRest, deviation: nil, value: nil, range: nil, unit: nil
        )
        #expect(ReportRenderer.contributorSentence(alcohol, language: .en) == "You logged alcohol last night")
        let steady = ReadinessSummary(
            displayTier: .steady, sustainedTier: .steady, rawTier: .steady, displayAdjustment: nil, bandPosition: nil,
            rolling7LnRMSSD: nil, band: nil, contributors: [rhr], driver: .noClearDriver, tierChange: nil
        )
        #expect(ReportRenderer.contributorLines(for: steady, language: .en).first?.hasPrefix("Worth noting: ") == true)
        let care = ReadinessSummary(
            displayTier: .care, sustainedTier: .care, rawTier: .care, displayAdjustment: nil, bandPosition: nil,
            rolling7LnRMSSD: nil, band: nil, contributors: [], driver: .noClearDriver, tierChange: nil
        )
        #expect(ReportRenderer.contributorLines(for: care, language: .zhHans) == [ReportCopy.noClearDriver.text(.zhHans)])
        #expect(ReportRenderer.contributorLines(for: nil, language: .en).isEmpty)
        // 每个信号都有句子；测到的句子占位符齐全。
        for signal in ContributorSignal.allCases {
            #expect(ReportCopy.contributorMeasured(signal) != nil || ReportCopy.contributorLogged(signal) != nil, "\(signal)")
        }
    }

    @Test("前一天负荷的范围：近 28 行 strain 的中位 m 与 P90，范围 [2m − P90, P90]，偏离 ≥ 1 ⇔ ≥ P90；不足 14 个为 nil（周期要已结束才有 strain）")
    func priorLoadRange() throws {
        // A loop with explicitly typed steps: the one-expression `map` took about 3.8 s in the Linux type checker
        // (tools/linux-check/typecheck-time.py), and the Mac's is slower.
        var rows: [FeatureRow] = []
        for index in 0..<30 {
            let start: Date = ReportFixtures.start.addingTimeInterval(Double(index) * 86_400)
            let end: Date = ReportFixtures.start.addingTimeInterval(Double(index + 1) * 86_400)
            let strain: Double = Double(index % 10) + 5
            let cycle = CycleRecord(
                cycleID: CycleID("c\(index)"), start: start, end: end,
                timezoneOffset: 0, strain: strain, scoreState: .scored, updatedAt: ReportFixtures.start
            )
            rows.append(FeatureRow(cycle: cycle, mainSleep: nil, recovery: nil, labels: []))
        }
        let range = try #require(ReadinessInputsBuilder.priorLoadRange(rows: rows, before: 29))
        let values = rows[1..<29].compactMap(\.strain).sorted()
        let median = BandCalculator.quantile(values, 0.5)
        let p90 = BandCalculator.quantile(values, 0.9)
        #expect(range == (2 * median - p90)...p90)
        #expect(ReadinessInputsBuilder.priorLoadRange(rows: Array(rows.prefix(10)), before: 9) == nil)
    }

    @Test("记下的与标签：感觉 1、2 的打卡、身体不适、journal 答是的饮酒 / 晚间咖啡因、TRAVEL，按声明顺序；感觉 3 以上、没记的都不出现")
    func loggedFacts() {
        func checkIn(_ feel: Int) -> FeelCheckIn {
            FeelCheckIn(
                id: "feel.\(feel)", recordedAt: ReportFixtures.start, timezoneOffset: 0, slot: .morning, feel: feel, energy: nil, entry: .app
            )
        }
        #expect(ReadinessInputsBuilder.logged(
            latestCheckIn: checkIn(2), userMarkedUnwell: true, loggedAlcohol: true, loggedLateCaffeine: true, labels: [.travel, .weekend]
        ) == [.feelCheckIn, .feelingUnwellTag, .loggedAlcohol, .loggedLateCaffeine, .travel])
        #expect(ReadinessInputsBuilder.logged(
            latestCheckIn: checkIn(3), userMarkedUnwell: false, loggedAlcohol: false, loggedLateCaffeine: false, labels: [.weekend]
        ).isEmpty)
        #expect(ReadinessInputsBuilder.logged(
            latestCheckIn: nil, userMarkedUnwell: false, loggedAlcohol: true, loggedLateCaffeine: false, labels: []
        ) == [.loggedAlcohol])
    }

    @Test("换上解释只动五样：档、显示调整、7 日均值原样；nil 全清；粘住的档照它自己排（Go 日不收往休息推的）")
    func explainedKeepsTiers() {
        let summary = ReadinessSummary(
            displayTier: .go, sustainedTier: .care, rawTier: .care, displayAdjustment: nil, bandPosition: nil,
            rolling7LnRMSSD: 4.0, band: nil, contributors: [], driver: .noClearDriver, tierChange: nil
        )
        let explained = summary.explained(by: ReadinessInputs(
            hrvBand: 3.9...4.3, measured: [measured(.sleepingHeartRate, deviation: 1.5)], logged: [.loggedAlcohol], previousDisplayTiers: [.care]
        ))
        #expect(explained.displayTier == .go && explained.sustainedTier == .care && explained.rawTier == .care)
        #expect(explained.rolling7LnRMSSD == 4.0 && explained.band == 3.9...4.3)
        #expect(abs((explained.bandPosition ?? 0) + 0.5) < 1e-12)
        #expect(explained.contributors.isEmpty && explained.driver == .noClearDriver, "Go 日：往休息推的与记下的都不收")
        #expect(explained.tierChange == TierChange(from: .care, to: .go, evaluableDaysHeld: 1))
        #expect(explained.explained(by: nil) == summary)
    }
}
