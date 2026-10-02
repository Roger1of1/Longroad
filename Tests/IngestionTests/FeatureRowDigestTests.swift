import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// 审查第三步 S1：检查点的行前缀摘要。覆盖面（每个存储属性都进摘要）、前缀性质、标签集合的顺序无关、逐字段敏感。
@Suite("行前缀摘要")
struct FeatureRowDigestTests {

    private func rows(_ count: Int) -> [FeatureRow] {
        let set = EngineFixtures.consecutiveDays(count)
        return FeatureRowBuilder.rows(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, appleDailies: [:], labels: [:]
        )
    }

    @Test("覆盖面：FeatureRow 的存储属性名与摘要写的字段逐一对应、顺序相同——引擎给行加字段而摘要没跟上时这里先红")
    func coversEveryStoredProperty() throws {
        let row = try #require(rows(1).first)
        let stored = Mirror(reflecting: row).children.compactMap(\.label)
        #expect(stored == FeatureRowDigest.coveredFields)
    }

    @Test("摘要覆盖 isWorkday（阶段 4 Task 3）：nil / true / false 三者两两不同；域前缀为 v2")
    func coversIsWorkday() throws {
        let base = try #require(rows(1).first)
        let digest: (FeatureRow) -> String? = { FeatureRowDigest.prefixDigests(of: [$0], at: [0])[0] }
        let variants = [base.withWorkday(nil), base.withWorkday(true), base.withWorkday(false)].map(digest)
        #expect(Set(variants.compactMap { $0 }).count == 3)
    }

    @Test("摘要覆盖 hardwareChanged（阶段 4 Task 4）：true / false 不同，且只影响那一行及之后的前缀；域前缀为 v3")
    func coversHardwareChanged() throws {
        let original = rows(4)
        var marked = original
        marked[2] = original[2].withHardwareChanged(true)
        let before = FeatureRowDigest.prefixDigests(of: original, at: [0, 1, 2, 3])
        let after = FeatureRowDigest.prefixDigests(of: marked, at: [0, 1, 2, 3])
        #expect(before[0] == after[0] && before[1] == after[1])
        #expect(before[2] != after[2] && before[3] != after[3])
        #expect(String(decoding: FeatureRowDigest.domain, as: UTF8.self) == "Longroad.FeatureRowDigest.v3")
    }

    @Test("前缀性质：第 i 个摘要只取决于 rows[0...i]——改第 5 行，0…4 的摘要不变、5 及之后全变；越界下标不出现")
    func prefixProperty() throws {
        let original = rows(8)
        var changed = original
        let set = EngineFixtures.consecutiveDays(8)
        let cycle = try #require(set.cycles.first { $0.cycleID == CycleID("6") })
        changed[5] = FeatureRow(
            cycle: cycle, mainSleep: set.sleeps[5], recovery: EngineFixtures.recovery(day: 5, hrv: 70), labels: []
        )
        let indices = Set(0..<8).union([-1, 8, 99])
        let before = FeatureRowDigest.prefixDigests(of: original, at: indices)
        let after = FeatureRowDigest.prefixDigests(of: changed, at: indices)
        #expect(before.keys.sorted() == Array(0..<8))
        for index in 0..<5 { #expect(before[index] == after[index]) }
        for index in 5..<8 { #expect(before[index] != after[index]) }
        #expect(Set(before.values).count == 8, "每个前缀各不相同")
        #expect(FeatureRowDigest.prefixDigests(of: original, at: []).isEmpty)
    }

    @Test("标签是集合：插入顺序不同的同一组标签摘要相同；标签不同（个数相同也算）摘要不同")
    func labelsAreOrderIndependent() throws {
        let base = try #require(rows(1).first)
        let forward = base.adding(labels: [.travel, .weekend, .late, .training])
        let backward = base.adding(labels: [.training, .late, .weekend]).adding(labels: [.travel])
        #expect(FeatureRowDigest.prefixDigests(of: [forward], at: [0]) == FeatureRowDigest.prefixDigests(of: [backward], at: [0]))
        #expect(FeatureRowDigest.prefixDigests(of: [forward], at: [0]) != FeatureRowDigest.prefixDigests(of: [base], at: [0]))
        // 个数相同、内容不同：只写个数不写标签的摘要会把它们当成同一行。
        #expect(
            FeatureRowDigest.prefixDigests(of: [base.adding(labels: [.travel])], at: [0])
                != FeatureRowDigest.prefixDigests(of: [base.adding(labels: [.weekend])], at: [0])
        )
    }

    @Test("逐字段敏感：可选值的有无、Double 的 ±0、日期差一秒都会改变摘要")
    func fieldSensitivity() throws {
        let set = EngineFixtures.consecutiveDays(1)
        let cycle = try #require(set.cycles.first)
        let sleep = try #require(set.sleeps.first)
        let recovery = try #require(set.recoveries.values.first)
        let digest: (FeatureRow) -> String? = { FeatureRowDigest.prefixDigests(of: [$0], at: [0])[0] }
        let base = FeatureRow(cycle: cycle, mainSleep: sleep, recovery: recovery, labels: [])
        let noSleep = FeatureRow(cycle: cycle, mainSleep: nil, recovery: recovery, labels: [])
        let shifted = FeatureRow(
            cycle: CycleRecord(
                cycleID: cycle.cycleID, start: cycle.start.addingTimeInterval(1), end: cycle.end,
                timezoneOffset: cycle.timezoneOffset, strain: cycle.strain, scoreState: cycle.scoreState, updatedAt: cycle.updatedAt
            ),
            mainSleep: sleep, recovery: recovery, labels: []
        )
        let zeroStrain = FeatureRow(
            cycle: CycleRecord(
                cycleID: cycle.cycleID, start: cycle.start, end: cycle.end, timezoneOffset: cycle.timezoneOffset,
                strain: 0, scoreState: cycle.scoreState, updatedAt: cycle.updatedAt
            ),
            mainSleep: sleep, recovery: recovery, labels: []
        )
        let negativeZeroStrain = FeatureRow(
            cycle: CycleRecord(
                cycleID: cycle.cycleID, start: cycle.start, end: cycle.end, timezoneOffset: cycle.timezoneOffset,
                strain: -0.0, scoreState: cycle.scoreState, updatedAt: cycle.updatedAt
            ),
            mainSleep: sleep, recovery: recovery, labels: []
        )
        let all = [base, noSleep, shifted, zeroStrain, negativeZeroStrain].map(digest)
        #expect(Set(all.compactMap { $0 }).count == 5)
        #expect(digest(base) == digest(FeatureRow(cycle: cycle, mainSleep: sleep, recovery: recovery, labels: [])))
    }

    @Test("日聚合的补充字段与引擎行（阶段 7 Task 4 / 13 / 18）：零步桶数、推动次数不进行；零步心率只进次日行（T13）；步行心率与心率恢复进同一行（T18），锻炼气温 ≥ 30 °C 的日子步行心率置 nil；没有这些值的行摘要不变")
    func supplementaryAppleFieldsAndTheEngine() {
        let set = EngineFixtures.consecutiveDays(6)
        let plain = Dictionary(uniqueKeysWithValues: (0..<6).map { (CycleID("\($0 + 1)"), EngineFixtures.appleDaily(day: $0)) })
        func supplemented(
            zeroStepHeartRate: Double? = nil, walking: Double? = nil, recovery: Double? = nil, temperature: Double? = nil
        ) -> [CycleID: AppleDailyRecord] {
            plain.mapValues { daily in
                AppleDailyRecord(
                    cycleID: daily.cycleID, windowStart: daily.windowStart, windowEnd: daily.windowEnd,
                    steps: daily.steps, walkingSpeed: daily.walkingSpeed, vo2Max: daily.vo2Max, standHours: daily.standHours,
                    heartSampleCount: daily.heartSampleCount, fetchedAt: daily.fetchedAt, restingHeartRate: daily.restingHeartRate,
                    zeroStepHeartRate: zeroStepHeartRate, zeroStepBucketCount: 90, walkingHeartRateAverage: walking,
                    heartRateRecovery: recovery, pushCount: 900, maxWorkoutTemperatureCelsius: temperature
                )
            }
        }
        let build: ([CycleID: AppleDailyRecord]) -> [FeatureRow] = {
            FeatureRowBuilder.rows(cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, appleDailies: $0, labels: [:])
        }
        let before = build(plain)
        let beforeDigests = FeatureRowDigest.prefixDigests(of: before, at: Set(0..<6))
        // 不进引擎的补充字段（零步桶数、推动次数、单独的锻炼气温）：行逐字段相同、前缀摘要不变。
        let others = build(supplemented(temperature: 31))
        #expect(before == others)
        #expect(beforeDigests == FeatureRowDigest.prefixDigests(of: others, at: Set(0..<6)))
        #expect(!before.isEmpty && before.allSatisfy { $0.steps == 8_000 }, "日聚合确实进了行（步数）")
        // 零步心率（Task 13）：第 d 天的值只进第 d + 1 行的夜前白天字段，去掉这个字段后行逐字段相同；首行没有前一天，摘要不变。
        let daytime = build(supplemented(zeroStepHeartRate: 64))
        #expect(daytime.map { $0.withPrecedingDaytimeZeroStepHR(nil) } == before)
        let preceding = daytime.map(\.precedingDaytimeZeroStepHR)
        #expect(preceding == [nil] + Array(repeating: Double?(64), count: 5))
        let daytimeDigests = FeatureRowDigest.prefixDigests(of: daytime, at: Set(0..<6))
        #expect(beforeDigests[0] == daytimeDigests[0])
        #expect((1..<6).allSatisfy { beforeDigests[$0] != daytimeDigests[$0] })
        // 步行心率与心率恢复（Task 18）：与 VO2 max 同一配对（同一行），摘要从第 0 行起就不同。
        let cardio = build(supplemented(walking: 103, recovery: 27))
        #expect(cardio.map(\.walkingHeartRate) == Array(repeating: Double?(103), count: 6))
        #expect(cardio.map(\.heartRateRecovery) == Array(repeating: Double?(27), count: 6))
        let cardioDigests = FeatureRowDigest.prefixDigests(of: cardio, at: Set(0..<6))
        #expect((0..<6).allSatisfy { beforeDigests[$0] != cardioDigests[$0] })
        // 高温日（锻炼气温 ≥ 30 °C）：步行心率剔除，心率恢复照进；29.9 °C 不剔除。
        let hot = build(supplemented(walking: 103, recovery: 27, temperature: 30))
        #expect(hot.allSatisfy { $0.walkingHeartRate == nil && $0.heartRateRecovery == 27 })
        let mild = build(supplemented(walking: 103, recovery: 27, temperature: 29.9))
        #expect(mild.allSatisfy { $0.walkingHeartRate == 103 })
    }
}
