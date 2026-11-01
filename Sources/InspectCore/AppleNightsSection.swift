import Foundation
import Ingestion
import Insights
import VitalsCore

/// 第 13 节「Apple 夜间来源」（车道 I 计划 `2026-09-26-phase7-lane-i-apple-only.md` 第 2 节表「`lr-inspect` 新节」；实机第 36–42 项要读的量）：
/// 只戴 Apple Watch 时库里的 Apple 夜（`appleNight` 原始观测）——首尾夜之间有主睡眠的夜占比、每夜各通道有没有值、HRV 样本数的分布
///（R-P7-I25：RMSSD 样本 < 3 的夜报告 HRV 质量降低）、心率桶数、起床后已同步的比例（R-P7-I15 的 PENDING）、手表型号与自动检测的换表（R-P7-I16）。
/// 计划表里的「有限历史的起点」（iOS 27，裁定 R-P7-I17）读最近一条 `apple.limitedHistory` 降级事件（回填每次查到的界变了就落一条），
/// 不管有没有 Apple 夜都写（WHOOP 档案的日聚合同样受它限制）。
/// 只列夜数、比例与样本数，不列任何生理数值。
/// Since 1 November 2026 one more line counts HK-4's night quality (`AppleNightQuality`): the heart-rate coverage of the main
/// sleep, the nights DQ-1's draft gate would fail and the watchOS versions.
enum AppleNightsSection {

    static let title = "## 13. Apple 夜间来源"

    /// 一段 Apple 夜的摘要（纯值，测试直接构造输入）。
    struct Summary: Equatable {
        let nights: Int
        let firstNight: String?
        let lastNight: String?
        /// 首尾夜锚点日之间（含两端）的天数；没有夜为 0。有 Apple 夜的天 / 这个数 = 戴表睡觉且认出主睡眠的夜占比。
        let spanDays: Int
        let syncedAfterWake: Int
        let withSleepRHR: Int
        let withRMSSD: Int
        let withSDNN: Int
        let withRespiratoryRate: Int
        let withWristTemperature: Int
        let withSpO2: Int
        /// 有 RMSSD 的夜里样本数 < `InsightsConstants.Coverage.minimumAppleHRVSamples`（3）的夜。
        let rmssdBelowMinimum: Int
        /// RMSSD 样本数（有 RMSSD 的夜）的中位与最小；没有为 nil。
        let rmssdSamplesMedian: Double?
        let rmssdSamplesMinimum: Int?
        /// 主睡眠内心率桶数的中位（睡眠 RHR 要 ≥ 12 个桶）。
        let heartBucketsMedian: Double?
        /// 手表型号 → 夜数（型号不是健康数据）。
        let productTypes: [String: Int]
        let deviceChanges: Int
        /// Nights with a quality record (HK-4, 1 November 2026; a night stored before it gets one only when it is read again).
        var withQuality = 0
        /// The median share of the main sleep with Watch heart rate (`AppleNightQuality.HeartRateCoverage.whole`), over the
        /// nights that have one; nil when none has.
        var heartRateCoverageMedian: Double?
        /// Nights that DQ-1's draft gate would fail: coverage under `draftCoverageGate`, or a half without heart rate.
        var belowDraftCoverageGate = 0
        /// watchOS major version → nights (a version is not health data).
        var watchOSMajors: [Int: Int] = [:]
    }

    /// DQ-1's draft coverage threshold (research report of 1 November 2026: at least half of the main sleep, with heart rate
    /// in both halves). A judgment to preregister, not adopted: the section only counts the nights it would fail.
    static let draftCoverageGate = 0.5

    /// RMSSD 样本数的门槛 = 报告判「HRV 质量降低」的同一个常量（R-P7-I25），不另写一个数。
    static let minimumRMSSDSamples = InsightsConstants.Coverage.minimumAppleHRVSamples

    static func summary(_ nights: [AppleNightRecord], minimumRMSSDSamples: Int = minimumRMSSDSamples) -> Summary {
        let ordered = nights.sorted { ($0.main.start, $0.cycleID.rawValue) < ($1.main.start, $1.cycleID.rawValue) }
        let rmssdCounts = ordered.filter { $0.hrvRMSSD != nil }.map(\.rmssdSampleCount)
        var products: [String: Int] = [:]
        var majors: [Int: Int] = [:]
        for night in ordered {
            if let type = night.watchProductType { products[type, default: 0] += 1 }
            if let major = night.quality?.watchOSMajorVersion { majors[major, default: 0] += 1 }
        }
        let coverages = ordered.compactMap { $0.quality?.heartRateCoverage }
        var summary = Summary(
            nights: ordered.count,
            firstNight: ordered.first.map { anchor($0) },
            lastNight: ordered.last.map { anchor($0) },
            spanDays: spanDays(Set(ordered.map(anchor))),
            syncedAfterWake: ordered.filter(\.isSyncedAfterWake).count,
            withSleepRHR: ordered.filter { $0.sleepRHR != nil }.count,
            withRMSSD: rmssdCounts.count,
            withSDNN: ordered.filter { $0.hrvSDNN != nil }.count,
            withRespiratoryRate: ordered.filter { $0.respiratoryRate != nil }.count,
            withWristTemperature: ordered.filter { $0.wristTemperatureCelsius != nil }.count,
            withSpO2: ordered.filter { $0.spo2Percentage != nil }.count,
            rmssdBelowMinimum: rmssdCounts.filter { $0 < minimumRMSSDSamples }.count,
            rmssdSamplesMedian: DeterministicStats.median(rmssdCounts.map(Double.init)),
            rmssdSamplesMinimum: rmssdCounts.min(),
            heartBucketsMedian: DeterministicStats.median(ordered.map { Double($0.heartBucketCount) }),
            productTypes: products,
            deviceChanges: AppleNightAssembler.assemble(ordered).deviceChanges.count
        )
        summary.withQuality = ordered.filter { $0.quality != nil }.count
        summary.heartRateCoverageMedian = DeterministicStats.median(coverages.map(\.whole))
        summary.belowDraftCoverageGate = coverages.filter {
            $0.whole < draftCoverageGate || $0.firstHalf == 0 || $0.secondHalf == 0
        }.count
        summary.watchOSMajors = majors
        return summary
    }

    /// 夜锚点日（周期号 `aw-<夜锚点日>` 的后半）。
    private static func anchor(_ night: AppleNightRecord) -> String {
        String(night.cycleID.rawValue.dropFirst(AppleNightRecord.cycleIDPrefix.count))
    }

    /// 最早到最晚锚点日（`yyyy-MM-dd`）之间的天数，含两端；按儒略日数算，不读时区。
    private static func spanDays(_ anchors: Set<String>) -> Int {
        let days = anchors.compactMap(dayNumber)
        guard let first = days.min(), let last = days.max() else { return 0 }
        return last - first + 1
    }

    /// `yyyy-MM-dd` → 儒略日数（公历；Fliegel–Van Flandern）。
    private static func dayNumber(_ anchor: String) -> Int? {
        let parts = anchor.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        let (y, m, d) = (parts[0], parts[1], parts[2])
        let a = (m - 14) / 12
        return (1461 * (y + 4800 + a)) / 4 + (367 * (m - 2 - 12 * a)) / 12 - (3 * ((y + 4900 + a) / 100)) / 4 + d - 32075
    }

    static func render(_ analysis: InspectAnalysis) -> String {
        var text = render(summary(analysis.dataset.appleNights))
        let switches = analysis.dataset.nightSourceTimeline.switches.count
        if switches > 0 {
            // 上面数的是库里全部 Apple 夜（原始观测），含换来源之前那段不算数的夜。
            text += "\n- 换过夜间来源 \(switches) 次（时刻见报告头）：上面数的是库里全部 Apple 夜，含 WHOOP 段里不进引擎的那些。"
        }
        return text + "\n" + limitedHistoryLine(analysis.dataset.degradedEvents)
    }

    /// 有限历史（iOS 27，裁定 R-P7-I17；实机第 41 项）：最近一条 `apple.limitedHistory` 降级事件定当前状态——reason 是界（ISO 8601），
    /// 或 `SettlementDegradation.limitedHistoryLiftedReason`（已放开）。没有这种事件 = 一直是完整历史（或系统、工具链早于 27，查不到界）。
    /// 日期只写到日（UTC）。
    static func limitedHistoryLine(_ events: [InspectDataset.DegradedEvent]) -> String {
        let history = events.filter { $0.key == SettlementDegradation.limitedHistory }.sorted { $0.recordedAt < $1.recordedAt }
        guard let latest = history.last else {
            return "- 有限历史：没有记录（一直是完整历史；iOS 27 / Xcode 27 之前查不到界）。"
        }
        let recorded = InspectFormat.date(latest.recordedAt, offset: 0)
        let changes = history.count > 1 ? "，之前变过 \(history.count - 1) 次" : ""
        if latest.reason == SettlementDegradation.limitedHistoryLiftedReason {
            return "- 有限历史：已放开，\(recorded) 起是完整历史\(changes)（回填补读一次界之前跳过的）。"
        }
        guard let since = try? Date.ISO8601FormatStyle().parse(latest.reason) else {
            return "- 有限历史：最近一条 `\(SettlementDegradation.limitedHistory)`（\(recorded)）的界解不开。"
        }
        return "- 有限历史：只授权了 \(InspectFormat.date(since, offset: 0)) 起的健康历史（\(recorded) 查到\(changes)）；"
            + "回填起点 = max(90 天前, 界)，界之前的日聚合与夜不读（实机第 41 项按它核）。"
    }

    static func render(_ summary: Summary) -> String {
        var lines = [title, ""]
        guard summary.nights > 0 else {
            lines.append("库里没有 Apple 夜（WHOOP 档案，或只戴 Apple Watch 还没结算过）。")
            return lines.joined(separator: "\n")
        }
        let total = Double(summary.nights)
        func share(_ count: Int) -> String { "\(count)（\(InspectFormat.percent(Double(count) / total))）" }
        lines.append("Apple 夜 \(summary.nights) 夜（夜锚点日 \(summary.firstNight ?? "—") … \(summary.lastNight ?? "—")，跨 \(summary.spanDays) 天，"
            + "有主睡眠的夜占 \(InspectFormat.percent(Double(summary.nights) / Double(max(summary.spanDays, 1))))）；起床后已同步（不再 PENDING）\(share(summary.syncedAfterWake))。")
        lines.append("")
        var table = MarkdownTable(["通道", "有值的夜（占比）"])
        table.append(["睡眠 RHR（心率桶 ≥ 12）", share(summary.withSleepRHR)])
        table.append(["HRV：RMSSD", share(summary.withRMSSD)])
        table.append(["HRV：SDNN（只进 SWC 带）", share(summary.withSDNN)])
        table.append(["呼吸率", share(summary.withRespiratoryRate)])
        table.append(["腕温", share(summary.withWristTemperature)])
        table.append(["SpO₂", share(summary.withSpO2)])
        lines.append(table.render())
        lines.append("")
        let samples = summary.rmssdSamplesMedian.map { InspectFormat.number($0, 1) } ?? "—"
        let minimum = summary.rmssdSamplesMinimum.map(String.init) ?? "—"
        lines.append("- RMSSD 样本数（有 RMSSD 的夜）：中位 \(samples)、最少 \(minimum)；< \(minimumRMSSDSamples) 个的夜 \(summary.rmssdBelowMinimum)"
            + "（报告的 HRV 质量降低，R-P7-I25；实机第 36 项要每夜 ≥ 3 条）。")
        lines.append("- 主睡眠内心率桶数中位：\(summary.heartBucketsMedian.map { InspectFormat.number($0, 0) } ?? "—")（睡眠 RHR 要 ≥ 12 个桶）。")
        let products = summary.productTypes.keys.sorted().map { "\($0) \(summary.productTypes[$0] ?? 0) 夜" }
        lines.append("- 手表型号：\(products.isEmpty ? "—" : products.joined(separator: "、"))；自动检测的换表 \(summary.deviceChanges) 次（R-P7-I16）。")
        lines.append(qualityLine(summary))
        return lines.joined(separator: "\n")
    }

    /// HK-4's night quality, recorded only (no engine reads it): how many nights carry it, the median heart-rate coverage,
    /// the nights DQ-1's draft gate would fail and the watchOS major versions.
    static func qualityLine(_ summary: Summary) -> String {
        guard summary.withQuality > 0 else {
            return "- Night quality (HK-4, recorded only): no stored night carries it yet (a night stored before HK-4 gets it when read again)."
        }
        let median = summary.heartRateCoverageMedian.map(InspectFormat.percent) ?? "—"
        let majors = summary.watchOSMajors.keys.sorted().map { "watchOS \($0) on \(summary.watchOSMajors[$0] ?? 0)" }
        return "- Night quality (HK-4, recorded only): \(summary.withQuality) of \(summary.nights) nights; heart-rate coverage of the main "
            + "sleep, median \(median); under \(InspectFormat.percent(draftCoverageGate)) or a half without heart rate "
            + "\(summary.belowDraftCoverageGate) (DQ-1's draft gate, not applied); "
            + "\(majors.isEmpty ? "watchOS version unknown." : majors.joined(separator: ", ") + " nights.")"
    }
}
