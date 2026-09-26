import Foundation
import TestSupport
import Testing
import VitalsCore
@testable import Insights

/// 图表序列的规模（Task 23「400 天窗的构建在 release 下 < 200 ms」）：完整版（`.slowGate`）是 400 天窗加前导的全部 16 个指标，每条计时；
/// 缩小版 90 天只核对构建成立。debug 构建不优化 Insights，完整版的门槛按构建方式取：优化构建 200 ms，debug 放宽到 2 s（仍能挡住平方级退化）。
@Suite("图表序列的规模")
struct MetricSeriesPerformanceTests {

    typealias F = SeriesFixtures

    static func inputs(days: Int) -> SeriesInputs {
        let total = days + SeriesInputs.leadInDays
        return F.inputs(
            nights: F.nights(total) { i, spec in
                spec.hrv = 60 * exp(0.15 * sin(Double(i) / 4))
                spec.rhr = 52 + Double(i % 5) * 0.4
                spec.rr = 14 + Double(i % 3) * 0.2
                spec.skin = 33.4 + Double(i % 4) * 0.05
                spec.spo2 = 95 + Double(i % 3) * 0.5
                spec.bedtimeHour = 23 + Double(i % 3) * 0.25
                spec.levelInterval = [.lnRMSSD: 4.0...4.2, .sleepRHR: 51...53]
            },
            appleDays: (0..<total).map { F.appleDay($0, steps: 7_000 + Double($0 % 7) * 300, zeroStep: 60 + Double($0 % 4)) },
            vo2: stride(from: 0, to: total, by: 5).map { SeriesInputs.Sample(day: F.day($0), value: 42 + Double($0 % 3) * 0.3) },
            recovery: stride(from: 0, to: total, by: 3).map { SeriesInputs.Sample(day: F.day($0), value: 25) },
            sri: stride(from: 0, to: total, by: 7).map { SeriesInputs.Weekly(day: F.day($0), value: 80 + Double($0 % 5)) },
            bodyAge: stride(from: 0, to: total, by: 7).map { SeriesInputs.Weekly(day: F.day($0), value: -2, interval: -4...0) },
            whoopChanges: [F.day(total - 200)]
        )
    }

    static func build(days: Int) -> [(MetricID, Duration, MetricSeries)] {
        let inputs = inputs(days: days)
        let lead = SeriesInputs.leadInDays
        let range = F.range(lead, lead + days - 1)
        let clock = ContinuousClock()
        return MetricID.allCases.map { metric in
            var series: MetricSeries?
            let elapsed = clock.measure { series = MetricSeriesBuilder.series(metric, inputs: inputs, days: range) }
            return (metric, elapsed, series ?? MetricSeriesBuilder.series(metric, inputs: inputs, days: range))
        }
    }

    @Test("缩小版：90 天窗全部 16 个指标都建得出、每条 90 个点")
    func quick() {
        for (metric, _, series) in Self.build(days: 90) {
            #expect(series.points.count == 90, "\(metric)")
        }
    }

    @Test("400 天窗的构建在 release 下 < 200 ms（每个指标一条；debug 构建 2 s）", .slowGate)
    func full() {
        #if DEBUG
        let budget = Duration.seconds(2)
        #else
        let budget = Duration.milliseconds(200)
        #endif
        for (metric, elapsed, series) in Self.build(days: 400) {
            #expect(series.points.count == 400, "\(metric)")
            #expect(elapsed < budget, "\(metric)：\(elapsed)")
        }
    }
}
