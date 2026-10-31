import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

@Suite("FeatureRow：从 WHOOP 记录落位的规则")
struct FeatureRowTests {

    private typealias F = WhoopShapedFixtures

    private func recovery(
        scoreState: ScoreState = .scored,
        calibrating: Bool = false,
        rmssd: Double? = 61.5,
        sleepID: String = "ecfc6a15-4661-442f-a9a4-f160dd7afae8"
    ) throws -> RecoveryRecord {
        try RecoveryRecord(
            cycleID: CycleID("93845"), sleepID: SleepID(sleepID), scoreState: scoreState,
            userCalibrating: calibrating, restingHeartRate: 52, hrvRMSSD: rmssd,
            spo2Percentage: 96.3, skinTempCelsius: 33.2,
            updatedAt: F.iso("2026-09-10T23:10:00Z")
        )
    }

    private func sleep(
        id: String = "ecfc6a15-4661-442f-a9a4-f160dd7afae8",
        isNap: Bool = false,
        scoreState: ScoreState = .scored,
        slowWave: TimeInterval? = 5_400
    ) throws -> SleepRecord {
        try SleepRecord(
            sleepID: SleepID(id),
            start: F.iso("2026-09-10T15:10:00Z"), end: F.iso("2026-09-10T23:00:00Z"),
            timezoneOffset: F.offsetPlus8, isNap: isNap, scoreState: scoreState,
            totalSleepTime: 26_400, remTime: 6_600, slowWaveTime: slowWave, awakeTime: 1_800,
            respiratoryRate: 14.2, sleepNeeded: 28_800,
            updatedAt: F.iso("2026-09-10T23:10:00Z")
        )
    }

    @Test("recovery 未打分：四个清晨字段全空，isScored 与 isCalibrating 都为 false")
    func unscoredRecoveryYieldsNoMorningFields() throws {
        // pendingRecovery 形状本没有 score 对象。这里故意让记录带着 RHR 且 calibrating = true，
        // 证明落位看的是 score_state，不是字段是否存在（规格 5.7：SCORED 才入模）。
        let row = try FeatureRow(
            cycle: F.cycle93845(), mainSleep: sleep(),
            recovery: recovery(scoreState: .pendingScore, calibrating: true), labels: []
        )
        #expect(row.isScored == false)
        #expect(row.isCalibrating == false)
        #expect(row.lnRMSSD == nil)
        #expect(row.sleepRHR == nil)
        #expect(row.spo2 == nil)
        #expect(row.skinTemp == nil)
        // 睡眠字段不受 recovery 打分状态影响
        #expect(row.totalSleepTime == 26_400)
    }

    @Test("rMSSD 非正数不取对数：lnRMSSD 为 nil 而不是 −∞")
    func nonPositiveRMSSDIsMissing() throws {
        let zero = try FeatureRow(cycle: F.cycle93845(), mainSleep: sleep(), recovery: recovery(rmssd: 0), labels: [])
        let negative = try FeatureRow(cycle: F.cycle93845(), mainSleep: sleep(), recovery: recovery(rmssd: -1), labels: [])
        #expect(zero.lnRMSSD == nil)
        #expect(negative.lnRMSSD == nil)
        // 其它清晨字段照常
        #expect(zero.sleepRHR == 52)
        #expect(zero.isScored)
    }

    @Test("小睡不能充当主睡眠：六个睡眠字段全空")
    func napIsNotAMainSleep() throws {
        let row = try FeatureRow(
            cycle: F.cycle93845(), mainSleep: F.nap93845(), recovery: nil, labels: []
        )
        #expect(row.sleepOnset == nil)
        #expect(row.sleepEnd == nil)
        #expect(row.totalSleepTime == nil)
        #expect(row.remTime == nil)
        #expect(row.slowWaveTime == nil)
        #expect(row.respiratoryRate == nil)
    }

    @Test("recovery.sleepID 与主睡眠不一致：睡眠字段视为缺失，清晨字段保留（不混两夜）")
    func mismatchedSleepIDDropsSleepFields() throws {
        let row = try FeatureRow(
            cycle: F.cycle93845(),
            mainSleep: sleep(id: "aaaaaaaa-4661-442f-a9a4-f160dd7afae8"),
            recovery: recovery(sleepID: "ecfc6a15-4661-442f-a9a4-f160dd7afae8"),
            labels: []
        )
        #expect(row.sleepOnset == nil)
        #expect(row.sleepEnd == nil)
        #expect(row.totalSleepTime == nil)
        #expect(row.slowWaveTime == nil)
        #expect(row.sleepRHR == 52)
        #expect(row.isScored)
        // 未打分的 recovery 也带 sleep_id（pendingRecovery 形状），同样参与一致性检查
        let pending = try FeatureRow(
            cycle: F.cycle93845(),
            mainSleep: sleep(id: "aaaaaaaa-4661-442f-a9a4-f160dd7afae8"),
            recovery: recovery(scoreState: .pendingScore, sleepID: "ecfc6a15-4661-442f-a9a4-f160dd7afae8"),
            labels: []
        )
        #expect(pending.sleepOnset == nil)
        #expect(pending.isScored == false)
    }

    @Test("没有 recovery 时主睡眠照常落位")
    func absentRecoveryKeepsSleep() throws {
        let row = try FeatureRow(cycle: F.cycle93845(), mainSleep: sleep(), recovery: nil, labels: [])
        let onset = try F.iso("2026-09-10T15:10:00Z")
        let wake = try F.iso("2026-09-10T23:00:00Z")
        #expect(row.isScored == false)
        #expect(row.sleepOnset == onset)
        #expect(row.sleepEnd == wake)
        #expect(row.totalSleepTime == 26_400)
        #expect(row.respiratoryRate == 14.2)
    }

    @Test("主睡眠未打分：时间戳保留，时长与呼吸率为空")
    func pendingSleepKeepsTimestampsOnly() throws {
        let row = try FeatureRow(cycle: F.cycle93845(), mainSleep: sleep(scoreState: .pendingScore), recovery: nil, labels: [])
        let onset = try F.iso("2026-09-10T15:10:00Z")
        let wake = try F.iso("2026-09-10T23:00:00Z")
        #expect(row.sleepOnset == onset)
        #expect(row.sleepEnd == wake)
        #expect(row.totalSleepTime == nil)
        #expect(row.remTime == nil)
        #expect(row.slowWaveTime == nil)
        #expect(row.respiratoryRate == nil)
    }

    @Test("周期未打分：即使记录带着 strain 也不入行")
    func unscoredCycleHasNoStrain() throws {
        let pending = try CycleRecord(
            cycleID: CycleID("93846"), start: F.iso("2026-09-11T15:30:00Z"), end: nil,
            timezoneOffset: F.offsetPlus8, strain: 7.5, scoreState: .pendingScore,
            updatedAt: F.iso("2026-09-11T23:05:00Z")
        )
        let row = FeatureRow(cycle: pending, mainSleep: nil, recovery: nil, labels: [])
        #expect(row.strain == nil)
        #expect(row.cycleID == CycleID("93846"))
        #expect(row.cycleStart == pending.start)
        #expect(row.timezoneOffset == 8 * 3600)
    }

    @Test("进行中周期即使已打分且带 strain，也不入行（R-1-13：开放周期的 strain 守卫）")
    func openCycleStrainIsGuardedEvenWhenScored() throws {
        // WHOOP 文档没写开放周期（cycle.end == nil）的 score 形态；这里故意构造一条“已打分”的开放周期
        // （实机若是 SCORED + 半天累积值，第三方集成常见的“今日 strain”读法），验证守卫不看 score_state，
        // 只要 isOpen 就恒 nil——不能把半天的量当成规则 1 要的“这一周期自己那个完整白天”。
        let openButScored = try CycleRecord(
            cycleID: CycleID("93846"), start: F.iso("2026-09-11T15:30:00Z"), end: nil,
            timezoneOffset: F.offsetPlus8, strain: 6.3, scoreState: .scored,
            updatedAt: F.iso("2026-09-11T20:00:00Z")
        )
        #expect(openButScored.isOpen)
        let row = FeatureRow(cycle: openButScored, mainSleep: nil, recovery: nil, labels: [])
        #expect(row.strain == nil)
        // 一旦周期闭合（`end` 非 nil），同样的 scoreState/strain 就应该正常入行——证明是 isOpen 在守卫，
        // 不是别的字段意外把 strain 也挡住了。
        let closed = try CycleRecord(
            cycleID: CycleID("93846"), start: F.iso("2026-09-11T15:30:00Z"),
            end: F.iso("2026-09-12T15:30:00Z"),
            timezoneOffset: F.offsetPlus8, strain: 6.3, scoreState: .scored,
            updatedAt: F.iso("2026-09-12T15:31:00Z")
        )
        let closedRow = FeatureRow(cycle: closed, mainSleep: nil, recovery: nil, labels: [])
        #expect(closedRow.strain == 6.3)
    }

    @Test("Apple 字段原样透传，与 WHOOP 字段互不影响")
    func appleFieldsPassThrough() throws {
        let row = try FeatureRow(
            cycle: F.cycle93845(), mainSleep: sleep(), recovery: recovery(),
            steps: 8_412, walkingSpeed: 1.31, vo2Max: 41.2, standHours: 11.5,
            labels: []
        )
        #expect(row.steps == 8_412)
        #expect(row.walkingSpeed == 1.31)
        #expect(row.vo2Max == 41.2)
        #expect(row.standHours == 11.5)
        #expect(row.strain == 14.2)
        #expect(row.sleepRHR == 52)
    }

    @Test("噪声倍数：慢波 <30 分钟 ×4、校准期 ×4、叠加 ×16；30 分钟整不算不足；慢波未知按不足")
    func noiseMultipliers() throws {
        func row(slowWave: TimeInterval?, calibrating: Bool) throws -> FeatureRow {
            try FeatureRow(
                cycle: F.cycle93845(), mainSleep: sleep(slowWave: slowWave),
                recovery: recovery(calibrating: calibrating), labels: []
            )
        }
        let exactlyThirty = try row(slowWave: 1_800, calibrating: false)
        let short = try row(slowWave: 1_799, calibrating: false)
        let calibratingOnly = try row(slowWave: 1_800, calibrating: true)
        let both = try row(slowWave: 1_799, calibrating: true)
        let unknownSlowWave = try row(slowWave: nil, calibrating: false)
        #expect(exactlyThirty.hrvNoiseMultiplier == 1)
        #expect(short.hrvNoiseMultiplier == 4)
        #expect(calibratingOnly.hrvNoiseMultiplier == 4)
        #expect(both.hrvNoiseMultiplier == 16)
        #expect(unknownSlowWave.hrvNoiseMultiplier == 4)   // 慢波未知按不足处理
        // RHR 只受校准期影响
        #expect(short.rhrNoiseMultiplier == 1)
        #expect(calibratingOnly.rhrNoiseMultiplier == 4)
        #expect(both.rhrNoiseMultiplier == 4)
    }

    @Test("isDetectorEligible = isScored && !isCalibrating；detectorRow 对校准夜只清四个清晨字段、其余逐一相同，对合格夜是自身")
    func detectorEligibilityAndDetectorRow() throws {
        let scored = try FeatureRow(
            cycle: F.cycle93845(), mainSleep: F.mainSleep93845(), recovery: F.recovery93845(), labels: [.weekend]
        )
        let calibrating = try FeatureRow(
            cycle: F.cycle93845(), mainSleep: F.mainSleep93845(), recovery: recovery(calibrating: true), labels: [.weekend]
        )
        let unscored = try FeatureRow(cycle: F.cycle93845(), mainSleep: F.mainSleep93845(), recovery: nil, labels: [])
        #expect(scored.isDetectorEligible)
        #expect(!calibrating.isDetectorEligible)
        #expect(calibrating.isScored)                       // 冷启动门控仍按打分夜数
        #expect(!unscored.isDetectorEligible)

        #expect(scored.detectorRow == scored)
        let masked = calibrating.detectorRow
        #expect(masked.lnRMSSD == nil)
        #expect(masked.sleepRHR == nil)
        #expect(masked.spo2 == nil)
        #expect(masked.skinTemp == nil)
        #expect(masked.isCalibrating)
        #expect(masked.isScored)
        #expect(masked.labels == calibrating.labels)
        #expect(masked.totalSleepTime == calibrating.totalSleepTime)
        #expect(masked.remTime == calibrating.remTime)
        #expect(masked.slowWaveTime == calibrating.slowWaveTime)
        #expect(masked.respiratoryRate == calibrating.respiratoryRate)
        #expect(masked.sleepOnset == calibrating.sleepOnset)
        #expect(masked.sleepEnd == calibrating.sleepEnd)
        #expect(masked.strain == calibrating.strain)
        #expect(masked.cycleID == calibrating.cycleID)
        #expect(masked.cycleStart == calibrating.cycleStart)
        #expect(masked.timezoneOffset == calibrating.timezoneOffset)
        // 校准夜的原始行本身四字段非 nil（DLM 路径照常用它）
        #expect(calibrating.sleepRHR != nil)
        #expect(calibrating.rhrNoiseMultiplier == 4)
    }

    @Test("缺失占位行：没有任何观测，不算已打分，标签为空")
    func missingRowIsEmpty() throws {
        let start = try F.iso("2026-09-12T15:00:00Z")
        let row = FeatureRow.missing(cycleID: CycleID("gap-1"), cycleStart: start, timezoneOffset: 0)
        #expect(row.cycleID == CycleID("gap-1"))
        #expect(row.cycleStart == start)
        #expect(row.timezoneOffset == 0)
        #expect(row.isScored == false)
        #expect(row.isCalibrating == false)
        #expect(row.labels.isEmpty)
        #expect(row.lnRMSSD == nil)
        #expect(row.sleepRHR == nil)
        #expect(row.spo2 == nil)
        #expect(row.skinTemp == nil)
        #expect(row.totalSleepTime == nil)
        #expect(row.remTime == nil)
        #expect(row.slowWaveTime == nil)
        #expect(row.respiratoryRate == nil)
        #expect(row.sleepOnset == nil)
        #expect(row.sleepEnd == nil)
        #expect(row.strain == nil)
        #expect(row.steps == nil)
        #expect(row.walkingSpeed == nil)
        #expect(row.vo2Max == nil)
        #expect(row.standHours == nil)
        // 缺失行的 HRV 噪声倍数按慢波未知处理，不是 1
        #expect(row.hrvNoiseMultiplier == 4)
        #expect(row.rhrNoiseMultiplier == 1)
    }

    @Test("adding(labels:)：并集语义，其余字段逐一相同；加空集与加已有标签都不改变行")
    func addingLabelsIsUnionAndKeepsEverythingElse() throws {
        let base = try FeatureRow(
            cycle: F.cycle93845(), mainSleep: sleep(), recovery: recovery(),
            steps: 8_412, walkingSpeed: 1.31, vo2Max: 41.2, standHours: 11,
            labels: [.late]
        )
        let added = base.adding(labels: [.exogenous, .transientImmune])
        #expect(added.labels == [.late, .exogenous, .transientImmune])
        // 除标签外逐字段相同：把 added 的标签换回 base 的，两行必须相等
        let stripped = FeatureRow(
            cycleID: added.cycleID, cycleStart: added.cycleStart, timezoneOffset: added.timezoneOffset,
            labels: base.labels,
            lnRMSSD: added.lnRMSSD, sleepRHR: added.sleepRHR, spo2: added.spo2, skinTemp: added.skinTemp,
            isCalibrating: added.isCalibrating, isScored: added.isScored,
            totalSleepTime: added.totalSleepTime, remTime: added.remTime, slowWaveTime: added.slowWaveTime,
            respiratoryRate: added.respiratoryRate, sleepOnset: added.sleepOnset, sleepEnd: added.sleepEnd,
            strain: added.strain, steps: added.steps, walkingSpeed: added.walkingSpeed,
            vo2Max: added.vo2Max, standHours: added.standHours
        )
        #expect(stripped == base)
        // 原行不变（值语义）
        #expect(base.labels == [.late])
        // 空集与已有标签：恒等
        #expect(base.adding(labels: []) == base)
        #expect(base.adding(labels: [.late]) == base)
        // 与逐步追加等价
        #expect(base.adding(labels: [.exogenous]).adding(labels: [.transientImmune]) == added)
    }

    @Test("Codable 往返后相等：含标签集合、全部可选字段与全空的占位行")
    func codableRoundTrip() throws {
        let full = try FeatureRow(
            cycle: F.cycle93845(), mainSleep: sleep(), recovery: recovery(),
            steps: 8_412, walkingSpeed: 1.31, vo2Max: 41.2, standHours: 11,
            labels: [.travel, .late]
        )
        let missing = try FeatureRow.missing(
            cycleID: CycleID("gap-1"), cycleStart: F.iso("2026-09-12T15:00:00Z"), timezoneOffset: -5 * 3600
        )
        for row in [full, missing] {
            let data = try JSONEncoder().encode(row)
            let decoded = try JSONDecoder().decode(FeatureRow.self, from: data)
            #expect(decoded == row)
        }
        // 往返不是恒真：两行本身不同
        #expect(full != missing)
        #expect(full.labels == [.travel, .late])
    }

    @Test("Encoding writes the labels sorted by raw value: equal rows give equal bytes whatever order their set iterates in (29 October 2026)")
    func encodesLabelsSorted() throws {
        // The same labels, inserted in reverse into a set with spare capacity: equal sets that iterate in different orders.
        var wide = Set<ContextLabel>(minimumCapacity: 64)
        for label in ContextLabel.allCases.reversed() { wide.insert(label) }
        let row = try FeatureRow(cycle: F.cycle93845(), mainSleep: sleep(), recovery: recovery(), labels: Set(ContextLabel.allCases))
        let same = try FeatureRow(cycle: F.cycle93845(), mainSleep: sleep(), recovery: recovery(), labels: wide)
        #expect(row == same)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(row)
        #expect(try encoder.encode(same) == data)
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(object["labels"] as? [String] == ContextLabel.allCases.map(\.rawValue).sorted())
        #expect(try JSONDecoder().decode(FeatureRow.self, from: data) == row)
    }

    @Test("阶段 4 Task 3：isWorkday 往返、没有这个键的旧 JSON 解出 nil；adding / detectorRow / withWorkday 都带着它")
    func isWorkdayCodableAndCarriedThroughCopies() throws {
        let base = try FeatureRow(
            cycle: F.cycle93845(), mainSleep: sleep(), recovery: recovery(calibrating: true),
            steps: 8_412, labels: [.late], isWorkday: false
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        #expect(try JSONDecoder().decode(FeatureRow.self, from: encoder.encode(base)) == base)
        // 2.3.0 编码的行（没有 isWorkday 键）：nil = 旧规则。
        let legacy = base.withWorkday(nil)
        let legacyJSON = try encoder.encode(legacy)
        #expect(!String(decoding: legacyJSON, as: UTF8.self).contains("isWorkday"))
        #expect(try JSONDecoder().decode(FeatureRow.self, from: legacyJSON).isWorkday == nil)
        // 副本：并标签、检测器视图（校准夜）、换 isWorkday 都不丢这个字段。
        #expect(base.adding(labels: [.weekend]).isWorkday == false)
        #expect(base.detectorRow.isWorkday == false)
        #expect(base.detectorRow != base)
        #expect(base.withWorkday(true).isWorkday == true)
        #expect(base.withWorkday(true).withWorkday(false) == base)
        #expect(FeatureRow.missing(
            cycleID: CycleID("gap"), cycleStart: try F.iso("2026-09-12T15:00:00Z"), timezoneOffset: 0, isWorkday: true
        ).isWorkday == true)
    }

    @Test("阶段 4 Task 4：hardwareChanged 缺省 false、往返相等、没有这个键的 2.4.0 JSON 解出 false；adding / detectorRow / withWorkday 都带着它")
    func hardwareChangedCodableAndCarriedThroughCopies() throws {
        let plain = try FeatureRow(
            cycle: F.cycle93845(), mainSleep: sleep(), recovery: recovery(calibrating: true),
            steps: 8_412, labels: [.late], isWorkday: true
        )
        #expect(plain.hardwareChanged == false)
        #expect(FeatureRow.missing(
            cycleID: CycleID("gap"), cycleStart: try F.iso("2026-09-12T15:00:00Z"), timezoneOffset: 0
        ).hardwareChanged == false)
        let marked = plain.withHardwareChanged(true)
        #expect(marked.hardwareChanged)
        #expect(marked.withHardwareChanged(false) == plain)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        #expect(try JSONDecoder().decode(FeatureRow.self, from: encoder.encode(marked)) == marked)
        #expect(try JSONDecoder().decode(FeatureRow.self, from: encoder.encode(plain)) == plain)
        // 2.4.0 编码的行没有 hardwareChanged 键：解出 false，其余字段不变。
        var legacy = try #require(JSONSerialization.jsonObject(with: encoder.encode(marked)) as? [String: Any])
        legacy["hardwareChanged"] = nil
        let legacyData = try JSONSerialization.data(withJSONObject: legacy, options: [.sortedKeys])
        #expect(try JSONDecoder().decode(FeatureRow.self, from: legacyData) == plain)

        // 副本：并标签、检测器视图（校准夜）、换 isWorkday 都不丢这个字段。
        #expect(marked.adding(labels: [.weekend]).hardwareChanged)
        #expect(marked.detectorRow.hardwareChanged)
        #expect(marked.withWorkday(false).hardwareChanged)
    }

    @Test("夜间锚点（R-1-13）：跨午夜的两个入睡时刻落在同一个当地日，不同夜的锚点互不相同")
    func nightAnchorGroupsMidnightCrossingOnsets() throws {
        let calendar = Calendar.deterministic(offset: F.offsetPlus8)

        // 本地 2026-09-12（周六）23:00 与 2026-09-13（周日）00:30 入睡：同一个"周六夜"
        let saturdayLate = FeatureRow.missing(
            cycleID: CycleID("a"), cycleStart: try F.iso("2026-09-12T15:00:00Z"), timezoneOffset: F.offsetPlus8
        )
        let sundayEarly = FeatureRow.missing(
            cycleID: CycleID("b"), cycleStart: try F.iso("2026-09-12T16:30:00Z"), timezoneOffset: F.offsetPlus8
        )
        #expect(saturdayLate.nightAnchorDate(calendar: calendar) == sundayEarly.nightAnchorDate(calendar: calendar))

        // 本地 2026-09-10（周四）23:30 与 2026-09-11（周五）00:30 入睡：同一个"周四夜"
        let thursdayLate = FeatureRow.missing(
            cycleID: CycleID("c"), cycleStart: try F.iso("2026-09-10T15:30:00Z"), timezoneOffset: F.offsetPlus8
        )
        let fridayEarly = FeatureRow.missing(
            cycleID: CycleID("d"), cycleStart: try F.iso("2026-09-10T16:30:00Z"), timezoneOffset: F.offsetPlus8
        )
        #expect(thursdayLate.nightAnchorDate(calendar: calendar) == fridayEarly.nightAnchorDate(calendar: calendar))

        // 两组不是巧合全等：周六夜与周四夜的锚点必须是不同的日子
        #expect(saturdayLate.nightAnchorDate(calendar: calendar) != thursdayLate.nightAnchorDate(calendar: calendar))
    }
}
