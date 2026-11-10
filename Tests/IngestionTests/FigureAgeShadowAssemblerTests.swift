import Foundation
import Insights
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// The settlement's figure-age shadow from engine outputs (`FigureAgeShadowAssembler`, pure, so it runs on Linux): today's output
/// with the stored outputs of the days before it, keyed by day index; later days and days past the look-back are not read; no level,
/// no record. The store side is `FigureAgeShadowLogTests` (Mac).
@Suite("Figure age shadow from engine outputs: today plus the days before it, by day index")
struct FigureAgeShadowAssemblerTests {

    static let day = LocalDay(year: 2026, month: 11, day: 10)
    static let recordedAt = Date(timeIntervalSince1970: 1_794_300_000)

    /// An engine output with the readings the rule reads; nil leaves one out.
    static func output(
        _ dayIndex: Int, rhrZ: Double? = nil, hrvZ: Double? = nil, sleepZ: Double? = nil, stepsZ: Double? = nil,
        labels: Set<ContextLabel> = [], yellow: Bool = false, red: Bool = false
    ) -> DailyEngineOutput {
        func feature(_ innovation: Double?) -> FeatureDailyOutput? {
            innovation.map {
                FeatureDailyOutput(level: 0, levelInterval: 0...0, deviationFromLevel: nil, standardizedInnovation: $0, logPredictiveDensity: nil)
            }
        }
        var features: [FeatureKey: FeatureDailyOutput] = [:]
        features[.totalSleepTime] = feature(sleepZ)
        features[.steps] = feature(stepsZ)
        var baseline: [AcuteChannel: Double] = [:]
        baseline[.sleepRHR] = rhrZ
        baseline[.lnRMSSD] = hrvZ
        return DailyEngineOutput(
            cycleID: CycleID("c\(dayIndex)"), dayIndex: dayIndex,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: true),
            labels: labels, features: features, baselineZ: baseline, acute: .none, acuteIsYellow: yellow, cusumStatistic: 0,
            cusumIsRed: red, band: .within, longTermFindings: [], behaviorFindings: [], degradations: []
        )
    }

    /// 40 ordinary days 100…139 with a spread of heart readings, the history today is ranked in.
    static let history: [DailyEngineOutput] = (100..<140).map { output($0, rhrZ: Double(($0 * 7) % 13 - 6) / 4) }

    @Test("Today ranked among the days before it: a calm night is a child's day, and the record says so")
    func rankedAmongTheDaysBefore() throws {
        let today = Self.output(140, rhrZ: -2, stepsZ: 1)
        let shadow = try #require(FigureAgeShadowAssembler.shadow(
            output: today, earlier: Array(Self.history.reversed()), day: Self.day, recordedAt: Self.recordedAt, settlementKind: .final
        ))
        #expect(shadow.level == .child && shadow.basis == .history && shadow.reason == .nightHeart)
        #expect(shadow.cycleID == CycleID("c140") && shadow.dayIndex == 140 && shadow.day == Self.day)
        #expect(shadow.recordedAt == Self.recordedAt && shadow.settlementKind == .final)
        #expect(shadow.engineVersion == ModelEngine.version && shadow.rulesVersion == DailyFigureAge.version)
        #expect(shadow.historyDays == 40 && shadow.percentile == 1)
        // Yesterday's steps come from the day before's output (none there), so movement is absent.
        #expect(shadow.movement == nil)
        // The same as the rule over the nights in day order.
        let nights = (Self.history + [today]).map(DailyFigureAge.Night.init(output:))
        #expect(DailyFigureAge.today(DailyFigureAge.mornings(nights))?.level == shadow.level)
    }

    @Test("Later days are never read (a backfill settles a later cycle first); days past the look-back are dropped")
    func onlyTheDaysBefore() throws {
        let today = Self.output(140, rhrZ: 0)
        let later = (141..<200).map { Self.output($0, rhrZ: 3) }
        let mornings = FigureAgeShadowAssembler.mornings(output: today, earlier: Self.history + later)
        #expect(mornings.map(\.day) == Array(100...140))
        let old = (0..<22).map { Self.output($0, rhrZ: 3) }
        let farDay = 100 + DailyFigureAge.lookbackDays
        let far = FigureAgeShadowAssembler.mornings(output: Self.output(farDay, rhrZ: 0), earlier: old + Self.history)
        #expect(far.map(\.day) == Array(100..<140) + [farDay])
        // With fewer than 21 days before today the fixed cut decides.
        let early = try #require(FigureAgeShadowAssembler.shadow(
            output: Self.output(5, rhrZ: 1), earlier: [], day: Self.day, recordedAt: Self.recordedAt, settlementKind: .provisional
        ))
        #expect(early.basis == .fallback && early.level == .old && early.historyDays == 0 && early.settlementKind == .provisional)
    }

    @Test("Two outputs on one day index: the cycle that sorts first counts, so the result never depends on the store's order")
    func duplicateDayIndex() {
        let a = Self.output(139, rhrZ: -1, stepsZ: -2)
        let b = DailyEngineOutput(
            cycleID: CycleID("b139"), dayIndex: 139, activeLayers: a.activeLayers, labels: [], features: [:], baselineZ: [.sleepRHR: 2],
            acute: .none, acuteIsYellow: false, cusumStatistic: 0, cusumIsRed: false, band: .within, longTermFindings: [],
            behaviorFindings: [], degradations: []
        )
        let today = Self.output(140, rhrZ: 0)
        let one = FigureAgeShadowAssembler.mornings(output: today, earlier: [a, b])
        let other = FigureAgeShadowAssembler.mornings(output: today, earlier: [b, a])
        #expect(one == other)
        #expect(one.first?.inputs.rhrZ == 2, "b139 sorts before c139")
    }

    @Test("No level, no record; an override day is recorded without a score")
    func noLevelNoRecord() throws {
        #expect(FigureAgeShadowAssembler.shadow(
            output: Self.output(140, stepsZ: 2), earlier: Self.history, day: Self.day, recordedAt: Self.recordedAt, settlementKind: .final
        ) == nil)
        let travel = try #require(FigureAgeShadowAssembler.shadow(
            output: Self.output(140, labels: [.travel]), earlier: Self.history, day: Self.day, recordedAt: Self.recordedAt,
            settlementKind: .final
        ))
        #expect(travel.level == .middle && travel.basis == .override && travel.reason == .travel && travel.score == nil)
        // A red night five days ago still makes today old.
        let red = Self.history.map { $0.dayIndex == 135 ? Self.output(135, rhrZ: 1, red: true) : $0 }
        let strain = try #require(FigureAgeShadowAssembler.shadow(
            output: Self.output(140, rhrZ: -2), earlier: red, day: Self.day, recordedAt: Self.recordedAt, settlementKind: .final
        ))
        #expect(strain.level == .old && strain.reason == .strain && strain.score != nil)
    }
}
