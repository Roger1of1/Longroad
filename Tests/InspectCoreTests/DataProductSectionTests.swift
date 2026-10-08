import Experiment
import Foundation
import Ingestion
import Insights
import Storage
import Testing
import VitalsCore
@testable import InspectCore

/// 第 12 节「数据产品分布」（阶段 7 Task 19）：从库里的 `dailyReport` / `dailyReportShown` 事件读出每个周期最后一份报告，只列比例与次数。
@Suite("核对报告第 12 节：数据产品分布", .serialized)
struct DataProductSectionTests {

    private static func report(
        cycle: String, day: Int, haze: Haze, display: StatusTier?, sustained: StatusTier? = nil, adjustment: DisplayAdjustment? = nil,
        confidence: ConfidenceLevel?, revision: ReportRevision? = nil, offSignal: OffSignalSummary = .none
    ) -> DailyReport {
        DailyReport(
            cycleID: CycleID(cycle), day: LocalDay(year: 2026, month: 9, day: day), generatedAt: Date(timeIntervalSince1970: Double(day) * 86_400),
            versions: EngineVersions(model: "m", age: "a", scene: "s", action: "", insights: Insights.version), settlementKind: .final,
            coverage: NightCoverage(
                sleepDetected: true, recoveryScored: true, inBedHours: 8, asleepHours: 7, hrvQuality: .good, channelsPresent: [],
                watchWearHours: nil, watchWearAdequate: false
            ),
            baseline: BaselineDepth(validHRVNights: 40, bandEstablished: true), confidence: confidence, haze: haze,
            readiness: display.map {
                ReadinessSummary(
                    displayTier: $0, sustainedTier: sustained ?? $0, rawTier: sustained ?? $0, displayAdjustment: adjustment, bandPosition: nil,
                    rolling7LnRMSSD: nil, band: nil, contributors: [], driver: .noClearDriver, tierChange: nil
                )
            },
            offSignal: offSignal, bodyAge: nil, action: nil, feel: nil, dataNotes: [], revision: revision
        )
    }

    @Test("第 12 节：每个周期取最后一份；haze 三档、置信三档、显示档 ≠ 持续档与原因、修订次数、上屏周期都按次数与占比列出")
    func tabulatesReports() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let at = Date(timeIntervalSince1970: 0)
        let early = Self.report(cycle: "a", day: 1, haze: .clear, display: .care, confidence: .high)
        let first = Self.report(cycle: "a", day: 1, haze: .clear, display: .go, confidence: .high)
        let second = Self.report(
            cycle: "b", day: 2, haze: .partial([.watchWearLow]), display: .steady, sustained: .go, adjustment: .lowConfidence,
            confidence: .low, revision: ReportRevision(shownTier: .steady, recomputedTier: .go, reason: .whoopRescored, at: at)
        )
        let third = Self.report(cycle: "c", day: 3, haze: .full([.unscorable]), display: nil, confidence: nil)
        try await DailyReportLog.append(early, at: at, store: store)
        for report in [first, second, third] {
            try await DailyReportLog.append(report, at: at.addingTimeInterval(60), store: store)
        }
        try await DailyReportLog.markShown(first, at: at.addingTimeInterval(120), store: store)

        let dataset = try await InspectStoreLoader.load(from: store, source: .inMemory)
        #expect(dataset.dailyReports.map(\.cycleID.rawValue) == ["a", "b", "c"])
        #expect(dataset.dailyReports.first == first)
        #expect(dataset.dailyReportEventCounts == ["a": 2, "b": 1, "c": 1])
        #expect(dataset.reportShownCycles == 1)

        let section = DataProductSection.render(InspectAnalysis(dataset: dataset, options: InspectOptions(includesForecastSweep: false)))
        #expect(section.hasPrefix("## 12. 数据产品分布"))
        #expect(section.contains("每日报告 3 份（每个周期最后一条）；报告事件 4 条；记过上屏的周期 1 个。"))
        #expect(section.contains("| haze 全（没有档） | 1（33%） |"))
        #expect(section.contains("| haze 部分 | 1（33%） |"))
        #expect(section.contains("| 置信 high（占有档的天） | 1（50%） |"))
        #expect(section.contains("| 显示档 ≠ 持续档 | 1（50%） |"))
        #expect(section.contains("| 　其中 lowConfidence | 1（50%） |"))
        #expect(section.contains("| whoopRescored | 1 |"))
        #expect(section.contains("| 档被粘住（上屏的 ≠ 新算的） | 1 |"))
        #expect(section.contains("| 没有明显原因 | 2（100%） |"), "T20 之前的报告没有解释，按没有明显原因计")
        #expect(!section.contains("| 首因 "))
        #expect(!section.contains("rMSSD") && !section.contains("bpm"), "只列比例与次数")
    }

    @Test("第 12 节「有点不对劲」：三级天数、possible 每月天数、首要通道、likely 对不上红事件期的天、标了身体不适的天（实机第 35 项）")
    func offSignalCounts() {
        func summary(_ grade: OffSignalGrade, _ channels: [OffSignalChannel], aligned: Bool = true, unwell: Bool = false) -> OffSignalSummary {
            OffSignalSummary(
                grade: grade, channelsOutOfRange: channels, consecutiveNights: channels.isEmpty ? 0 : 1, everydayReasons: [],
                showsGenericReasons: false, userMarkedUnwell: unwell, alignedWithAlert: aligned
            )
        }
        let reports = [
            Self.report(cycle: "a", day: 1, haze: .clear, display: .steady, confidence: .high, offSignal: summary(.possible, [.respiratoryRateUp, .hrvDown])),
            Self.report(cycle: "b", day: 2, haze: .clear, display: .recover, confidence: .high, offSignal: summary(.likely, [.restingHeartRateUp])),
            Self.report(cycle: "c", day: 3, haze: .clear, display: .go, confidence: .high, offSignal: summary(.none, [], unwell: true)),
        ]
        let block = DataProductSection.offSignalBlock(reports).joined(separator: "\n")
        #expect(block.contains("| possible | 1（33%）；约 10.1 天 / 月 |"))
        #expect(block.contains("| likely | 1（33%） |"))
        #expect(block.contains("| likely 而没对上急性红事件期（应为 0） | 0 |"))
        #expect(block.contains("| 用户标了身体不适 | 1（33%） |"))
        #expect(block.contains("| possible 的首要通道 respiratoryRateUp | 1 |"))
        #expect(!block.contains("hrvDown"), "只数首要通道")
    }

    @Test("第 12 节「个人实验」：最后一份周分析里每个因子按臂的完成率与应答率、门挡不挡；没有分析时一句话（实机第 32 项）")
    func experimentAttrition() {
        #expect(DataProductSection.experimentBlock([]).joined().contains("还没有 `experimentAnalysis` 事件"))
        let walk = AttritionDiagnostics(
            factor: .walkLength,
            completionByArm: ArmProportions(high: Proportion(successes: 4, trials: 5), low: Proportion(successes: 5, trials: 5)),
            responseByArm: ArmProportions(high: Proportion(successes: 3, trials: 4), low: Proportion(successes: 0, trials: 0))
        )
        let older = ExperimentAnalysis(asOf: Date(timeIntervalSince1970: 0), totalUnits: 1, eligibleUnits: 1, rating: nil, heartRate: nil, distal: nil, moderators: [])
        let latest = ExperimentAnalysis(
            asOf: Date(timeIntervalSince1970: 86_400), totalUnits: 10, eligibleUnits: 8, rating: nil, heartRate: nil, distal: nil, moderators: [],
            attrition: [.walkLength: walk]
        )
        let block = DataProductSection.experimentBlock([older, latest]).joined(separator: "\n")
        #expect(block.contains("单元 10 个、合格 8 个"), "只读最后一份")
        #expect(block.contains("| 走动段（10 对 5 分钟） | 4 / 5（80%） | 5 / 5（100%） | 3 / 4（75%） | 0 / 0 | \(InspectFormat.yesNo(walk.blocksConclusion)) |"))
        #expect(!block.contains("读段间隔"), "这份分析没有的因子不列")
        let legacy = DataProductSection.experimentBlock([older]).joined(separator: "\n")
        #expect(legacy.contains("没有有效性门"))
    }

    @Test("第 12 节：各指标近 12 个月的图表序列——16 个指标各一行，覆盖率与摘要判定（本机全量重放的输出按库重建），只列比例与类别")
    func seriesCoverage() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        try await SyntheticWhoop.documented(days: 70).ingest(into: store)
        let dataset = try await InspectStoreLoader.load(from: store, source: .inMemory)
        let analysis = InspectAnalysis(
            dataset: dataset, options: InspectOptions(sex: .male, ageYears: 35, seed: 7, calibrationSimulations: 200, includesForecastSweep: false)
        )
        let section = DataProductSection.render(analysis)
        #expect(section.contains("### 图表序列：近 12 个月的覆盖率与摘要判定"))
        for metric in MetricID.allCases {
            #expect(section.contains("| \(metric.rawValue) | "), "\(metric)")
        }
        let hrvRow = try #require(section.split(separator: "\n").first { $0.hasPrefix("| hrv | ") })
        #expect(hrvRow.contains("（") && hrvRow.contains("%"), "覆盖率只列天数与占比")
    }

    @Test("第 12 节：库里没有报告（阶段 7 之前的库）→ 一句说明")
    func noReports() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let dataset = try await InspectStoreLoader.load(from: store, source: .inMemory)
        let section = DataProductSection.render(InspectAnalysis(dataset: dataset, options: InspectOptions(includesForecastSweep: false)))
        #expect(section.contains("库里还没有 `dailyReport` 事件"))
        #expect(section.contains("库里还没有 `weeklyDigest` 事件"))
        #expect(section.contains("库里还没有 `behaviorAssociations` 事件"))
        #expect(section.contains("库里还没有 `feelAgreement` 事件"))
    }

    @Test("第 12 节：感觉打卡一致率——每周取最后一份；最新一份的一致与两个方向的分歧（Wilson 区间），过了第 57 条的门就点名方向")
    func feelAgreementReports() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let calmOutcomes: [FeelAgreement] = Array(repeating: FeelAgreement.agrees, count: 60)
        let worseOutcomes: [FeelAgreement] = Array(repeating: FeelAgreement.agrees, count: 33)
            + Array(repeating: FeelAgreement.feelsWorseThanData, count: 27)
        let calm = try #require(FeelAgreementStats.compute(calmOutcomes))
        let worse = try #require(FeelAgreementStats.compute(worseOutcomes))
        let reports = [
            FeelAgreementReport(weekIndex: 356, totalCheckIns: 61, stats: calm),
            FeelAgreementReport(weekIndex: 360, totalCheckIns: 63, stats: calm),
            FeelAgreementReport(weekIndex: 360, totalCheckIns: 64, stats: worse),
        ]
        for (index, report) in reports.enumerated() {
            try await store.appendEvent(
                cycleID: "", kind: FeelAgreementReport.eventKind, detail: try CanonicalJSON.encode(report),
                at: Date(timeIntervalSince1970: Double(index) * 60)
            )
        }
        let dataset = try await InspectStoreLoader.load(from: store, source: .inMemory)
        #expect(dataset.feelAgreementReports == [reports[0], reports[2]])
        let section = DataProductSection.render(InspectAnalysis(dataset: dataset, options: InspectOptions(includesForecastSweep: false)))
        #expect(section.contains("一致率报告 2 份（每周最后一份）；最新一份：第 360 周，累计打卡 64 条，可比的早上打卡 60 条（最近 60 条）。"))
        #expect(section.contains("| 感觉比显示差 | 45% | 33%–58% |"))
        #expect(section.contains("感觉一贯比显示差 → 交 owner 裁是否按人收窄 SWC 带"))
    }

    @Test("第 12 节：行为关联——每周取最后一次；可评估的对与报出条数、按行为分 clear / suggestive 与带提议的条数，只列次数")
    func associationRuns() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let asOf = LocalDay(year: 2026, month: 9, day: 20)
        let association = BehaviorAssociation(
            behavior: .loggedAlcohol, outcome: .nextNightHRV, daysWith: 20, daysWithout: 90, effect: -9, interval95: -14 ... -4,
            unit: .percent, qValue: 0.01, strength: .clear, coOccursWith: [], proposal: nil
        )
        let runs = [
            BehaviorAssociationRun(weekIndex: 350, asOf: asOf, evaluatedPairs: 30, associations: []),
            BehaviorAssociationRun(weekIndex: 350, asOf: asOf, evaluatedPairs: 12, associations: [association]),
            BehaviorAssociationRun(weekIndex: 351, asOf: asOf.adding(days: 7), evaluatedPairs: 14, associations: []),
        ]
        for (index, run) in runs.enumerated() {
            try await store.appendEvent(
                cycleID: "", kind: BehaviorAssociationRun.eventKind, detail: try CanonicalJSON.encode(run),
                at: Date(timeIntervalSince1970: Double(index) * 60)
            )
        }
        let dataset = try await InspectStoreLoader.load(from: store, source: .inMemory)
        #expect(dataset.associationRuns == [runs[1], runs[2]])
        let section = DataProductSection.render(InspectAnalysis(dataset: dataset, options: InspectOptions(includesForecastSweep: false)))
        #expect(section.contains("行为关联 2 周（每周最后一次）；每周可评估的对平均 13.0，报出平均 0.5 条 / 周。"))
        #expect(section.contains("| loggedAlcohol | 1 / 0 | 0 |"))
    }

    @Test("第 12 节：周报 v2——每周取最后一份；各话题出现的周数、第一句的判定、推送那条在第二句的周数，只列次数与占比")
    func weeklyDigests() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let days = LocalDay(year: 2026, month: 9, day: 14)...LocalDay(year: 2026, month: 9, day: 20)
        let trend = DigestSentence(topic: .meaningfulTrends, verdict: .changed(
            metric: .hrv, direction: .lower, magnitude: 9, unit: .percent, weeks: 8
        ))
        let stale = WeeklyDigest(weekIndex: 350, days: days, sentences: [
            DigestSentence(topic: .weekVersusMonth, verdict: .insufficientData(metric: .hrv)),
        ], pushedFindingKey: nil, charts: [])
        let latest = WeeklyDigest(weekIndex: 350, days: days, sentences: [
            DigestSentence(topic: .weekVersusMonth, verdict: .notEnoughChangeToCall(metric: .hrv)), trend,
            DigestSentence(topic: .oneSuggestion, verdict: .suggestion(.keepGoing)),
        ], pushedFindingKey: "longTerm.lnRMSSD.worsening", charts: [.hrv])
        let other = WeeklyDigest(weekIndex: 351, days: days, sentences: [
            DigestSentence(topic: .weekVersusMonth, verdict: .changed(metric: .steps, direction: .higher, magnitude: 1_200, unit: .steps, weeks: 2)),
        ], pushedFindingKey: nil, charts: [.steps])
        for (index, digest) in [stale, latest, other].enumerated() {
            try await store.appendEvent(
                cycleID: "", kind: WeeklyDigest.eventKind, detail: try CanonicalJSON.encode(digest),
                at: Date(timeIntervalSince1970: Double(index) * 60)
            )
        }
        let dataset = try await InspectStoreLoader.load(from: store, source: .inMemory)
        #expect(dataset.weeklyDigests == [latest, other])
        let section = DataProductSection.render(InspectAnalysis(dataset: dataset, options: InspectOptions(includesForecastSweep: false)))
        #expect(section.contains("周报 2 周（每周最后一份）；平均 2.0 句。"))
        #expect(section.contains("| 有「meaningfulTrends」 | 1（50%） |"))
        #expect(section.contains("| 第一句「变化不够判断」 | 1（50%） |"))
        #expect(section.contains("| 第一句说了变化 | 1（50%） |"))
        #expect(section.contains("| 带推送的周里推送那条在第二句 | 1（100%） |"))
        #expect(!section.contains("1200") && !section.contains("bpm"), "只列比例与次数")
    }
}
