import Foundation
import Ingestion
import Insights
import Testing
import VitalsCore
@testable import InspectCore

/// 第 13 节「Apple 夜间来源」（车道 I；实机第 36–42 项）：只列夜数、各通道有值的占比、样本数与手表型号，不列生理数值。
///
/// 时间用「距 1970-01-01 00:00 UTC 的小时数」构造；第 k 夜 23:00 + 24k 入睡、睡 8 h（夜锚点日 1970-01-0(k+1)）。
@Suite("核对报告第 13 节：Apple 夜间来源")
struct AppleNightsSectionTests {

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    private static func night(
        _ k: Int, sleepRHR: Double? = 52, buckets: Int = 90, rmssd: Double? = 48, rmssdSamples: Int = 10, sdnn: Double? = 60,
        respiratoryRate: Double? = 14.5, wrist: Double? = 34.2, spo2: Double? = 96, product: String? = "Watch7,1", synced: Bool = true,
        quality: AppleNightQuality? = nil
    ) -> AppleNightRecord {
        let start = 23 + 24 * Double(k)
        let anchor = SleepSessionBuilder.anchorDay(start: h(start), offset: 0)
        let main = SleepSession(
            start: h(start), end: h(start + 8), timezoneOffset: 0, asleepTime: 7.5 * 3600,
            remTime: 5400, deepTime: 3600, awakeTime: 1800, anchorDay: anchor
        )
        return AppleNightRecord(
            cycleID: AppleNightRecord.cycleID(anchorDay: anchor), main: main, naps: [],
            sleepRHR: sleepRHR, heartBucketCount: buckets,
            hrvRMSSD: rmssd, rmssdSampleCount: rmssd == nil ? 0 : rmssdSamples, hrvSDNN: sdnn, sdnnSampleCount: sdnn == nil ? 0 : 4,
            respiratoryRate: respiratoryRate, wristTemperatureCelsius: wrist, spo2Percentage: spo2, watchProductType: product,
            isSyncedAfterWake: synced, fetchedAt: h(start + 9), quality: quality
        )
    }

    /// 四夜：第 1 夜 RMSSD 只有 2 条样本；第 2 夜没有 RMSSD、没有 SpO₂、还没同步完；第 3 夜换了表、心率桶不够（没有睡眠 RHR）。
    /// 输入故意打乱顺序：首尾夜按入睡时刻排。
    private static let fourNights = [
        night(3, sleepRHR: nil, buckets: 8, rmssdSamples: 6, wrist: nil, product: "Watch7,5"),
        night(0),
        night(2, rmssd: nil, spo2: nil, synced: false),
        night(1, rmssdSamples: 2, respiratoryRate: nil),
    ]

    @Test("摘要：夜数与首尾夜、已同步、各通道有值的夜、RMSSD 样本数（中位、最少、低于门槛）、心率桶中位、型号与换表")
    func summaryCounts() {
        let summary = AppleNightsSection.summary(Self.fourNights)
        #expect(summary == AppleNightsSection.Summary(
            nights: 4, firstNight: "1970-01-01", lastNight: "1970-01-04", spanDays: 4, syncedAfterWake: 3,
            withSleepRHR: 3, withRMSSD: 3, withSDNN: 4, withRespiratoryRate: 3, withWristTemperature: 3, withSpO2: 3,
            rmssdBelowMinimum: 1, rmssdSamplesMedian: 6, rmssdSamplesMinimum: 2, heartBucketsMedian: 90,
            productTypes: ["Watch7,1": 3, "Watch7,5": 1], deviceChanges: 1
        ))
        // 门槛与报告判「HRV 质量降低」的是同一个常量。
        #expect(AppleNightsSection.minimumRMSSDSamples == InsightsConstants.Coverage.minimumAppleHRVSamples)
    }

    @Test("渲染：标题、夜数行、通道占比表、样本数与型号行；不出现任何生理数值")
    func rendersCountsOnly() {
        let text = AppleNightsSection.render(AppleNightsSection.summary(Self.fourNights))
        #expect(text.hasPrefix(AppleNightsSection.title + "\n"))
        #expect(text.contains("Apple 夜 4 夜（夜锚点日 1970-01-01 … 1970-01-04，跨 4 天，有主睡眠的夜占 100%）；起床后已同步（不再 PENDING）3（75%）。"))
        #expect(text.contains("| 睡眠 RHR（心率桶 ≥ 12） | 3（75%） |"))
        #expect(text.contains("| HRV：SDNN（只进 SWC 带） | 4（100%） |"))
        #expect(text.contains("| SpO₂ | 3（75%） |"))
        #expect(text.contains("RMSSD 样本数（有 RMSSD 的夜）：中位 6.0、最少 2；< 3 个的夜 1"))
        #expect(text.contains("主睡眠内心率桶数中位：90（"))
        #expect(text.contains("手表型号：Watch7,1 3 夜、Watch7,5 1 夜；自动检测的换表 1 次"))
        for value in ["52", "48", "60", "14.5", "34.2", "96"] {
            #expect(!text.contains(value), "生理数值不该出现在报告里：\(value)")
        }
    }

    @Test("HK-4 night quality: nights carrying it, the median heart-rate coverage, the nights DQ-1's coverage gate would fail, the watchOS majors; nights without it say so")
    func qualityLine() {
        func quality(_ version: String?, _ whole: Double, _ first: Double, _ second: Double) -> AppleNightQuality {
            AppleNightQuality(
                watchOSVersion: version,
                heartRateCoverage: AppleNightQuality.HeartRateCoverage(whole: whole, firstHalf: first, secondHalf: second)
            )
        }
        let nights = [
            Self.night(0),                                                        // stored before HK-4
            Self.night(1, quality: quality("11.6.1", 0.875, 0.75, 1)),
            Self.night(2, quality: quality("11.6.1", 0.375, 0.75, 0)),            // the Watch died at 03:00
            Self.night(3, quality: quality("26.0.0", 0.75, 0.5, 1)),
            Self.night(4, quality: quality("26.1.0", 0.75, 0, 1)),                 // nothing in the first half
            Self.night(5, quality: AppleNightQuality(watchOSVersion: nil, heartRateCoverage: nil)),
        ]
        let summary = AppleNightsSection.summary(nights)
        #expect(summary.withQuality == 5)
        #expect(summary.heartRateCoverageMedian == 0.75)
        #expect(summary.belowCoverageGate == 2)
        #expect(summary.watchOSMajors == [11: 2, 26: 2])
        #expect(AppleNightsSection.render(summary).contains(
            "- Night quality (HK-4, recorded only): 5 of 6 nights; heart-rate coverage of the main sleep, median 75%; under 50% or a "
                + "half without heart rate 2 (DQ-1's gate, shadow only: section 14); watchOS 11 on 2, watchOS 26 on 2 nights."
        ))
        #expect(AppleNightsSection.render(AppleNightsSection.summary(Self.fourNights)).contains(
            "- Night quality (HK-4, recorded only): no stored night carries it yet"
        ))
    }

    @Test("首尾夜之间缺的夜按天数算进分母（跨月、跨年也按日历天数）")
    func spanCountsMissingNights() {
        // 第 0 夜（1970-01-01）与第 40 夜（1970-02-10）：跨 41 天，两夜。
        let summary = AppleNightsSection.summary([Self.night(40), Self.night(0)])
        #expect(summary.spanDays == 41)
        #expect(summary.firstNight == "1970-01-01" && summary.lastNight == "1970-02-10")
        #expect(AppleNightsSection.render(summary).contains("跨 41 天，有主睡眠的夜占 5%）"))
        // 跨年：365 夜之后是 1971-01-01。
        #expect(AppleNightsSection.summary([Self.night(0), Self.night(365)]).spanDays == 366)
    }

    @Test("有限历史（R-P7-I17）：没有 apple.limitedHistory 事件 → 完整历史；最近一条是界 → 写界与查到的日子（到日）；最近一条是 full → 已放开、数变过几次；别的 key 不算；界解不开如实说")
    func limitedHistoryLine() {
        // 界 = 1970-03-01 01:00 UTC（第 59 天）；只写到日。
        let limit = Date(timeIntervalSince1970: 59 * 86_400 + 3_600)
        func event(_ day: Double, _ reason: String, key: String = SettlementDegradation.limitedHistory) -> InspectDataset.DegradedEvent {
            InspectDataset.DegradedEvent(recordedAt: Date(timeIntervalSince1970: day * 86_400), cycleID: "", key: key, reason: reason)
        }
        #expect(AppleNightsSection.limitedHistoryLine([]) == "- 有限历史：没有记录（一直是完整历史；iOS 27 / Xcode 27 之前查不到界）。")
        #expect(AppleNightsSection.limitedHistoryLine([event(70, "61.8", key: "lnRMSSD.missing")]).contains("没有记录"))
        let limited = AppleNightsSection.limitedHistoryLine([event(70, limit.formatted(.iso8601))])
        #expect(limited.contains("只授权了 1970-03-01 起的健康历史（1970-03-12 查到）"))
        #expect(!limited.contains("01:00"), "只写到日")
        // 输入不按时间排：最近一条（第 80 天，放开）定当前状态。
        let lifted = AppleNightsSection.limitedHistoryLine([
            event(80, SettlementDegradation.limitedHistoryLiftedReason), event(70, limit.formatted(.iso8601)),
        ])
        #expect(lifted.contains("已放开，1970-03-22 起是完整历史，之前变过 1 次"))
        #expect(AppleNightsSection.limitedHistoryLine([event(70, "not-a-date")]).contains("解不开"))
    }

    @Test("没有 Apple 夜：一行说明，不画表")
    func emptyRendersNote() {
        let text = AppleNightsSection.render(AppleNightsSection.summary([]))
        #expect(text == AppleNightsSection.title + "\n\n库里没有 Apple 夜（WHOOP 档案，或只戴 Apple Watch 还没结算过）。")
    }
}
