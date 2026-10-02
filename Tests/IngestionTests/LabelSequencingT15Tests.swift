import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// 阶段 7 Task 15（裁定 R-P7-24、R-P7-25、R-P7-H8）：序列器的 CLOCK_SHIFT 与 FEELING_UNWELL、`AltitudeDetector` 的起段 / 续段 / 结束规则。
@Suite("标签序列：时钟拨动、身体不适、高原（阶段 7 Task 15）")
struct LabelSequencingT15Tests {

    private static let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)

    private func run(
        _ set: EngineFixtures.DaySet, clockShift: Bool = false, unwellTags: [UserStateTag] = [], today: Date? = nil
    ) -> [CycleID: Set<ContextLabel>] {
        let rows = FeatureRowBuilder.rows(cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, appleDailies: [:], labels: [:])
        return ContextLabelSequencer.labels(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, rows: rows, clockShift: clockShift,
            unwellTags: unwellTags, today: today
        )
    }

    @Test("CLOCK_SHIFT：偏移 +1 小时那一夜起 3 夜；不开时不打；+2 小时是 TRAVEL；缺掉的周期照样消耗一夜")
    func clockShift() {
        let set = EngineFixtures.consecutiveDays(12, offset: { $0 >= 5 ? 3_600 : 0 })
        let on = run(set, clockShift: true)
        let shifted = (0..<12).filter { on[CycleID("\($0 + 1)")]?.contains(.clockShift) == true }
        #expect(shifted == [5, 6, 7])
        #expect(run(set).values.allSatisfy { !$0.contains(.clockShift) }, "不开时不打（T15 之前的口径）")
        let travel = run(EngineFixtures.consecutiveDays(12, offset: { $0 >= 5 ? 7_200 : 0 }), clockShift: true)
        #expect(travel.values.allSatisfy { !$0.contains(.clockShift) })
        #expect(travel[CycleID("6")]?.contains(.travel) == true)
        // 第 6 天缺周期：拨动在第 5 天，第 6 天（占位）消耗一夜，第 7 天仍在 3 夜里，第 8 天不在。
        var gap = EngineFixtures.consecutiveDays(5, offset: { _ in 0 })
        gap.append(EngineFixtures.consecutiveDays(1, from: 5, offset: { _ in 3_600 }))
        gap.append(EngineFixtures.consecutiveDays(5, from: 7, offset: { _ in 3_600 }))
        let gapped = run(gap, clockShift: true)
        #expect(gapped[CycleID("6")]?.contains(.clockShift) == true)
        #expect(gapped[CycleID("8")]?.contains(.clockShift) == true)
        #expect(gapped[CycleID("9")]?.contains(.clockShift) == false)
    }

    @Test("FEELING_UNWELL：标签覆盖的夜（锚点日两端都含）；进行中的标签收到今天；没有标签不打")
    func feelingUnwell() {
        let set = EngineFixtures.consecutiveDays(20)
        let tag = UserStateTag(
            id: "t", kind: .feelingUnwell, firstDay: EngineFixtures.date(day: 4), lastDay: EngineFixtures.date(day: 6),
            createdAt: EngineFixtures.date(day: 4), source: .userTag
        )
        let labelled = run(set, unwellTags: [tag])
        let unwell = (0..<20).filter { labelled[CycleID("\($0 + 1)")]?.contains(.feelingUnwell) == true }
        #expect(unwell == [4, 5, 6])
        let open = UserStateTag(
            id: "o", kind: .feelingUnwell, firstDay: EngineFixtures.date(day: 10), lastDay: nil, createdAt: EngineFixtures.date(day: 10),
            source: .importedJournal
        )
        let ongoing = run(set, unwellTags: [open], today: EngineFixtures.date(day: 12))
        let openNights = (0..<20).filter { ongoing[CycleID("\($0 + 1)")]?.contains(.feelingUnwell) == true }
        #expect(openNights == [10, 11, 12])
        #expect(run(set).values.allSatisfy { !$0.contains(.feelingUnwell) })
    }

    // MARK: - ALTITUDE

    /// 一夜：SpO₂ 与睡眠 RHR 按天给，其余照常；前 60 夜有小幅确定性起伏（基线要有刻度）。
    private func rows(count: Int, spo2: (Int) -> Double?, rhr: (Int) -> Double) -> [FeatureRow] {
        let wobble = [-0.4, 0.3, -0.1, 0.2, 0.0, -0.3, 0.4]
        let rhrWobble = [-1.0, 0.5, 1.0, -0.5, 0.0, 0.8, -0.8]
        return (0..<count).map { day in
            FeatureRow(
                cycleID: CycleID("c\(day)"), cycleStart: Date(timeIntervalSince1970: TimeInterval(day) * 86_400 + 23 * 3_600),
                timezoneOffset: 0, labels: [], lnRMSSD: 4.2 + wobble[day % 7] * 0.1, sleepRHR: rhr(day) + rhrWobble[day % 7],
                spo2: spo2(day).map { $0 + wobble[day % 7] }, skinTemp: 33.4 + wobble[day % 7] * 0.1, isCalibrating: false, isScored: true,
                totalSleepTime: 27_000, remTime: 5_400, slowWaveTime: 4_800, respiratoryRate: 14.2 + wobble[day % 7] * 0.2,
                sleepOnset: nil, sleepEnd: nil, strain: 10, steps: 8_000, walkingSpeed: 1.3, vo2Max: nil, standHours: 11
            )
        }
    }

    private func altitudeNights(_ rows: [FeatureRow], _ settings: AltitudeSettings) -> [Int] {
        AltitudeDetector.nights(rows: rows, profile: Self.profile, settings: settings)
    }

    @Test("起段与续段：第 60–64 夜 SpO₂ 降约 4.5、RHR 升 8 → 从第 60 夜起打；第 65 夜降幅 1 仍打（回落后再 1 夜），之后不打")
    func altitudeSegment() {
        let trip = rows(count: 90, spo2: { (60...64).contains($0) ? 92.0 : ($0 == 65 ? 95.5 : 96.5) }, rhr: { (60...64).contains($0) ? 60 : 52 })
        for settings in AltitudeSettings.grid {
            #expect(altitudeNights(trip, settings) == Array(60...65), "\(settings.label)")
            // 起段的 K 行在第 60 + K − 1 行才知道；续段的行当夜知道。
            let known = AltitudeDetector.events(rows: trip, profile: Self.profile, settings: settings).map { $0.knownAt }
            let trigger = 60 + settings.consecutiveNights - 1
            let expected = (60...65).map { max($0, trigger) }
            #expect(known == expected, "\(settings.label)")
            // 前缀一致：只用前 trigger 行跑，打上的就是 knownAt ≤ trigger 的那些。
            let prefix = AltitudeDetector.nights(rows: Array(trip[...trigger]), profile: Self.profile, settings: settings)
            #expect(prefix == Array(60...trigger))
        }
    }

    @Test("只一夜合格不起段；不可判（缺 SpO₂）的夜跳过、段内不打也不结束段；RHR 没抬高不起段")
    func altitudeRules() {
        let single = rows(count: 90, spo2: { $0 == 60 ? 92.0 : 96.5 }, rhr: { $0 == 60 ? 60 : 52 })
        #expect(altitudeNights(single, AltitudeSettings(spo2Drop: 3, consecutiveNights: 2, rhrZ: 0.5)).isEmpty)
        let gap = rows(
            count: 90, spo2: { day in day == 62 ? nil : ((60...64).contains(day) ? 92.0 : (day == 65 ? 95.5 : 96.5)) },
            rhr: { (60...64).contains($0) ? 60 : 52 }
        )
        #expect(altitudeNights(gap, AltitudeSettings(spo2Drop: 3, consecutiveNights: 2, rhrZ: 0.5)) == [60, 61, 63, 64, 65])
        let calm = rows(count: 90, spo2: { (60...64).contains($0) ? 92.0 : 96.5 }, rhr: { _ in 52 })
        #expect(altitudeNights(calm, AltitudeSettings(spo2Drop: 3, consecutiveNights: 2, rhrZ: 1)).isEmpty)
        #expect(AltitudeDetector.labeling(rows: calm, profile: Self.profile, settings: nil) == calm)
    }

    @Test("网格：预注册八格、互不相同；严格次序 D、K、R 依次；生产 = T15₀（打 CLOCK_SHIFT 与 FEELING_UNWELL、不打 ALTITUDE，W3 判定）")
    func grid() {
        let grid = AltitudeSettings.grid
        #expect(grid.count == 8 && Set(grid).count == 8)
        #expect(grid == grid.sorted())
        #expect(grid.max() == AltitudeSettings(spo2Drop: 4, consecutiveNights: 3, rhrZ: 1))
        #expect(LabelSettings.production == .withoutAltitude && LabelSettings.legacy.altitude == nil)
        #expect(!LabelSettings.legacy.clockShift && !LabelSettings.legacy.feelingUnwell)
        #expect(LabelSettings.withoutAltitude.clockShift && LabelSettings.withoutAltitude.feelingUnwell)
    }
}
