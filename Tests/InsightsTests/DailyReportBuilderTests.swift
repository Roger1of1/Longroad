import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// 每日报告的组装（Task 19，裁定 R-P7-3…6）。
@Suite("DailyReportBuilder：覆盖、haze、置信、暂定基线、显示档与唯一来源的不变式")
struct DailyReportBuilderTests {

    typealias F = ReportFixtures

    @Test("组装：一切正常的带上 → haze 清、置信 high、显示档 = 持续档 = Go，7 日均值照填，贡献因素留给 T20")
    func completeDay() throws {
        let report = DailyReportBuilder.build(F.inputs(output: F.output(band: .above, rolling: 4.3)))
        #expect(report.haze == .clear)
        #expect(report.confidence == .high)
        let readiness = try #require(report.readiness)
        #expect(readiness.displayTier == .go)
        #expect(readiness.sustainedTier == .go)
        #expect(readiness.rawTier == .go)
        #expect(readiness.displayAdjustment == nil)
        #expect(readiness.rolling7LnRMSSD == 4.3)
        #expect(readiness.contributors.isEmpty && readiness.bandPosition == nil && readiness.band == nil && readiness.tierChange == nil)
        #expect(readiness.driver == .noClearDriver)
        #expect(report.baseline == BaselineDepth(validHRVNights: 60, bandEstablished: true))
        #expect(report.settlementKind == .final && report.revision == nil && report.offSignal == .none)
        #expect(report.cycleID == CycleID("c1") && report.generatedAt == F.settledAt)
    }

    @Test("持续档读引擎的持续带（阶段 7 Task 16）：逐日在带下、持续带仍在带内 → 持续档 = 显示档 = Steady，rawTier = Care；旧输出（没有持续带）退回逐日带")
    func sustainedTierReadsSustainedBand() throws {
        let output = F.output(band: .below, sustainedBand: .within, rolling: 3.9)
        let readiness = try #require(DailyReportBuilder.build(F.inputs(output: output)).readiness)
        #expect(readiness.sustainedTier == .steady && readiness.displayTier == .steady)
        #expect(readiness.rawTier == .care)
        #expect(DailyReportBuilder.sustainedTier(output: output, row: F.inputs(output: output).row) == .steady)
        let legacy = try #require(DailyReportBuilder.build(F.inputs(output: F.output(band: .below, rolling: 3.9))).readiness)
        #expect(legacy.sustainedTier == .care && legacy.rawTier == .care)
    }

    @Test("组装：未打分 → haze 全（unscorable）、readiness nil、confidence nil")
    func unscoredNight() {
        let report = DailyReportBuilder.build(F.inputs(recovery: F.recovery(scored: false)))
        #expect(report.haze == .full([.unscorable]))
        #expect(report.readiness == nil)
        #expect(report.confidence == nil)
        #expect(report.coverage.hrvQuality == .missing)
    }

    @Test("组装：佩戴不足 → haze 部分（watchWearLow）、readiness 照出；HealthKit 读不到 → appleDataUnavailable；身体年龄校准中 → bodyAgeCalibrating")
    func partialHaze() {
        let low = DailyReportBuilder.build(F.inputs(output: F.output(band: .above), apple: F.apple(buckets: 119)))
        #expect(low.haze == .partial([.watchWearLow]))
        #expect(low.coverage.watchWearHours == 119 * 5.0 / 60)
        let unread = DailyReportBuilder.build(F.inputs(output: F.output(band: .below), apple: nil))
        #expect(unread.haze == .partial([.appleDataUnavailable]))
        let calibrating = DailyReportBuilder.build(F.inputs(output: F.output(band: .above), calibrating: true))
        #expect(calibrating.haze == .partial([.bodyAgeCalibrating]))
        // 裁定 R-P7-E4：这三个部分原因只关小人，坡度照常——置信不因它们降，显示档不向 Steady 收。
        #expect(low.confidence == .high && low.readiness?.displayTier == .go && low.readiness?.displayAdjustment == nil)
        #expect(unread.confidence == .high && unread.readiness?.displayTier == .care)
        #expect(calibrating.confidence == .high && calibrating.readiness?.displayTier == .go)
    }

    @Test("置信看的 haze（R-P7-E4）：全的原样；部分的只留关系到 HRV 读数的原因（目前没有 → 清）")
    func readinessHaze() {
        #expect(DailyReportBuilder.readinessHaze(.full([.unscorable, .watchWearLow])) == .full([.unscorable, .watchWearLow]))
        #expect(DailyReportBuilder.readinessHaze(.partial([.watchWearLow, .appleDataUnavailable, .bodyAgeCalibrating])) == .clear)
        #expect(DailyReportBuilder.readinessHaze(.clear) == .clear)
        #expect(InsightsConstants.Confidence.readinessPartialReasons.isEmpty)
    }

    @Test("组装：暂定基线（累计有效夜 20）→ baseline.isTentative、置信 low；21 → 不暂定")
    func tentativeBaseline() {
        let tentative = DailyReportBuilder.build(F.inputs(output: F.output(band: .below), hrvNights: 20))
        #expect(tentative.baseline.isTentative)
        #expect(tentative.confidence == .low)
        #expect(tentative.readiness?.displayTier == .steady)
        #expect(tentative.readiness?.displayAdjustment == .lowConfidence)
        let settled = DailyReportBuilder.build(F.inputs(output: F.output(band: .below), hrvNights: 21))
        #expect(!settled.baseline.isTentative)
        #expect(settled.readiness?.displayTier == .care)
    }

    @Test("组装：临时结算 → settlementKind provisional、haze 全（awaitingScore），与「基线暂定」分开（R-P7-4）")
    func provisionalIsNotTentative() {
        let report = DailyReportBuilder.build(F.inputs(kind: .provisional, recovery: F.recovery(scored: false)))
        #expect(report.settlementKind == .provisional)
        #expect(report.haze == .full([.awaitingScore]))
        #expect(!report.baseline.isTentative)
        #expect(report.readiness == nil)
    }

    @Test("组装：带层未激活 → bandNotEstablished；有 7 日均值却没有带 → bandNotEstablished；带在、7 日均值缺 → weekWindowThin")
    func bandAndWeekWindow() {
        let inactive = DailyReportBuilder.build(F.inputs(output: F.output(band: .unavailable, swcBand: false, rolling: nil)))
        #expect(inactive.haze == .full([.bandNotEstablished]))
        #expect(!inactive.baseline.bandEstablished)
        let noBand = DailyReportBuilder.build(F.inputs(output: F.output(band: .unavailable, rolling: 4.1)))
        #expect(noBand.haze == .full([.bandNotEstablished]))
        let thin = DailyReportBuilder.build(F.inputs(output: F.output(band: .unavailable, rolling: nil), weekNights: 2))
        #expect(thin.haze == .full([.weekWindowThin]))
        #expect(thin.baseline.bandEstablished)
        #expect(thin.readiness == nil && thin.confidence == nil)
    }

    @Test("组装：TRAVEL → travelNotAssessed；急性黄 → 持续档 Recover；7 日窗 4 夜 → medium；慢波 29 分 → medium")
    func travelAcuteAndMedium() {
        #expect(DailyReportBuilder.build(F.inputs(output: F.output(labels: [.travel]))).haze == .full([.travelNotAssessed]))
        let yellow = DailyReportBuilder.build(F.inputs(output: F.output(band: .above, yellow: true)))
        #expect(yellow.readiness?.sustainedTier == .recover && yellow.readiness?.displayTier == .recover)
        #expect(DailyReportBuilder.build(F.inputs(weekNights: 4)).confidence == .medium)
        #expect(DailyReportBuilder.build(F.inputs(mainSleep: F.sleep(slowWave: 29 * 60))).confidence == .medium)
    }

    @Test("组装：引擎说 7 日均值可评估时，计数按至少 3 夜算（「够不够」以引擎为准，计数只再分 3–4 与 ≥ 5）")
    func weekNightsFloorWhenEvaluable() {
        #expect(DailyReportBuilder.build(F.inputs(weekNights: 1)).confidence == .medium)
    }

    @Test("组装：报告的当地日 = 行的夜锚点日（周期开始 − 12 h，按周期自己的时区）")
    func reportDay() {
        // 周期开始于 2026-09-21T14:13:20Z：UTC 夜锚点 02:13 → 09-21；+10 h 下开始于当地 09-22 00:13、锚点 09-21 12:13 → 09-21；
        // −15 h 下开始于当地 09-20 23:13、锚点 09-20 11:13 → 09-20。
        #expect(DailyReportBuilder.build(F.inputs()).day == LocalDay(year: 2026, month: 9, day: 21))
        #expect(DailyReportBuilder.build(F.inputs(offset: 10 * 3_600)).day == LocalDay(year: 2026, month: 9, day: 21))
        #expect(DailyReportBuilder.build(F.inputs(offset: -15 * 3_600)).day == LocalDay(year: 2026, month: 9, day: 20))
    }

    @Test("确定性：同一输入两次组装逐位相同（含编码字节）")
    func deterministic() throws {
        let inputs = F.inputs(output: F.output(band: .below, rolling: 3.9), apple: F.apple(buckets: 80), hrvNights: 18)
        let first = DailyReportBuilder.build(inputs)
        let second = DailyReportBuilder.build(inputs)
        #expect(first == second)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        #expect(try encoder.encode(first) == encoder.encode(second))
    }

    @Test("唯一来源的不变式（性质测试）：显示档为 nil ⇔ haze 全 ⇔ 置信 nil；持续档 nil 时 haze 必有一个「全」的原因，带位置不可用而急性或 likely 定了 Recover 的夜除外（1.3.0）")
    func displayTierNilIffHazeFull() {
        var generator = SplitMix(seed: 20260925)
        var bandless = 0
        for _ in 0..<2_000 {
            let bands: [BandPosition] = [.above, .within, .below, .unavailable]
            let labels: Set<ContextLabel> = generator.next() % 5 == 0 ? [.travel] : (generator.next() % 4 == 0 ? [.weekend] : [])
            let output = F.output(
                band: bands[Int(generator.next() % 4)], swcBand: generator.next() % 5 != 0,
                rolling: generator.next() % 4 == 0 ? nil : 4.1, labels: labels, yellow: generator.next() % 9 == 0,
                red: generator.next() % 13 == 0
            )
            let kind: SettlementKind = [.final, .provisional, .corrected][Int(generator.next() % 3)]
            let inputs = F.inputs(
                kind: kind, output: output, recovery: F.recovery(scored: generator.next() % 6 != 0, calibrating: generator.next() % 8 == 0),
                mainSleep: generator.next() % 10 == 0 ? nil : F.sleep(slowWave: generator.next() % 3 == 0 ? 600 : 5_400),
                apple: generator.next() % 5 == 0 ? nil : F.apple(buckets: Int(generator.next() % 200)),
                calibrating: generator.next() % 6 == 0, hrvNights: Int(generator.next() % 60), weekNights: Int(generator.next() % 8),
                offSignal: generator.next() % 7 == 0 ? Self.likely : .none
            )
            let report = DailyReportBuilder.build(inputs)
            #expect((report.readiness == nil) == report.haze.isFull)
            #expect((report.confidence == nil) == report.haze.isFull)
            if DailyReportBuilder.sustainedTier(output: output, row: inputs.row) == nil {
                if let readiness = report.readiness {
                    // The one exception (1.3.0): the band reason moved into the readiness, Recover, low confidence.
                    bandless += 1
                    #expect(readiness.bandUnavailable != nil && readiness.displayTier == .recover && report.confidence == .low)
                    #expect(
                        DailyReportBuilder.bandUnavailableTier(output: output, row: inputs.row, offSignal: inputs.offSignal.grade) != nil
                    )
                    #expect(report.haze.reasons.allSatisfy { !$0.isFull })
                } else {
                    #expect(report.haze.isFull)
                }
            } else {
                #expect(report.readiness?.bandUnavailable == nil)
            }
        }
        #expect(bandless > 0, "the generator reaches the 1.3.0 exception")
    }

    // MARK: - Band position unavailable, acute layer set (Insights 1.3.0, Roger's decision of 29 October 2026)

    /// "Something's off" likely: a confirmed red in the past 7 days.
    static let likely = OffSignalSummary(
        grade: .likely, channelsOutOfRange: [.restingHeartRateUp], consecutiveNights: 2, everydayReasons: [], showsGenericReasons: false,
        userMarkedUnwell: false, alignedWithAlert: true
    )

    /// The two band-unavailable nights: the 7-night window too thin (a sick user tagging feeling unwell, so fewer than 3 valid
    /// nights) and the band not set up yet (weeks 5–8: the acute rules count days, the band counts scored nights).
    static func bandless(_ reason: HazeReason, yellow: Bool, red: Bool) -> DailyEngineOutput {
        reason == .weekWindowThin
            ? F.output(band: .unavailable, rolling: nil, labels: [.feelingUnwell], yellow: yellow, red: red)
            : F.output(band: .unavailable, swcBand: false, rolling: nil, yellow: yellow, red: red)
    }

    static let bandReasons: [HazeReason] = [.weekWindowThin, .bandNotEstablished]

    @Test("Band unavailable + acute yellow → Recover (sustained Recover, no adjustment); the haze gives up the band reason; confidence low",
          arguments: DailyReportBuilderTests.bandReasons)
    func bandUnavailableYellowIsRecover(reason: HazeReason) throws {
        let output = Self.bandless(reason, yellow: true, red: false)
        let inputs = F.inputs(output: output, weekNights: 2)
        let report = DailyReportBuilder.build(inputs)
        #expect(report.haze == .clear)
        #expect(report.confidence == .low)
        let readiness = try #require(report.readiness)
        #expect(readiness.displayTier == .recover && readiness.sustainedTier == .recover && readiness.rawTier == .recover)
        #expect(readiness.displayAdjustment == nil)
        #expect(readiness.bandUnavailable == reason)
        #expect(readiness.rolling7LnRMSSD == nil && readiness.band == nil && readiness.bandPosition == nil)
        #expect(report.displayTier == .recover)
        #expect(report.baseline.bandEstablished == (reason == .weekWindowThin))
        // The engine's tier is untouched: the settlement's status item still has none.
        #expect(DailyReportBuilder.sustainedTier(output: output, row: inputs.row) == nil)
        #expect(DailyReportBuilder.bandUnavailableTier(output: output, row: inputs.row, offSignal: .none) == .recover)
    }

    @Test("Band unavailable + confirmed red → Recover", arguments: DailyReportBuilderTests.bandReasons)
    func bandUnavailableRedIsRecover(reason: HazeReason) throws {
        for offSignal in [OffSignalSummary.none, Self.likely] {
            let report = DailyReportBuilder.build(F.inputs(output: Self.bandless(reason, yellow: false, red: true), offSignal: offSignal))
            let readiness = try #require(report.readiness)
            #expect(readiness.displayTier == .recover && readiness.sustainedTier == .recover && readiness.displayAdjustment == nil)
            #expect(readiness.bandUnavailable == reason)
            #expect(report.haze == .clear && report.confidence == .low)
        }
    }

    @Test("Band unavailable + likely only → Recover by the display rule (sustained Steady stand-in, possibleOffSignal)",
          arguments: DailyReportBuilderTests.bandReasons)
    func bandUnavailableLikelyIsRecover(reason: HazeReason) throws {
        let report = DailyReportBuilder.build(F.inputs(output: Self.bandless(reason, yellow: false, red: false), offSignal: Self.likely))
        let readiness = try #require(report.readiness)
        #expect(readiness.displayTier == .recover)
        #expect(readiness.sustainedTier == .steady && readiness.rawTier == .steady)
        #expect(readiness.displayAdjustment == .possibleOffSignal)
        #expect(readiness.bandUnavailable == reason)
        #expect(report.haze == .clear && report.confidence == .low)
    }

    @Test("Band unavailable + nothing acute (possible at most) → still no readiness: haze full, dashed Steady, as before",
          arguments: DailyReportBuilderTests.bandReasons)
    func bandUnavailableQuietIsUnchanged(reason: HazeReason) {
        let possible = OffSignalSummary(
            grade: .possible, channelsOutOfRange: [.restingHeartRateUp], consecutiveNights: 1, everydayReasons: [],
            showsGenericReasons: true, userMarkedUnwell: true, alignedWithAlert: true
        )
        for offSignal in [OffSignalSummary.none, possible] {
            let output = Self.bandless(reason, yellow: false, red: false)
            let report = DailyReportBuilder.build(F.inputs(output: output, weekNights: 2, offSignal: offSignal))
            #expect(report.haze == .full([reason]), "\(offSignal.grade)")
            #expect(report.readiness == nil && report.confidence == nil && report.displayTier == nil)
        }
    }

    @Test("Band unavailable + acute, but TRAVEL, unscored, provisional or no sleep record → unchanged (haze full, no readiness)",
          arguments: DailyReportBuilderTests.bandReasons)
    func bandUnavailableOtherFullReasonsUnchanged(reason: HazeReason) {
        let acute = Self.bandless(reason, yellow: true, red: true)
        let travel = F.output(band: .unavailable, swcBand: reason == .weekWindowThin, rolling: nil, labels: [.travel], yellow: true, red: true)
        let cases: [(String, ReportInputs)] = [
            ("travel", F.inputs(output: travel, offSignal: Self.likely)),
            ("unscored", F.inputs(output: acute, recovery: F.recovery(scored: false), offSignal: Self.likely)),
            ("provisional", F.inputs(kind: .provisional, output: acute, recovery: F.recovery(scored: false), offSignal: Self.likely)),
            ("no sleep record", F.inputs(output: acute, mainSleep: nil, offSignal: Self.likely)),
        ]
        for (name, inputs) in cases {
            let report = DailyReportBuilder.build(inputs)
            #expect(report.haze.isFull && report.haze.reasons.contains(reason), "\(name)")
            #expect(report.readiness == nil && report.confidence == nil, "\(name)")
        }
        #expect(DailyReportBuilder.bandUnavailableTier(output: travel, row: F.inputs(output: travel).row, offSignal: .likely) == nil)
        let unscored = F.inputs(output: acute, recovery: F.recovery(scored: false))
        #expect(DailyReportBuilder.bandUnavailableTier(output: acute, row: unscored.row, offSignal: .likely) == nil)
    }

    @Test("Band unavailable + acute keeps the partial reasons (the figure's line art) and drops only the band reason")
    func bandUnavailableKeepsPartialReasons() {
        let output = Self.bandless(.weekWindowThin, yellow: true, red: false)
        let report = DailyReportBuilder.build(F.inputs(output: output, apple: F.apple(buckets: 100), calibrating: true, weekNights: 1))
        #expect(report.haze == .partial([.watchWearLow, .bodyAgeCalibrating]))
        #expect(report.confidence == .low && report.readiness?.displayTier == .recover)
        #expect(report.readiness?.bandUnavailable == .weekWindowThin)
    }

    @Test("A night with a band is unchanged by 1.3.0: same tiers and adjustments, no bandUnavailable, no new key in the encoding")
    func bandNightsUnchanged() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        for band in [BandPosition.above, .within, .below] {
            for (yellow, red) in [(false, false), (true, false), (false, true)] {
                for offSignal in [OffSignalSummary.none, Self.likely] {
                    let output = F.output(band: band, yellow: yellow, red: red)
                    let report = DailyReportBuilder.build(F.inputs(output: output, offSignal: offSignal))
                    let readiness = try #require(report.readiness)
                    #expect(report.haze == .clear && report.confidence == .high)
                    #expect(readiness.bandUnavailable == nil)
                    let acute = yellow || red
                    let sustained: StatusTier = acute ? .recover : (band == .above ? .go : band == .below ? .care : .steady)
                    let likely = offSignal.grade == .likely
                    #expect(readiness.sustainedTier == sustained)
                    #expect(readiness.displayTier == (acute || likely ? .recover : sustained))
                    #expect(readiness.displayAdjustment == (likely && !acute ? .possibleOffSignal : nil))
                    #expect(!String(decoding: try encoder.encode(report), as: UTF8.self).contains("bandUnavailable"))
                }
            }
        }
    }

    @Test("Renderer: a Recover night without a band says why there is no band reading, where the haze reason used to be")
    func bandUnavailableRendersReason() {
        let shown = DailyReportBuilder.build(F.inputs(output: Self.bandless(.weekWindowThin, yellow: true, red: false), weekNights: 2))
        let lines = ReportRenderer.lines(for: shown, language: .en)
        #expect(lines.first == ReportCopy.hazeWeekWindowThin.text(.en))
        #expect(lines.contains(ReportCopy.confidenceLow.text(.en)))
        let quiet = DailyReportBuilder.build(F.inputs(output: Self.bandless(.weekWindowThin, yellow: false, red: false), weekNights: 2))
        #expect(ReportRenderer.lines(for: quiet, language: .en) == [ReportCopy.hazeWeekWindowThin.text(.en)])
    }

    @Test("夜数：7 日窗只数最后 7 行里检测器可用、有 ln rMSSD、标签不在带的排除集里的夜；累计有效 HRV 夜不看标签")
    func nightCounter() {
        func row(scored: Bool = true, calibrating: Bool = false, hrv: Double? = 60, labels: Set<ContextLabel> = []) -> FeatureRow {
            FeatureRow(
                cycle: F.cycle(), mainSleep: nil, recovery: F.recovery(scored: scored, calibrating: calibrating, hrv: hrv), labels: labels
            )
        }
        let rows = [row(), row(), row(labels: [.travel]), row(labels: [.exogenous]), row(labels: [.weekend, .training]),
                    row(scored: false), row(calibrating: true), row(hrv: 0), row()]
        // 最后 7 行：travel、exogenous 排除；weekend + training 算；未打分、校准、HRV 0 不算；最后一行算。
        #expect(ReportNightCounter.validNightsInWeek(rows: rows) == 2)
        #expect(ReportNightCounter.validNightsInWeek(rows: Array(rows.prefix(2))) == 2)
        let recoveries = [F.recovery(), F.recovery(scored: false), F.recovery(calibrating: true), F.recovery(hrv: 0), F.recovery(hrv: nil)]
        #expect(ReportNightCounter.validHRVNights(recoveries: recoveries) == 1)
    }

    @Test("夜数（车道 I T38 第二部分）：只有 SDNN 的表的夜（没有 ln rMSSD、有 ln SDNN）算 7 日窗的有效夜与累计有效 HRV 夜；未打分与 SDNN 0 不算")
    func nightCounterSDNN() {
        func row(scored: Bool = true, sdnn: Double?) -> FeatureRow {
            FeatureRow(cycle: F.cycle(), mainSleep: nil, recovery: F.recovery(scored: scored, hrv: nil, sdnn: sdnn), labels: [])
        }
        #expect(ReportNightCounter.validNightsInWeek(rows: [row(sdnn: 45), row(sdnn: 0), row(scored: false, sdnn: 45), row(sdnn: 50)]) == 2)
        let recoveries = [F.recovery(hrv: nil, sdnn: 45), F.recovery(hrv: nil, sdnn: 0), F.recovery(scored: false, hrv: nil, sdnn: 45)]
        #expect(ReportNightCounter.validHRVNights(recoveries: recoveries) == 1)
    }
}

/// 测试用的确定性伪随机（SplitMix64）。
struct SplitMix {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
