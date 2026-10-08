import Foundation
import Testing
@testable import AppCore

/// MetricKit 的耗电量（阶段 6 收口）：只认 `MetricKitAdapter` 合进去的那一块（秒与 MB 的数），旧载荷没有就是 nil；数值与 signpost 名字按白名单取。
@Suite("MetricKit 耗电量：解析、旧载荷、报告里的单位")
struct MetricKitEnergyTests {

    private static func summary(_ json: String) -> MetricKitPayloadSummary {
        let payload = StoredMetricKitPayload(kind: .metric, receivedAt: Date(timeIntervalSince1970: 1_790_000_000), json: Data(json.utf8))
        return MetricKitSummarizer.summarize(payload, calendar: Calendar(identifier: .gregorian))
    }

    @Test("旧载荷（没有 longroadEnergy 一块）：energy 为 nil，报告不出耗电表")
    func oldPayloadHasNoEnergy() {
        let summary = Self.summary(#"{"appVersion":"1.0","cpuMetrics":{"cumulativeCPUTime":"52.3 sec"}}"#)
        #expect(summary.energy == nil, "Apple 的带单位字符串不解析")
    }

    @Test("数值只认有限、非负的数：布尔、字符串、负数都不要；signpost 只留名字像标识、次数是整数的")
    func parsingIsStrict() throws {
        let summary = Self.summary(#"""
        {"longroadEnergy":{"cpuSeconds":true,"gpuSeconds":"12 sec","foregroundSeconds":-3,"backgroundSeconds":40,
         "peakMemoryMegabytes":0,"signposts":[{"name":"backfill","count":2.5},{"name":"backfill","count":3,"cpuSeconds":"x"},
         {"name":"1starts.with.digit","count":1},{"count":4},{"name":"healthObserver","count":7,"cpuSeconds":1.5}]}}
        """#)
        let energy = try #require(summary.energy)
        #expect(energy.cpuSeconds == nil && energy.gpuSeconds == nil && energy.foregroundSeconds == nil)
        #expect(energy.backgroundSeconds == 40)
        #expect(energy.peakMemoryMegabytes == 0)
        #expect(energy.logicalWritesMegabytes == nil)
        #expect(energy.signposts == [
            MetricKitEnergy.Signpost(name: "backfill", count: 3, cpuSeconds: nil),
            MetricKitEnergy.Signpost(name: "healthObserver", count: 7, cpuSeconds: 1.5),
        ])
    }

    @Test("报告里的单位：秒、分钟、小时与 MB；没有为「-」")
    func reportUnits() {
        #expect(DiagnosticsReportBuilder.duration(nil) == "-")
        #expect(DiagnosticsReportBuilder.duration(3.24) == "3.2 s")
        #expect(DiagnosticsReportBuilder.duration(95.5) == "96 s")
        #expect(DiagnosticsReportBuilder.duration(1_800) == "30.0 min")
        #expect(DiagnosticsReportBuilder.duration(9_000) == "2.5 h")
        #expect(DiagnosticsReportBuilder.megabytes(nil) == "-")
        #expect(DiagnosticsReportBuilder.megabytes(12.6) == "13 MB")
    }
}
