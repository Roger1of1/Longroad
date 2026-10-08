import Foundation
import Testing
@testable import VitalsCore

/// 阶段 7 Task 4：`AppleDailyRecord` 的五个补充字段与 `WorkoutRecord` 的四个元数据字段——旧 JSON 照样解得开、比较与合并的口径。
@Suite("日聚合补充字段与锻炼元数据")
struct AppleDailySupplementaryFieldsTests {

    private func record(
        steps: Double? = 8_123, fetchedAt: TimeInterval = 31 * 3600,
        zeroStepHeartRate: Double? = 63.5, zeroStepBucketCount: Int? = 88,
        walkingHeartRateAverage: Double? = 102, heartRateRecovery: Double? = 29, pushCount: Double? = nil
    ) -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: CycleID("1"),
            windowStart: Date(timeIntervalSince1970: 6.5 * 3600), windowEnd: Date(timeIntervalSince1970: 23 * 3600),
            steps: steps, walkingSpeed: 1.32, vo2Max: 41.5, standHours: 7.5, heartSampleCount: 132,
            fetchedAt: Date(timeIntervalSince1970: fetchedAt), restingHeartRate: 61,
            zeroStepHeartRate: zeroStepHeartRate, zeroStepBucketCount: zeroStepBucketCount,
            walkingHeartRateAverage: walkingHeartRateAverage, heartRateRecovery: heartRateRecovery, pushCount: pushCount
        )
    }

    @Test("AppleDailyRecord 旧 JSON（没有补充字段的键）解码为 nil，其余字段照旧；带补充字段的 Codable 往返逐字段相等")
    func appleDailyLegacyPayloadDecodes() throws {
        // 阶段 4 Task 6 起的载荷（有 restingHeartRate、没有补充字段），存储层默认 JSONEncoder 的日期写法（距 2001-01-01 的秒数）。
        let legacy = Data("""
        {"cycleID":"1","windowStart":-978283800,"windowEnd":-978224400,"steps":8123,"walkingSpeed":1.32,\
        "vo2Max":41.5,"standHours":7.5,"heartSampleCount":132,"fetchedAt":-978195600,"restingHeartRate":61}
        """.utf8)
        let old = try JSONDecoder().decode(AppleDailyRecord.self, from: legacy)
        #expect(old == record(zeroStepHeartRate: nil, zeroStepBucketCount: nil, walkingHeartRateAverage: nil, heartRateRecovery: nil))

        let full = record(pushCount: 1_250)
        #expect(try JSONDecoder().decode(AppleDailyRecord.self, from: JSONEncoder().encode(full)) == full)
        // 补充字段全为 nil 时编码不出这几个键：没有补充字段的记录落库的字节与这一版之前相同。
        let sparse = String(decoding: try JSONEncoder().encode(old), as: UTF8.self)
        for key in ["zeroStepHeartRate", "zeroStepBucketCount", "walkingHeartRateAverage", "heartRateRecovery", "pushCount"] {
            #expect(!sparse.contains(key), "\(key)")
        }
    }

    @Test("hasSameMeasurements 把补充字段的变化算作变化（否则补充字段重读落不了库），只差 fetchedAt 仍是同一份")
    func supplementaryChangesAreChanges() {
        let base = record()
        #expect(base.hasSameMeasurements(as: record(fetchedAt: 40 * 3600)))
        #expect(!base.hasSameMeasurements(as: record(zeroStepHeartRate: 64)))
        #expect(!base.hasSameMeasurements(as: record(zeroStepBucketCount: 87)))
        #expect(!base.hasSameMeasurements(as: record(walkingHeartRateAverage: nil)))
        #expect(!base.hasSameMeasurements(as: record(heartRateRecovery: 30)))
        #expect(!base.hasSameMeasurements(as: record(pushCount: 0)))
    }

    @Test("withSupplementaryFields：周期、窗口与原有六个量取本条，补充字段与 fetchedAt 取新读的；别的周期或别的窗口原样返回本条")
    func mergingTakesOnlySupplementaryFields() {
        let stored = record(steps: 8_123, fetchedAt: 31 * 3600, zeroStepHeartRate: nil, zeroStepBucketCount: nil,
                            walkingHeartRateAverage: nil, heartRateRecovery: nil)
        let fresh = record(steps: 9_010, fetchedAt: 99 * 3600, pushCount: 12)
        let merged = stored.withSupplementaryFields(from: fresh)
        #expect(merged.steps == 8_123, "原有的量不动：手表晚同步补齐的步数不在这一项里写")
        #expect(merged.fetchedAt == fresh.fetchedAt)
        #expect(merged.zeroStepHeartRate == 63.5 && merged.zeroStepBucketCount == 88)
        #expect(merged.walkingHeartRateAverage == 102 && merged.heartRateRecovery == 29 && merged.pushCount == 12)
        #expect(merged.restingHeartRate == stored.restingHeartRate && merged.heartSampleCount == stored.heartSampleCount)

        let otherCycle = AppleDailyRecord(
            cycleID: CycleID("2"), windowStart: fresh.windowStart, windowEnd: fresh.windowEnd,
            steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil, heartSampleCount: nil, fetchedAt: fresh.fetchedAt,
            walkingHeartRateAverage: 90
        )
        #expect(stored.withSupplementaryFields(from: otherCycle) == stored)
    }

    @Test("白天负荷（车道 I T33b）：缺键解出 nil、nil 不写键；比较、进引擎的字段与合并都收它")
    func daytimeLoadIsASupplementaryEngineField() throws {
        let base = record()
        #expect(base.daytimeLoad == nil)
        #expect(!String(decoding: try JSONEncoder().encode(base), as: UTF8.self).contains("daytimeLoad"))
        let loaded = AppleDailyRecord(
            cycleID: base.cycleID, windowStart: base.windowStart, windowEnd: base.windowEnd, steps: base.steps,
            walkingSpeed: base.walkingSpeed, vo2Max: base.vo2Max, standHours: base.standHours, heartSampleCount: base.heartSampleCount,
            fetchedAt: base.fetchedAt.addingTimeInterval(3_600), restingHeartRate: base.restingHeartRate,
            zeroStepHeartRate: base.zeroStepHeartRate, zeroStepBucketCount: base.zeroStepBucketCount,
            walkingHeartRateAverage: base.walkingHeartRateAverage, heartRateRecovery: base.heartRateRecovery, pushCount: base.pushCount,
            daytimeLoad: 512
        )
        #expect(try JSONDecoder().decode(AppleDailyRecord.self, from: JSONEncoder().encode(loaded)) == loaded)
        #expect(!base.hasSameMeasurements(as: loaded))
        #expect(!base.engineFieldsMatch(loaded), "Apple 夜间来源的行按设置把它填进 strain 槽：变了要重放")
        #expect(base.withSupplementaryFields(from: loaded).daytimeLoad == 512)
    }

    @Test("白天 RMSSD（2026-10-08，规格 4.2「日间 HRV 只记录」）：缺键解出 nil、nil 不写键；比较与合并收它，进引擎的字段不收")
    func daytimeRMSSDIsRecordOnly() throws {
        let base = record()
        #expect(base.daytimeRMSSD == nil && base.daytimeRMSSDSampleCount == nil)
        let encoded = String(decoding: try JSONEncoder().encode(base), as: UTF8.self)
        #expect(!encoded.contains("daytimeRMSSD"))
        let measured = AppleDailyRecord(
            cycleID: base.cycleID, windowStart: base.windowStart, windowEnd: base.windowEnd, steps: base.steps,
            walkingSpeed: base.walkingSpeed, vo2Max: base.vo2Max, standHours: base.standHours, heartSampleCount: base.heartSampleCount,
            fetchedAt: base.fetchedAt.addingTimeInterval(3_600), restingHeartRate: base.restingHeartRate,
            zeroStepHeartRate: base.zeroStepHeartRate, zeroStepBucketCount: base.zeroStepBucketCount,
            walkingHeartRateAverage: base.walkingHeartRateAverage, heartRateRecovery: base.heartRateRecovery, pushCount: base.pushCount,
            daytimeRMSSD: 47.5, daytimeRMSSDSampleCount: 96
        )
        #expect(try JSONDecoder().decode(AppleDailyRecord.self, from: JSONEncoder().encode(measured)) == measured)
        #expect(!base.hasSameMeasurements(as: measured), "只记录也要落得了库")
        #expect(base.engineFieldsMatch(measured), "不进引擎：变了不重放")
        let merged = base.withSupplementaryFields(from: measured)
        #expect(merged.daytimeRMSSD == 47.5 && merged.daytimeRMSSDSampleCount == 96)
    }

    @Test("WorkoutRecord 旧 JSON（没有元数据键）解码为 nil；带元数据往返相等；元数据为 nil 时编码不出这几个键；活动类别的 rawValue 冻结")
    func workoutMetadataCodable() throws {
        let legacy = Data("""
        {"workoutID":"apple:ABC","start":0,"end":1800,"sport":"cycling","zoneDurations":[],"source":"appleWatch"}
        """.utf8)
        let old = try JSONDecoder().decode(WorkoutRecord.self, from: legacy)
        #expect(old.activityKind == nil && old.averageMETs == nil)
        #expect(old.weatherTemperatureCelsius == nil && old.activeEnergyKilocalories == nil)
        let encodedOld = String(decoding: try JSONEncoder().encode(old), as: UTF8.self)
        for key in ["activityKind", "averageMETs", "weatherTemperatureCelsius", "activeEnergyKilocalories"] {
            #expect(!encodedOld.contains(key), "\(key)")
        }

        let full = WorkoutRecord(
            workoutID: WorkoutID("apple:ABC"), start: Date(timeIntervalSinceReferenceDate: 0),
            end: Date(timeIntervalSinceReferenceDate: 1_800), sport: "cycling", strain: nil, zoneDurations: [],
            source: .appleWatch, activityKind: .nonAmbulatory, averageMETs: 7.4, weatherTemperatureCelsius: 31,
            activeEnergyKilocalories: 412
        )
        #expect(try JSONDecoder().decode(WorkoutRecord.self, from: JSONEncoder().encode(full)) == full)
        #expect(WorkoutActivityKind.allCases.map(\.rawValue) == ["ambulatory", "nonAmbulatory", "wheelchair", "lowIntensity", "other"])
    }
}
