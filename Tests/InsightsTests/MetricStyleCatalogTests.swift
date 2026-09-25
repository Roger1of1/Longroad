import Foundation
import Testing
@testable import Insights

/// 统一样式契约（计划第 4.3 节表，逐项钉住）。
@Suite("MetricStyleCatalog：第 4.3 节表逐项")
struct MetricStyleCatalogTests {

    /// 第 4.3 节表：来源、单位、刻度、节奏、个人带、方向（nil = 不评价）、只看方向。
    static let table: [MetricID: (SourceDevice, MetricUnit, AxisScale, Cadence, BandKind, Bool?, Bool)] = [
        .hrv: (.whoop, .milliseconds, .logarithmic, .nightly, .swc28, true, false),
        .sleepingHeartRate: (.whoop, .beatsPerMinute, .linear, .nightly, .laggedTypicalRange, false, false),
        .respiratoryRate: (.whoop, .breathsPerMinute, .linear, .nightly, .laggedTypicalRange, nil, false),
        .skinTemperature: (.whoop, .degreesCelsiusDelta, .linear, .nightly, .laggedTypicalRange, nil, false),
        .bloodOxygen: (.whoop, .percent, .linear, .nightly, .laggedTypicalRange, nil, false),
        .sleepDuration: (.whoop, .hours, .linear, .nightly, .personalNeed, nil, false),
        .sleepRegularity: (.whoop, .sriPoints, .linear, .weekly, .rollingMedian8Weeks, true, false),
        .bedtime: (.whoop, .minuteOfDay, .circular24h, .nightly, .circularMedian28, nil, false),
        .steps: (.appleWatch, .steps, .linear, .daily, .rollingMedianIQR28, true, false),
        .activityEquivalents: (.appleWatch, .stepEquivalents, .linear, .daily, .rollingMedianIQR28, true, false),
        .cardioFitness: (.appleWatch, .mlPerKgPerMin, .linear, .sparse, .none, true, true),
        .walkingSpeed: (.iPhone, .metersPerSecond, .linear, .daily, .rollingMedianIQR28, true, false),
        .walkingHeartRate: (.appleWatch, .beatsPerMinute, .linear, .daily, .rollingMedianIQR28, false, false),
        .heartRateRecovery: (.appleWatch, .beatsPerMinute, .linear, .sparse, .none, true, false),
        .daytimeRestingHeartRate: (.appleWatch, .beatsPerMinute, .linear, .daily, .laggedTypicalRange, nil, false),
        .bodyAge: (.derived, .years, .linear, .weekly, .onParBand, nil, false),
    ]

    @Test("样式：每个 MetricID 都有样式、单位与第 4.3 节表一致（参数化）", arguments: MetricID.allCases)
    func styleMatchesTable(metric: MetricID) throws {
        let style = MetricStyleCatalog.style(for: metric)
        let row = try #require(Self.table[metric])
        #expect(style.metric == metric)
        #expect(style.source == row.0 && style.unit == row.1 && style.scale == row.2 && style.cadence == row.3 && style.band == row.4)
        #expect(style.higherIsBetter == row.5 && style.directionOnly == row.6)
        #expect((0...2).contains(style.displayFractionDigits))
    }

    @Test("样式：HRV 为对数刻度（点必给 lnValue），VO2 为只看方向；表有 16 行、与 allCases 同序")
    func hrvLogarithmicAndVO2DirectionOnly() {
        #expect(MetricStyleCatalog.style(for: .hrv).scale == .logarithmic)
        #expect(MetricStyleCatalog.style(for: .cardioFitness).directionOnly)
        #expect(MetricStyleCatalog.all.filter(\.directionOnly).map(\.metric) == [.cardioFitness])
        #expect(MetricStyleCatalog.all.filter { $0.scale == .logarithmic }.map(\.metric) == [.hrv])
        #expect(MetricStyleCatalog.all.map(\.metric) == MetricID.allCases && Self.table.count == MetricID.allCases.count)
        #expect(MetricStyleCatalog.style(for: .bedtime).scale == .circular24h)
    }

    @Test("样式：没有任何 WHOOP 专有分数的 MetricID（Recovery / Strain / 睡眠表现分，R-P7-29）")
    func noWhoopProprietaryScores() {
        let forbidden = ["recovery", "strain", "performance", "score"]
        for metric in MetricID.allCases {
            let name = metric.rawValue.lowercased()
            // 「heartRateRecovery」是一分钟心率恢复（Apple 的生理量），不是 WHOOP 的 Recovery 分。
            let stripped = name.replacingOccurrences(of: "heartraterecovery", with: "")
            #expect(forbidden.allSatisfy { !stripped.contains($0) }, "\(metric)")
        }
        #expect(ContributorSignal.allCases.allSatisfy { !$0.rawValue.lowercased().contains("recovery") && !$0.rawValue.lowercased().contains("strain") })
    }
}
