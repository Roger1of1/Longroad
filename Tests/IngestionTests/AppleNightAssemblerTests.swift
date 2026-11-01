import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// Apple 夜 → 与 WHOOP 同形的周期 / 睡眠 / 恢复记录（阶段 7 车道 I，裁定 R-P7-I9、I12、I15、I16）。
///
/// 时间用「距 1970-01-01 00:00 UTC 的小时数」构造；第 k 夜（k 从 0 起）默认 23:00 + 24k 入睡、睡 7.5 h。
@Suite("Apple 夜的组装")
struct AppleNightAssemblerTests {

    private func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    private func night(
        _ k: Int, sleepRHR: Double? = 52, rmssd: Double? = 48, sdnn: Double? = 60,
        synced: Bool = true, product: String? = "Watch7,1", naps: [SleepSession] = [], fetchedAt: Double? = nil,
        quality: AppleNightQuality? = nil
    ) -> AppleNightRecord {
        let start = 23 + 24 * Double(k)
        let anchor = SleepSessionBuilder.anchorDay(start: h(start), offset: 0)
        let main = SleepSession(
            start: h(start), end: h(start + 8), timezoneOffset: 0, asleepTime: 7.5 * 3600,
            remTime: 5400, deepTime: 3600, awakeTime: 1800, anchorDay: anchor
        )
        return AppleNightRecord(
            cycleID: AppleNightRecord.cycleID(anchorDay: anchor), main: main, naps: naps,
            sleepRHR: sleepRHR, heartBucketCount: 90,
            hrvRMSSD: rmssd, rmssdSampleCount: rmssd == nil ? 0 : 10, hrvSDNN: sdnn, sdnnSampleCount: sdnn == nil ? 0 : 4,
            respiratoryRate: 14.5, wristTemperatureCelsius: 34.2, spo2Percentage: 96, watchProductType: product,
            isSyncedAfterWake: synced, fetchedAt: h(fetchedAt ?? (start + 9)), quality: quality
        )
    }

    private func nap(start: Double, hours: Double) -> SleepSession {
        SleepSession(
            start: h(start), end: h(start + hours), timezoneOffset: 0, asleepTime: hours * 3600,
            remTime: nil, deepTime: nil, awakeTime: 0, anchorDay: SleepSessionBuilder.anchorDay(start: h(start), offset: 0)
        )
    }

    @Test("周期首尾相接：end = 下一夜入睡，最新一条开放；周期号 aw-<锚点日>，strain 恒 nil")
    func cyclesChain() {
        let assembled = AppleNightAssembler.assemble([night(0), night(1), night(2)])
        #expect(assembled.cycles.map(\.cycleID.rawValue) == ["aw-1970-01-01", "aw-1970-01-02", "aw-1970-01-03"])
        #expect(assembled.cycles.map(\.start) == [h(23), h(47), h(71)])
        #expect(assembled.cycles.map(\.end) == [h(47), h(71), nil])
        #expect(assembled.cycles.allSatisfy { $0.strain == nil && $0.timezoneOffset == 0 })
        #expect(assembled.cycles.last?.isOpen == true)
    }

    @Test("打分的夜：恢复带睡眠 RHR、RMSSD、SpO2、腕温；SDNN 不进 hrvRMSSD")
    func scoredNight() throws {
        let assembled = AppleNightAssembler.assemble([night(0, rmssd: nil, sdnn: 60)])
        let recovery = try #require(assembled.recoveries[CycleID("aw-1970-01-01")])
        #expect(recovery.scoreState == .scored)
        #expect(recovery.restingHeartRate == 52)
        #expect(recovery.hrvRMSSD == nil)
        #expect(recovery.spo2Percentage == 96)
        #expect(recovery.skinTempCelsius == 34.2)
        #expect(recovery.sleepID == AppleNightAssembler.mainSleepID(CycleID("aw-1970-01-01")))
        let sleep = try #require(assembled.sleeps.first)
        #expect(sleep.scoreState == .scored)
        #expect(sleep.totalSleepTime == 7.5 * 3600)
        #expect(sleep.slowWaveTime == 3600)
        #expect(sleep.respiratoryRate == 14.5)
        #expect(sleep.sleepNeeded == nil)
        #expect(!sleep.isNap)
    }

    @Test("手表还没同步到起床之后：恢复与睡眠都 PENDING、不带数值")
    func pendingNight() throws {
        let assembled = AppleNightAssembler.assemble([night(0, synced: false)])
        let recovery = try #require(assembled.recoveries.values.first)
        #expect(recovery.scoreState == .pendingScore)
        #expect(recovery.restingHeartRate == nil && recovery.hrvRMSSD == nil && !recovery.userCalibrating)
        let sleep = try #require(assembled.sleeps.first)
        #expect(sleep.scoreState == .pendingScore)
        #expect(sleep.totalSleepTime == nil && sleep.respiratoryRate == nil)
    }

    @Test("已同步但睡眠 RHR 算不出（心率桶不够）：恢复 UNSCORABLE、睡眠照常 SCORED")
    func unscorableNight() throws {
        let assembled = AppleNightAssembler.assemble([night(0, sleepRHR: nil)])
        #expect(assembled.recoveries.values.first?.scoreState == .unscorable)
        #expect(assembled.recoveries.values.first?.hrvRMSSD == nil)
        #expect(assembled.sleeps.first?.scoreState == .scored)
    }

    @Test("校准夜：前 4 个打分夜；PENDING 与 UNSCORABLE 不计数")
    func calibratingNights() {
        let nights = [night(0), night(1, synced: false), night(2), night(3, sleepRHR: nil), night(4), night(5), night(6), night(7)]
        let assembled = AppleNightAssembler.assemble(nights)
        let flags = assembled.cycles.map { assembled.recoveries[$0.cycleID]?.userCalibrating ?? false }
        #expect(flags == [true, false, true, false, true, true, false, false])
    }

    @Test("换表：设备型号变了 → 那一夜的入睡时刻进 deviceChanges，校准夜重新数；型号缺失不算换")
    func deviceChange() {
        let nights = (0..<6).map { night($0, product: $0 < 5 ? "Watch7,1" : "Watch8,1") }
            + [night(6, product: nil), night(7, product: "Watch8,1")]
        let assembled = AppleNightAssembler.assemble(nights)
        #expect(assembled.deviceChanges == [h(23 + 24 * 5)])
        let flags = assembled.cycles.map { assembled.recoveries[$0.cycleID]?.userCalibrating ?? false }
        #expect(flags == [true, true, true, true, false, true, true, true])
    }

    @Test("换来源（T32 缺口 ②）：换到 Apple 的时刻之后的第一夜起校准夜重新数；不进 deviceChanges；没给时刻与照旧逐位相同")
    func calibrationRestartsAtSourceSwitch() {
        let nights = (0..<10).map { night($0) }
        let restart = h(23 + 24 * 5 - 12)
        let assembled = AppleNightAssembler.assemble(nights, calibrationRestarts: [restart])
        let flags = assembled.cycles.map { assembled.recoveries[$0.cycleID]?.userCalibrating ?? false }
        #expect(flags == [true, true, true, true, false, true, true, true, true, false])
        #expect(assembled.deviceChanges.isEmpty)
        // 两次换到 Apple（中间换回 WHOOP 过）：每次都重新数；早于全部夜的时刻不改什么。
        let twice = AppleNightAssembler.assemble(nights, calibrationRestarts: [h(23 + 24 * 8), h(0), restart])
        #expect(twice.cycles.map { twice.recoveries[$0.cycleID]?.userCalibrating ?? false }
            == [true, true, true, true, false, true, true, true, true, true])
        #expect(AppleNightAssembler.assemble(nights, calibrationRestarts: []) == AppleNightAssembler.assemble(nights))
    }

    @Test("小睡成为 isNap 的睡眠记录，睡眠号按开始时刻；不带呼吸率")
    func napsBecomeSleepRecords() throws {
        let assembled = AppleNightAssembler.assemble([night(0, naps: [nap(start: 38, hours: 1.5)]), night(1)])
        let naps = assembled.sleeps.filter(\.isNap)
        let napRecord = try #require(naps.first)
        #expect(naps.count == 1)
        #expect(napRecord.sleepID.rawValue == "aw-1970-01-01-nap-136800")
        #expect(napRecord.respiratoryRate == nil)
        #expect(assembled.sleeps.map(\.start) == [h(23), h(38), h(47)])
    }

    @Test("同一周期号出现两次：留读取时刻最晚的一条")
    func deduplicatesByCycleID() {
        let stale = night(0, sleepRHR: 60, fetchedAt: 30)
        let fresh = night(0, sleepRHR: 52, fetchedAt: 40)
        let assembled = AppleNightAssembler.assemble([fresh, stale])
        #expect(assembled.cycles.count == 1)
        #expect(assembled.recoveries.values.first?.restingHeartRate == 52)
    }

    @Test("增量 = 全量：多进一夜只让原最后一个周期闭合，其余记录逐位不变；输入顺序无关")
    func incrementalEqualsFull() {
        let nights = (0..<5).map { night($0) }
        let prefix = AppleNightAssembler.assemble(Array(nights.prefix(4)))
        let full = AppleNightAssembler.assemble(nights)
        #expect(Array(full.cycles.prefix(3)) == Array(prefix.cycles.prefix(3)))
        #expect(full.cycles[3].end == h(23 + 24 * 4) && prefix.cycles[3].end == nil)
        // Closing moves the stamp, so the store takes the closed cycle over the open one it holds.
        #expect(full.cycles[3].updatedAt > prefix.cycles[3].updatedAt)
        #expect(Array(full.sleeps.prefix(4)) == prefix.sleeps)
        for cycle in prefix.cycles {
            #expect(full.recoveries[cycle.cycleID] == prefix.recoveries[cycle.cycleID])
        }
        #expect(AppleNightAssembler.assemble(Array(nights.reversed())) == full)
    }

    @Test("A closed cycle is stamped with the later of its night's and the next night's read time; the open one with its own")
    func closedCycleStamp() {
        let assembled = AppleNightAssembler.assemble([night(0, fetchedAt: 9), night(1, fetchedAt: 33), night(2, fetchedAt: 30)])
        #expect(assembled.cycles.map(\.updatedAt) == [h(33), h(33), h(30)])
        // The recovery keeps its own night's read time: it does not depend on the next night.
        #expect(assembled.recoveries[CycleID("aw-1970-01-01")]?.updatedAt == h(9))
    }

    @Test("与 WHOOP 同形：DayBoundary 按 recovery 配上主睡眠、白天窗照常算")
    func dayBoundaryPairs() throws {
        let assembled = AppleNightAssembler.assemble([night(0), night(1)])
        let cycle = try #require(assembled.cycles.first)
        let main = try #require(DayBoundary.mainSleep(for: cycle, recovery: assembled.recoveries[cycle.cycleID], in: assembled.sleeps))
        #expect(main.sleepID == AppleNightAssembler.mainSleepID(cycle.cycleID))
        #expect(DayBoundary.daytimeWindow(for: cycle, mainSleep: main) == h(31)..<h(47))
    }

    @Test("建行：打分夜 isScored、lnRMSSD = ln(RMSSD)；没戴的一夜由占位行补下标")
    func featureRows() throws {
        let nights = [night(0), night(1), night(3, rmssd: nil)]                      // 第 2 夜没戴
        let assembled = AppleNightAssembler.assemble(nights)
        let rows = FeatureRowBuilder.rows(
            cycles: assembled.cycles, sleeps: assembled.sleeps, recoveries: assembled.recoveries,
            appleDailies: [:], labels: [:]
        )
        #expect(rows.map(\.cycleID.rawValue) == ["aw-1970-01-01", "aw-1970-01-02", "missing-1970-01-03", "aw-1970-01-04"])
        let first = try #require(rows.first)
        #expect(first.isScored && first.isCalibrating)
        #expect(first.lnRMSSD == log(48.0))
        #expect(first.sleepRHR == 52)
        #expect(first.totalSleepTime == 7.5 * 3600)
        #expect(first.strain == nil)
        #expect(rows[3].lnRMSSD == nil && rows[3].sleepRHR == 52)
        #expect(rows.allSatisfy { $0.lnSDNN == nil }, "这台表写过 RMSSD：一夜都不填 SDNN")
    }

    @Test("只有 SDNN 的表（车道 I T38 第二部分）：从没写过 RMSSD 的表的打分夜填 hrvSDNN；写过一夜就一夜都不填；没打分、没有 SDNN 样本不填；按表分")
    func sdnnOnlyWatch() throws {
        func sdnn(_ assembled: AssembledNights) -> [Double?] {
            assembled.recoveries.values.sorted { $0.cycleID.rawValue < $1.cycleID.rawValue }.map(\.hrvSDNN)
        }
        let old = AppleNightAssembler.assemble([
            night(0, rmssd: nil, sdnn: 60, product: "Watch6,1"), night(1, rmssd: nil, sdnn: 55, product: "Watch6,1"),
            night(2, rmssd: nil, sdnn: nil, product: "Watch6,1"), night(3, rmssd: nil, sdnn: 50, synced: false, product: "Watch6,1"),
        ])
        #expect(sdnn(old) == [60, 55, nil, nil])
        #expect(old.recoveries.values.allSatisfy { $0.hrvRMSSD == nil }, "SDNN 不进 hrvRMSSD")
        // 同一台表有一夜写过 RMSSD：两夜都不填（两种 HRV 不在同一条带里混）。
        let mixed = AppleNightAssembler.assemble([night(0, rmssd: nil, sdnn: 60), night(1, rmssd: 48, sdnn: 55)])
        #expect(sdnn(mixed) == [nil, nil])
        // 换表：旧表（只有 SDNN）的夜照填，新表（写 RMSSD）的夜不填。
        let upgraded = AppleNightAssembler.assemble([
            night(0, rmssd: nil, sdnn: 60, product: "Watch6,1"), night(1, rmssd: nil, sdnn: 58, product: "Watch6,1"),
            night(2, rmssd: 48, sdnn: 55, product: "Watch7,1"), night(3, rmssd: 47, sdnn: 54, product: "Watch7,1"),
        ])
        #expect(sdnn(upgraded) == [60, 58, nil, nil])
        #expect(upgraded.deviceChanges.count == 1)
        // 建行：ln SDNN 只在只有 SDNN 的表的打分夜。
        let rows = FeatureRowBuilder.rows(
            cycles: upgraded.cycles, sleeps: upgraded.sleeps, recoveries: upgraded.recoveries, appleDailies: [:], labels: [:]
        )
        #expect(rows.map(\.lnSDNN) == [log(60.0), log(58.0), nil, nil])
        #expect(rows.map(\.swcHRVIsSDNN) == [true, true, false, false])
    }

    @Test("HK-4: the night quality is recorded only. Nights with any quality (none, full, a dead Watch at 03:00, a watchOS 11 → 26 step) assemble and build rows bit for bit as without it")
    func qualityChangesNothing() {
        func quality(_ version: String?, _ whole: Double, _ first: Double, _ second: Double) -> AppleNightQuality {
            AppleNightQuality(
                watchOSVersion: version,
                heartRateCoverage: AppleNightQuality.HeartRateCoverage(whole: whole, firstHalf: first, secondHalf: second)
            )
        }
        let qualities: [AppleNightQuality?] = [
            nil, quality("11.6.1", 1, 1, 1), quality("11.6.1", 0.5, 1, 0), quality("26.0.0", 0, 0, 0),
            AppleNightQuality(watchOSVersion: nil, heartRateCoverage: nil), quality("26.1.0", 0.95, 0.9, 1),
        ]
        let without = (0..<qualities.count).map { night($0, rmssd: $0 == 4 ? nil : 48) }
        let with = qualities.enumerated().map { night($0.offset, rmssd: $0.offset == 4 ? nil : 48, quality: $0.element) }
        let plain = AppleNightAssembler.assemble(without, calibrationRestarts: [h(40)])
        let annotated = AppleNightAssembler.assemble(with, calibrationRestarts: [h(40)])
        #expect(annotated == plain)
        #expect(
            FeatureRowBuilder.rows(
                cycles: annotated.cycles, sleeps: annotated.sleeps, recoveries: annotated.recoveries, appleDailies: [:], labels: [:]
            ) == FeatureRowBuilder.rows(
                cycles: plain.cycles, sleeps: plain.sleeps, recoveries: plain.recoveries, appleDailies: [:], labels: [:]
            )
        )
        #expect(annotated.deviceChanges.isEmpty, "a watchOS step is not a hardware change")
    }
}
