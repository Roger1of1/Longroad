import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// 给医生 / 教练 / 自己的导出结构与 CSV（Task 24）。
@Suite("WellnessExportBuilder：按受众裁剪、月摘要、趋势区间、片段、CSV、免责句")
struct WellnessExportTests {

    typealias F = SeriesFixtures

    /// 第 0–69 天（2026-01-01 起：1 月 31 天、2 月 28 天、3 月 11 天），HRV 在 1 月是 50…80 的循环。
    static func inputs(
        audience: ExportAudience, optedOut: Bool = false, pauses: [ClosedRange<LocalDay>] = [], trends: [TrendStatement] = []
    ) -> WellnessExportInputs {
        let nights = F.nights(70) { i, spec in
            spec.hrv = 50 + Double(i % 31)
            if (40...42).contains(i) { spec.labels = [.travel] }
            if i == 50 { spec.hrv = nil; spec.rhr = nil }
        }
        let series = SeriesInputs(
            nights: nights, appleDays: (0..<70).map { F.appleDay($0) }, vo2Samples: [SeriesInputs.Sample(day: F.day(10), value: 44)],
            sleepRegularity: [SeriesInputs.Weekly(day: F.day(6), value: 82)],
            bodyAge: [SeriesInputs.Weekly(day: F.day(6), value: -2, interval: -4...0)], vo2SampleSD: 1.2,
            userTagged: [F.day(20)...F.day(22)], reproductivePauses: pauses
        )
        return WellnessExportInputs(
            generatedAt: Date(timeIntervalSince1970: 1_800_000_000), days: F.range(0, 69), audience: audience, series: series,
            trends: trends, loadAlertDays: [F.day(21), F.day(21), F.day(60)], bodyAgeOptedOut: optedOut
        )
    }

    @Test("医生受众不含身体年龄（也不含微生命与行为关联：结构里本来就没有）；用户关闭身体年龄时哪个受众都不含")
    func doctorExcludesBodyAge() {
        let doctor = WellnessExportBuilder.build(Self.inputs(audience: .doctor))
        #expect(doctor.excludesBodyAge && doctor.monthly[.bodyAge] == nil && doctor.coverage[.bodyAge] == nil)
        #expect(doctor.methodNotes.contains("export.note.bodyAgeExcluded"))
        #expect(!WellnessExportBuilder.csvMetrics(Self.inputs(audience: .doctor)).contains(.bodyAge))
        let personal = WellnessExportBuilder.build(Self.inputs(audience: .personal))
        #expect(!personal.excludesBodyAge && personal.monthly[.bodyAge]?.first?.median == -2)
        for audience in ExportAudience.allCases {
            let optedOut = Self.inputs(audience: audience, optedOut: true)
            #expect(WellnessExportBuilder.build(optedOut).excludesBodyAge && WellnessExportBuilder.build(optedOut).monthly[.bodyAge] == nil)
            #expect(!ExportCSV.text(rows: WellnessExportBuilder.csvRows(optedOut), metrics: WellnessExportBuilder.csvMetrics(optedOut))
                .contains("bodyAge"))
        }
        // 编码里也没有微生命、Recovery / Strain 分这类字段。
        let json = String(decoding: (try? CanonicalJSON.encode(doctor)) ?? Data(), as: UTF8.self).lowercased()
        #expect(!json.contains("microli") && !json.contains("\"recovery") && !json.contains("\"strain"))
    }

    @Test("教练受众不含生殖区间（周期建模暂停的说明不给教练，给医生与自己）")
    func coachExcludesReproductive() {
        let pauses = [F.day(30)...F.day(45)]
        #expect(!WellnessExportBuilder.build(Self.inputs(audience: .coach, pauses: pauses)).methodNotes.contains("export.note.cyclePaused"))
        #expect(WellnessExportBuilder.build(Self.inputs(audience: .doctor, pauses: pauses)).methodNotes.contains("export.note.cyclePaused"))
        #expect(WellnessExportBuilder.build(Self.inputs(audience: .personal, pauses: pauses)).methodNotes.contains("export.note.cyclePaused"))
        #expect(!WellnessExportBuilder.build(Self.inputs(audience: .personal)).methodNotes.contains("export.note.cyclePaused"))
        // 教练有身体年龄以外的全部指标（含步数、HRV），不含生殖区间以外的限制。
        let coach = WellnessExportBuilder.build(Self.inputs(audience: .coach))
        #expect(Set(coach.monthly.keys) == Set(MetricID.allCases))
    }

    @Test("月摘要：每个日历月一行，中位与四分位（第 7 型）、有值的天数、来源设备；缺的天不算、不填")
    func monthlyQuartiles() {
        let export = WellnessExportBuilder.build(Self.inputs(audience: .personal))
        let hrv = export.monthly[.hrv] ?? []
        #expect(hrv.map(\.month) == [1, 2, 3] && hrv.allSatisfy { $0.year == 2026 })
        // 1 月：50…80 各一次（31 天）→ 中位 65、Q1 57.5、Q3 72.5。
        #expect(abs((hrv[0].median ?? 0) - 65) < 1e-9 && abs((hrv[0].lowerQuartile ?? 0) - 57.5) < 1e-9)
        #expect(abs((hrv[0].upperQuartile ?? 0) - 72.5) < 1e-9)
        #expect(hrv[0].validDays == 31 && hrv[0].sources == [.whoop])
        // 2 月第 50 天（2 月 20 日）没有读数：28 − 1 = 27 天。
        #expect(hrv[1].validDays == 27)
        #expect(export.monthly[.cardioFitness]?.first?.validDays == 1 && export.monthly[.cardioFitness]?[1].sources == [])
        #expect(abs((export.coverage[.hrv] ?? 0) - 69.0 / 70) < 1e-12)
        // 入睡是环形量：全在 23:00 → 中位 1380。
        #expect(export.monthly[.bedtime]?.first?.median == 1_380)
    }

    @Test("入睡的月四分位跨午夜：绕环形均值展开，中位归回 [0, 1440)，四分位同偏移（可越出）")
    func circularQuartiles() {
        let (median, lower, upper) = WellnessExportBuilder.quartiles([1_410, 1_420, 1_430, 10, 20, 30, 40], circular: true)
        #expect(median == 10)
        #expect(abs((lower ?? 0) - (-15)) < 1e-9 && abs((upper ?? 0) - 25) < 1e-9)
    }

    @Test("趋势带 90% 区间：夜间 HRV 的 ln 差与区间两端换成百分比，睡眠 RHR 原样；方向按符号")
    func trendInterval() {
        let hrv = TrendStatement.longTerm(LongTermFinding(
            key: .lnRMSSD, cumulativeChange: -0.1, credibleInterval: -0.16 ... -0.04, isImprovement: false, exceedsMDC: true,
            exceedsMCID: true, evaluatedAtDay: 60
        ))
        #expect(hrv?.metric == .hrv && hrv?.unit == .percent && hrv?.direction == .lower && hrv?.weeks == 8 && hrv?.kind == .longTerm)
        #expect(abs((hrv?.change ?? 0) - (exp(-0.1) - 1) * 100) < 1e-12)
        #expect(abs((hrv?.interval90.lowerBound ?? 0) - (exp(-0.16) - 1) * 100) < 1e-12)
        #expect(abs((hrv?.interval90.upperBound ?? 0) - (exp(-0.04) - 1) * 100) < 1e-12)
        let rhr = TrendStatement.longTerm(LongTermFinding(
            key: .sleepRHR, cumulativeChange: 3, credibleInterval: 2...4, isImprovement: false, exceedsMDC: true, exceedsMCID: true,
            evaluatedAtDay: 60
        ))
        #expect(rhr?.interval90 == 2...4 && rhr?.unit == .beatsPerMinute && rhr?.direction == .higher)
        let export = WellnessExportBuilder.build(Self.inputs(audience: .doctor, trends: [hrv, rhr].compactMap { $0 }))
        #expect(export.trends.count == 2 && export.methodNotes.contains("export.note.trends"))
        #expect(ReportRenderer.exportNote("export.note.trends", language: .en)
            == "Trends are 8-week changes with a 90% interval, listed only when they pass a meaningful size")
    }

    @Test("片段：负荷信号提醒（次数与天数）、身体不适标签、跨时区出行；没发生的类不列")
    func episodes() {
        let export = WellnessExportBuilder.build(Self.inputs(audience: .personal))
        #expect(export.episodes == [
            EpisodeSummary(kind: .loadAlert, count: 3, days: 2),
            EpisodeSummary(kind: .feelingUnwell, count: 1, days: 3),
            EpisodeSummary(kind: .travel, count: 1, days: 3),
        ])
        #expect(ReportRenderer.exportEpisode(export.episodes[2], language: .zhHans) == "跨时区出行：1 次，共 3 晚")
    }

    @Test("CSV：每日一行、缺失为空、列顺序 = MetricID 顺序（只含这份导出的指标）；日期 YYYY-MM-DD；与区域设置无关")
    func csv() {
        let inputs = Self.inputs(audience: .doctor)
        let rows = WellnessExportBuilder.csvRows(inputs)
        #expect(rows.count == 70 && rows.first?.day == F.day(0))
        #expect(rows[50].values[.hrv] == .some(nil) && rows[50].values[.sleepingHeartRate] == .some(nil))
        let text = ExportCSV.text(rows: rows, metrics: WellnessExportBuilder.csvMetrics(inputs))
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        let header = MetricID.allCases.filter { $0 != .bodyAge }.map(\.rawValue)
        #expect(lines.first == Substring((["date"] + header).joined(separator: ",")))
        #expect(lines.count == 72 && lines.last == "")
        let day50 = lines[51].split(separator: ",", omittingEmptySubsequences: false)
        #expect(day50[0] == "2026-02-20" && day50[1] == "" && day50[2] == "")
        #expect(lines[1].split(separator: ",", omittingEmptySubsequences: false)[1] == "50", "ln 往返的 49.99999999999999 写成 50")
        #expect(ExportCSV.number(7.5) == "7.5" && ExportCSV.number(1_380) == "1380" && ExportCSV.number(-0.00001) == "0")
        #expect(ExportCSV.number(1.23456) == "1.2346")
        #expect(ExportCSV.text(rows: rows, metrics: [.steps, .hrv]).hasPrefix("date,hrv,steps\n"))
    }

    @Test("免责句存在、排在方法说明第一，且是全部文案里唯一含「医疗 / medical」字样的一句")
    func disclaimer() {
        for audience in ExportAudience.allCases {
            #expect(WellnessExportBuilder.build(Self.inputs(audience: audience)).methodNotes.first == ReportCopy.exportDisclaimerKey)
        }
        let medical = ReportRenderer.catalog().filter { entry in
            !CopyRules.forbiddenHits(in: entry.copy.en, language: .en, lists: [.wellness]).isEmpty
                || !CopyRules.forbiddenHits(in: entry.copy.zhHans, language: .zhHans, lists: [.wellness]).isEmpty
        }
        #expect(medical.map(\.key) == [ReportCopy.exportDisclaimerKey])
        #expect(ReportCopy.exportDisclaimer.en.contains("medical") && ReportCopy.exportDisclaimer.zhHans.contains("医疗"))
    }

    @Test("确定性与编码：同一输入两次构建逐位相同（CanonicalJSON 字节）；往返相等；说明文字两种语言、不留占位符")
    func determinism() throws {
        let inputs = Self.inputs(audience: .coach)
        let first = WellnessExportBuilder.build(inputs)
        #expect(try CanonicalJSON.encode(first) == CanonicalJSON.encode(WellnessExportBuilder.build(inputs)))
        #expect(try CanonicalJSON.decode(WellnessExport.self, from: CanonicalJSON.encode(first)) == first)
        for language in CopyLanguage.allCases {
            let lines = ReportRenderer.lines(for: first, language: language)
            #expect(lines.count == 1 + first.methodNotes.count + first.episodes.count)
            #expect(lines.allSatisfy { !$0.contains("{") })
        }
    }
}
