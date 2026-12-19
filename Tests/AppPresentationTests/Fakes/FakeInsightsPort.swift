import AppPresentation
import Foundation
import Ingestion
import Insights
import Observation
import VitalsCore

/// 假数据产品端口（Field Notebook 起首页读数模型读它，例外 E6）：报告、序列、身体年龄周更、一致率可编排；每次调用记下，序列另记要的日子。
/// 关闭身体年龄由组合根在端口里挡（`latestAgeWeekly` 为 nil）；这里不模拟，模型自己也挡一次，测试据「没调」断言。
@Observable @MainActor
final class FakeInsightsPort: InsightsPort {
    var reports: [DailyReport] = []
    var seriesByMetric: [MetricID: MetricSeries] = [:]
    var ageWeekly: AgeWeeklyEvent?
    var agreement: FeelAgreementReport?
    var digests: [Int: WeeklyDigest] = [:]
    var figureAgeRecords: [FigureAgeShadow] = []
    /// Records the backfill would add when asked (`figureAgeRecords(backfilling: true)` appends them once).
    var backfillRecords: [FigureAgeShadow] = []
    private(set) var calls: [String] = []
    private(set) var seriesRequests: [(metric: MetricID, days: ClosedRange<LocalDay>)] = []
    /// Run inside each `series` call, before it returns (a test locks the entitlement in the middle of a load with it).
    @ObservationIgnored var onSeries: ((MetricID) -> Void)?

    func report(for cycleID: CycleID) async -> DailyReport? {
        calls.append("report")
        return reports.last { $0.cycleID == cycleID }
    }

    func reports(days: ClosedRange<LocalDay>) async -> [DailyReport] {
        calls.append("reports")
        return reports.filter { days.contains($0.day) }.sorted { $0.day < $1.day }
    }

    func series(_ metric: MetricID, days: ClosedRange<LocalDay>) async -> MetricSeries? {
        calls.append("series(\(metric.rawValue))")
        seriesRequests.append((metric, days))
        onSeries?(metric)
        return seriesByMetric[metric]
    }

    func weeklyDigest(weekIndex: Int) async -> WeeklyDigest? {
        calls.append("weeklyDigest")
        return digests[weekIndex]
    }

    func behaviorAssociations(weekIndex: Int) async -> BehaviorAssociationRun? {
        calls.append("behaviorAssociations")
        return nil
    }

    func feelAgreement() async -> FeelAgreementReport? {
        calls.append("feelAgreement")
        return agreement
    }

    func latestAgeWeekly() async -> AgeWeeklyEvent? {
        calls.append("latestAgeWeekly")
        return ageWeekly
    }

    func figureAgeRecords(backfilling: Bool) async -> [FigureAgeShadow] {
        calls.append(backfilling ? "figureAgeRecords(backfilling)" : "figureAgeRecords")
        if backfilling {
            figureAgeRecords += backfillRecords
            backfillRecords = []
        }
        return figureAgeRecords
    }

    func wellnessExport(audience: ExportAudience, days: ClosedRange<LocalDay>) async -> WellnessExport? {
        calls.append("wellnessExport")
        return nil
    }

    func exportWellness(audience: ExportAudience, days: ClosedRange<LocalDay>, passphrase: String) async throws -> URL {
        calls.append("exportWellness")
        throw FakePortError.unscripted
    }
}
