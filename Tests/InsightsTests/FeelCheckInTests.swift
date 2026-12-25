import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// 感觉打卡（Task 22，裁定 R-P7-40）：时段、同时段覆盖、与今晨显示档的一致性、滚动一致率与 Wilson 区间、预报标签的取值。
@Suite("感觉打卡：时段、一致性映射、统计门与 Wilson 区间")
struct FeelCheckInTests {

    /// 当地 2026-09-25 的 `hour` 点（时区偏移 `offset`）。
    static func at(hour: Double, day: Int = 25, offset: TimeInterval = 8 * 3_600) -> Date {
        let midnightUTC = TimeInterval(LocalDay(year: 2026, month: 9, day: day).dayNumber) * 86_400
        return Date(timeIntervalSince1970: midnightUTC - offset + hour * 3_600)
    }

    static func checkIn(
        hour: Double, day: Int = 25, feel: Int = 3, energy: Int? = nil, offset: TimeInterval = 8 * 3_600
    ) -> FeelCheckIn {
        let recordedAt = at(hour: hour, day: day, offset: offset)
        return FeelCheckIn(
            id: "feel.\(Int(recordedAt.timeIntervalSince1970))", recordedAt: recordedAt, timezoneOffset: offset,
            slot: FeelCheckInRules.slot(recordedAt: recordedAt, timezoneOffset: offset), feel: feel, energy: energy, entry: .app
        )
    }

    @Test("时段划分：当地 < 12:00 早、< 18:00 午、其余晚（按打卡自己的时区）")
    func slots() {
        #expect(FeelCheckInRules.slot(recordedAt: Self.at(hour: 0), timezoneOffset: 8 * 3_600) == .morning)
        #expect(FeelCheckInRules.slot(recordedAt: Self.at(hour: 11.99), timezoneOffset: 8 * 3_600) == .morning)
        #expect(FeelCheckInRules.slot(recordedAt: Self.at(hour: 12), timezoneOffset: 8 * 3_600) == .afternoon)
        #expect(FeelCheckInRules.slot(recordedAt: Self.at(hour: 17.99), timezoneOffset: 8 * 3_600) == .afternoon)
        #expect(FeelCheckInRules.slot(recordedAt: Self.at(hour: 18), timezoneOffset: 8 * 3_600) == .evening)
        #expect(FeelCheckInRules.slot(recordedAt: Self.at(hour: 23.9), timezoneOffset: 8 * 3_600) == .evening)
        // 同一时刻在 −7 h 的时区里是前一天 17:00（午）。
        #expect(FeelCheckInRules.slot(recordedAt: Self.at(hour: 8), timezoneOffset: -7 * 3_600) == .afternoon)
        #expect(FeelCheckInRules.localDay(of: Self.checkIn(hour: 8)) == LocalDay(year: 2026, month: 9, day: 25))
    }

    /// 一份报告：主睡眠 `sleepStartHour`（9 月 24 日 0 点起算的小时，+08:00）起睡 8 小时，周期同时开始。
    static func report(sleepStartHour: Double) -> DailyReport {
        let offset: TimeInterval = 8 * 3_600
        let start = at(hour: sleepStartHour, day: 24, offset: offset)
        let cycle = CycleRecord(
            cycleID: CycleID("c1"), start: start, end: nil, timezoneOffset: offset, strain: nil, scoreState: .pendingScore, updatedAt: start
        )
        let sleep = SleepRecord(
            sleepID: SleepID("s1"), start: start, end: start.addingTimeInterval(8 * 3_600), timezoneOffset: offset, isNap: false,
            scoreState: .scored, totalSleepTime: 7 * 3_600, remTime: 5_400, slowWaveTime: 5_400, awakeTime: 1_800,
            respiratoryRate: 14.5, sleepNeeded: 28_800, updatedAt: start
        )
        let inputs = ReportFixtures.inputs(mainSleep: sleep, generatedAt: sleep.end.addingTimeInterval(1_800))
        return DailyReportBuilder.build(ReportInputs(
            settlementKind: inputs.settlementKind, generatedAt: inputs.generatedAt, versions: inputs.versions,
            row: FeatureRow(cycle: cycle, mainSleep: sleep, recovery: ReportFixtures.recovery(), labels: []), output: inputs.output,
            mainSleep: sleep, apple: inputs.apple, isAgeCalibrating: false, validHRVNights: 60, validNightsInWeek: 7
        ))
    }

    @Test("醒来日 = 主睡眠结束的当地日（风险名单审查第 8 条）：夜班 13:00 → 21:00 醒在同一天，当晚 21:30 的打卡挂上、次日早上的不挂；正常作息 = 夜锚点 + 1；旧报告没有醒来日退回夜锚点 + 1")
    func wakeDayFollowsMainSleep() {
        // 夜班：9 月 25 日 13:00 睡、21:00 醒；夜锚点（周期开始 − 12 h）是 9 月 25 日，「+ 1」会错成 26 日。
        let shift = Self.report(sleepStartHour: 24 + 13)
        #expect(shift.day == LocalDay(year: 2026, month: 9, day: 25))
        #expect(shift.wakeDay == LocalDay(year: 2026, month: 9, day: 25))
        let evening = Self.checkIn(hour: 21.5, day: 25, feel: 2)
        let nextMorning = Self.checkIn(hour: 8, day: 26, feel: 5)
        #expect(FeelCheckInRules.checkIns(for: shift, in: [evening, nextMorning]) == [evening])
        // 正常作息：9 月 24 日 23:00 睡、25 日 07:00 醒 → 醒来日 25 日 = 夜锚点 24 日 + 1。
        let regular = Self.report(sleepStartHour: 23)
        #expect(regular.day == LocalDay(year: 2026, month: 9, day: 24) && regular.wakeDay == LocalDay(year: 2026, month: 9, day: 25))
        #expect(FeelCheckInRules.checkIns(for: regular, in: [Self.checkIn(hour: 8), nextMorning]) == [Self.checkIn(hour: 8)])
        // 旧报告（这个字段加上之前落的）：退回夜锚点 + 1；补齐与修订都带着醒来日。
        let legacy = DailyReport(
            cycleID: shift.cycleID, day: shift.day, generatedAt: shift.generatedAt, versions: shift.versions,
            settlementKind: shift.settlementKind, coverage: shift.coverage, baseline: shift.baseline, confidence: shift.confidence,
            haze: shift.haze, readiness: shift.readiness, offSignal: shift.offSignal, bodyAge: nil, action: nil, feel: nil, dataNotes: [],
            revision: nil
        )
        #expect(legacy.effectiveWakeDay == LocalDay(year: 2026, month: 9, day: 26))
        #expect(shift.enriched(bodyAge: nil, action: nil, feel: nil, dataNotes: [], actionVersion: "1.0.0").wakeDay == shift.wakeDay)
    }

    @Test("覆盖：同一当地日同一时段后写覆盖前写（按时刻取最后一条）；不同时段、不同日各留一条")
    func sameSlotOverrides() {
        let first = Self.checkIn(hour: 7, feel: 2)
        let second = Self.checkIn(hour: 9, feel: 4)
        let afternoon = Self.checkIn(hour: 13, feel: 3)
        let yesterday = Self.checkIn(hour: 8, day: 24, feel: 5)
        let effective = FeelCheckInRules.effective([second, afternoon, first, yesterday])
        #expect(effective == [yesterday, second, afternoon])
    }

    @Test("一致性映射（3 × 4 表驱动）：感觉 {1,2} 低、3 中、{4,5} 高；Recover / Care 低、Steady 中、Go 高；相同或相邻 → 一致，低对高 → 更好 / 更差")
    func agreementTable() {
        let expected: [StatusTier: [FeelAgreement]] = [
            .recover: [.agrees, .agrees, .agrees, .feelsBetterThanData, .feelsBetterThanData],
            .care: [.agrees, .agrees, .agrees, .feelsBetterThanData, .feelsBetterThanData],
            .steady: [.agrees, .agrees, .agrees, .agrees, .agrees],
            .go: [.feelsWorseThanData, .feelsWorseThanData, .agrees, .agrees, .agrees],
        ]
        for tier in StatusTier.allCases {
            #expect((1...5).map { FeelAgreementClassifier.classify(feel: $0, displayTier: tier) } == expected[tier], "\(tier)")
        }
        #expect(FeelAgreementClassifier.band(feel: 0) == nil && FeelAgreementClassifier.band(feel: 6) == nil)
    }

    @Test("noData：今天没有显示档（haze 全）→ noData")
    func noData() {
        for feel in 1...5 {
            #expect(FeelAgreementClassifier.classify(feel: feel, displayTier: nil) == .noData)
        }
    }

    @Test("当天的感觉摘要：最新一条是午 / 晚也照给，但一致性只用早上的打卡；当天没有早上打卡 → noData")
    func summaryUsesMorningOnly() {
        let morning = Self.checkIn(hour: 8, feel: 1)
        let evening = Self.checkIn(hour: 20, feel: 5)
        let summary = FeelCheckInRules.summary(checkIns: [morning, evening], displayTier: .go)
        #expect(summary == FeelSummary(latest: evening, agreement: .feelsWorseThanData))
        #expect(FeelCheckInRules.summary(checkIns: [evening], displayTier: .go) == FeelSummary(latest: evening, agreement: .noData))
        #expect(FeelCheckInRules.summary(checkIns: [], displayTier: .go) == nil)
    }

    @Test("统计：可比的早上打卡 < 20 条不出；noData 不进分母；只取最近 60 条")
    func statsGate() {
        #expect(FeelAgreementStats.compute(Array(repeating: .agrees, count: 19)) == nil)
        #expect(FeelAgreementStats.compute(Array(repeating: .agrees, count: 19) + Array(repeating: .noData, count: 10)) == nil)
        let twenty = FeelAgreementStats.compute(Array(repeating: FeelAgreement.agrees, count: 15) + Array(repeating: .feelsWorseThanData, count: 5))
        #expect(twenty?.count == 20 && twenty?.agreeRate == 0.75 && twenty?.worseRate == 0.25 && twenty?.betterRate == 0)
        // 前 30 条都「更好」、后 60 条都一致：只看最近 60 条 → 一致率 1。
        let windowed = FeelAgreementStats.compute(Array(repeating: FeelAgreement.feelsBetterThanData, count: 30) + Array(repeating: .agrees, count: 60))
        #expect(windowed?.count == 60 && windowed?.agreeRate == 1 && windowed?.betterRate == 0)
    }

    @Test("Wilson 95% 区间：15 / 20 → [0.531, 0.888]；0 / 20 与 20 / 20 不越界")
    func wilson() throws {
        let interval = FeelAgreementStats.wilson(successes: 15, trials: 20)
        #expect(abs(interval.lowerBound - 0.531_3) < 1e-3 && abs(interval.upperBound - 0.888_1) < 1e-3)
        let none = FeelAgreementStats.wilson(successes: 0, trials: 20)
        #expect(none.lowerBound == 0 && none.upperBound > 0.15 && none.upperBound < 0.17)
        let all = FeelAgreementStats.wilson(successes: 20, trials: 20)
        #expect(all.upperBound == 1 && all.lowerBound > 0.83 && all.lowerBound < 0.85)
        let stats = try #require(FeelAgreementStats.compute(Array(repeating: FeelAgreement.agrees, count: 15) + Array(repeating: .feelsBetterThanData, count: 5)))
        #expect(stats.agreeInterval95 == FeelAgreementStats.wilson(successes: 15, trials: 20))
    }

    @Test("取值：感觉与精力都要在 1…5，超出被拒")
    func validation() {
        #expect(FeelCheckInRules.isValid(feel: 1, energy: nil) && FeelCheckInRules.isValid(feel: 5, energy: 5))
        #expect(!FeelCheckInRules.isValid(feel: 0, energy: nil) && !FeelCheckInRules.isValid(feel: 6, energy: nil))
        #expect(!FeelCheckInRules.isValid(feel: 3, energy: 0) && !FeelCheckInRules.isValid(feel: 3, energy: 6))
    }

    @Test("句子：一致性四态与统计句两种语言齐全、过三张禁用表、中英占位符相同、没有数字")
    func feelCopy() {
        let entries = ReportRenderer.catalog().filter { $0.key.hasPrefix("feel.") }
        #expect(entries.count >= FeelAgreement.allCases.count + 1)
        for agreement in FeelAgreement.allCases {
            #expect(entries.contains { $0.key == "feel.agreement." + agreement.rawValue })
        }
        for entry in entries {
            #expect(CopyRules.placeholders(in: entry.copy.en) == CopyRules.placeholders(in: entry.copy.zhHans), "\(entry.key)")
            for language in CopyLanguage.allCases {
                let text = entry.copy.text(language)
                #expect(CopyRules.forbiddenHits(in: text, language: language, lists: CopyRules.allLists).isEmpty, "\(entry.key)")
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(text), "\(entry.key)")
            }
        }
    }

    // MARK: - Typed energy record (31 October 2026, LP6 protocol section 11)

    /// A check-in as the service records it now: both questions (v1), the surface, the exposure.
    static func typed(exposure: CheckInExposure?, energy: Int? = 2, entry: CheckInEntry = .app) -> FeelCheckIn {
        let recordedAt = at(hour: 10)
        return FeelCheckIn(
            id: "feel.\(Int(recordedAt.timeIntervalSince1970))", recordedAt: recordedAt, timezoneOffset: 8 * 3_600, slot: .morning, feel: 4,
            energy: energy, entry: entry, feelQuestion: InsightsConstants.CheckIn.feelQuestion,
            energyQuestion: InsightsConstants.CheckIn.energyQuestion, exposure: exposure
        )
    }

    static let exposure = CheckInExposure(
        shownAt: at(hour: 10).addingTimeInterval(-31.5), sky: .rain, spirit: .drained, snapshotGeneratedAt: at(hour: 9.9),
        sceneVersion: "3.9.0"
    )

    @Test("Typed record: questions, surface and exposure round-trip; a blank sky, line art and every surface too")
    func typedRecordRoundTrips() throws {
        let lineArt = CheckInExposure(shownAt: Self.at(hour: 10), sky: nil, spirit: .steady, snapshotGeneratedAt: nil, sceneVersion: "3.9.0")
        var variants: [FeelCheckIn] = [Self.typed(exposure: Self.exposure), Self.typed(exposure: lineArt), Self.typed(exposure: nil, energy: nil)]
        variants += CheckInEntry.allCases.map { Self.typed(exposure: Self.exposure, entry: $0) }
        for checkIn in variants {
            let data = try CanonicalJSON.encode(checkIn)
            #expect(try CanonicalJSON.decode(FeelCheckIn.self, from: data) == checkIn)
        }
        let text = String(decoding: try CanonicalJSON.encode(Self.typed(exposure: Self.exposure)), as: UTF8.self)
        #expect(text.contains(#""energyQuestion":{"id":"checkIn.energy","version":2}"#))
        #expect(text.contains(#""feelQuestion":{"id":"checkIn.feel","version":2}"#))
        #expect(text.contains(#""sky":"rain""#) && text.contains(#""spirit":"drained""#))
        // A blank sky and line art leave their keys out (nil), the exposure itself stays.
        let blank = String(decoding: try CanonicalJSON.encode(Self.typed(exposure: lineArt)), as: UTF8.self)
        #expect(blank.contains(#""exposure":{"#) && !blank.contains(#""sky""#) && !blank.contains("snapshotGeneratedAt"))
        #expect(CheckInExposure.Sky.allCases.map(\.rawValue) == ["clear", "cloudy", "rain"])
        #expect(CheckInExposure.Spirit.allCases.map(\.rawValue) == ["high", "steady", "low", "drained"])
        // Version 2 since 25 December 2026 (D-UI-25): both scales got words of their own.
        #expect(InsightsConstants.CheckIn.energyQuestion == CheckInQuestion(id: "checkIn.energy", version: 2))
        #expect(InsightsConstants.CheckIn.feelQuestion == CheckInQuestion(id: "checkIn.feel", version: 2))
    }

    @Test("Old payloads: a check-in stored before 31 October 2026 decodes with questions and exposure not recorded, and keeps its bytes")
    func oldPayloadsDecode() throws {
        // The exact bytes the service wrote before (synthesized Codable, sorted keys).
        let old = #"{"energy":3,"entry":"widget","feel":4,"id":"feel.1790000000","recordedAt":1790000000,"slot":"morning","timezoneOffset":-28800}"#
        let decoded = try CanonicalJSON.decode(FeelCheckIn.self, from: Data(old.utf8))
        #expect(decoded.feelQuestion == nil && decoded.energyQuestion == nil && decoded.exposure == nil && decoded.context == nil)
        #expect(decoded.energy == 3 && decoded.entry == .widget)
        #expect(String(decoding: try CanonicalJSON.encode(decoded), as: UTF8.self) == old, "nil adds no key: old bytes unchanged")
        // A daily report embedding a check-in keeps its bytes too; with the new fields it round-trips.
        let summary = FeelSummary(latest: decoded, agreement: .agrees)
        #expect(!String(decoding: try CanonicalJSON.encode(summary), as: UTF8.self).contains("exposure"))
        let typedSummary = FeelSummary(latest: Self.typed(exposure: Self.exposure), agreement: .agrees)
        #expect(try CanonicalJSON.decode(FeelSummary.self, from: CanonicalJSON.encode(typedSummary)) == typedSummary)
    }

    @Test("Context (EV-2): round-trips with its keys; unknown steps and no workout leave their keys out; unread workouts drop the minutes; nil adds no key")
    func contextRoundTrips() throws {
        let base = Self.typed(exposure: Self.exposure)
        func with(_ context: CheckInContext?) -> FeelCheckIn {
            FeelCheckIn(
                id: base.id, recordedAt: base.recordedAt, timezoneOffset: base.timezoneOffset, slot: base.slot, feel: base.feel,
                energy: base.energy, entry: base.entry, feelQuestion: base.feelQuestion, energyQuestion: base.energyQuestion,
                exposure: base.exposure, context: context
            )
        }
        let walked = CheckInContext(stepsBefore: 412, minutesSinceWorkoutEnd: 35, workoutsRead: true)
        let still = CheckInContext(stepsBefore: 0, minutesSinceWorkoutEnd: nil, workoutsRead: true)
        let unread = CheckInContext(stepsBefore: nil, minutesSinceWorkoutEnd: 20, workoutsRead: false)
        for context in [walked, still, unread] {
            let checkIn = with(context)
            #expect(try CanonicalJSON.decode(FeelCheckIn.self, from: CanonicalJSON.encode(checkIn)) == checkIn)
        }
        let text = String(decoding: try CanonicalJSON.encode(with(walked)), as: UTF8.self)
        #expect(text.contains(#""context":{"minutesSinceWorkoutEnd":35,"stepsBefore":412,"workoutsRead":true}"#))
        let unreadText = String(decoding: try CanonicalJSON.encode(with(unread)), as: UTF8.self)
        #expect(unreadText.contains(#""context":{"workoutsRead":false}"#), "unknown steps and unread workouts leave only the flag")
        #expect(unread.minutesSinceWorkoutEnd == nil)
        #expect(try CanonicalJSON.encode(with(nil)) == CanonicalJSON.encode(base), "no context: the bytes of a check-in without it")
    }

    @Test("确定性与编码：同一组打卡两次整理逐位相同；FeelCheckIn 事件 CanonicalJSON 往返")
    func determinismAndCoding() throws {
        let list = [Self.checkIn(hour: 9, feel: 4), Self.checkIn(hour: 7, feel: 2, energy: 3), Self.checkIn(hour: 21)]
        #expect(FeelCheckInRules.effective(list) == FeelCheckInRules.effective(list.reversed()))
        let data = try CanonicalJSON.encode(list[1])
        #expect(try CanonicalJSON.decode(FeelCheckIn.self, from: data) == list[1])
        #expect(FeelCheckIn.eventKind == "feelCheckIn")
    }
}
