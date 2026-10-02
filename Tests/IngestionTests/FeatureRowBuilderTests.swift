import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

@Suite("特征行构建")
struct FeatureRowBuilderTests {

    private func build(
        _ set: EngineFixtures.DaySet,
        appleDailies: [CycleID: AppleDailyRecord] = [:],
        labels: [CycleID: Set<ContextLabel>] = [:]
    ) -> [FeatureRow] {
        FeatureRowBuilder.rows(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries,
            appleDailies: appleDailies, labels: labels
        )
    }

    private func bareCycle(_ id: String, start: Date, end: Date?, offset: TimeInterval = 0) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id), start: start, end: end, timezoneOffset: offset,
            strain: 10, scoreState: .scored, updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    @Test("三个周期中间空一天：产出 4 行，第 3 行是占位")
    func missingDayBecomesPlaceholderRow() {
        var set = EngineFixtures.consecutiveDays(2)                 // 第 0、1 天
        set.append(EngineFixtures.consecutiveDays(1, from: 3))      // 第 3 天，第 2 天缺
        let rows = build(set)

        #expect(rows.count == 4)
        #expect(rows.map(\.cycleID.rawValue) == ["1", "2", "missing-2026-09-03", "4"])
        // 占位 = 前一周期开始 + 24 小时（第 2 天 23:00Z），沿用前一周期的时区，没有任何观测。
        // isWorkday（阶段 4 Task 3）：夜锚点日 2026-09-03 是周四，缺省只判星期 → 工作日。
        #expect(rows[2] == FeatureRow.missing(
            cycleID: CycleID("missing-2026-09-03"),
            cycleStart: EngineFixtures.date(day: 2, hour: 23),
            timezoneOffset: 0,
            isWorkday: true
        ))
        #expect(rows[3].isScored)
        #expect(rows[3].sleepOnset == EngineFixtures.date(day: 3, hour: 23))
    }

    @Test("行按周期开始时刻升序，与输入顺序无关，两次构建逐位相同")
    func orderIsByCycleStartRegardlessOfInput() {
        let set = EngineFixtures.consecutiveDays(3)
        var reversed = set
        reversed.cycles.reverse()
        reversed.sleeps.reverse()

        let forward = build(set)
        let backward = build(reversed)
        #expect(forward.map(\.cycleID.rawValue) == ["1", "2", "3"])
        #expect(forward == backward)
    }

    @Test("主睡眠按 recovery.sleepID 配对：分段睡眠时取 recovery 指向的第二段，不取入睡时刻最接近的第一段")
    func mainSleepFollowsRecoverySleepID() throws {
        var set = EngineFixtures.consecutiveDays(1)
        set.sleeps = [
            EngineFixtures.sleep(day: 0, onsetHour: 23, durationHours: 3, id: "first"),      // 23:00–02:00，与 cycle.start 重合
            EngineFixtures.sleep(day: 0, onsetHour: 26.5, durationHours: 4, id: "second"),   // 02:30–06:30
            EngineFixtures.sleep(day: 1, onsetHour: 14, durationHours: 0.5, isNap: true, id: "nap"),
        ]
        set.recoveries[CycleID("1")] = EngineFixtures.recovery(day: 0, sleepID: "second")
        let row = try #require(build(set).first)
        #expect(row.sleepOnset == EngineFixtures.date(day: 0, hour: 26.5))
        #expect(row.totalSleepTime == 4 * 3600 * 0.9)
    }

    @Test("没有 recovery 时按入睡时刻配主睡眠：偏差 ≤ 30 分钟才算，上一夜与小睡不算")
    func mainSleepFallsBackToOnsetPairing() throws {
        var set = EngineFixtures.consecutiveDays(1)
        set.recoveries = [:]
        set.sleeps = [
            EngineFixtures.sleep(day: -1, id: "prev"),                                          // 上一夜
            EngineFixtures.sleep(day: 0, onsetHour: 14, durationHours: 0.5, isNap: true, id: "nap"),
            EngineFixtures.sleep(day: 0, onsetHour: 23.25, id: "main"),                          // 23:15，偏差 15 分钟
        ]
        let row = try #require(build(set).first)
        #expect(row.sleepOnset == EngineFixtures.date(day: 0, hour: 23.25))
        #expect(!row.isScored)
    }

    @Test("缺记录的一夜不借下一夜的睡眠")
    func missingNightDoesNotBorrowNextNight() {
        var set = EngineFixtures.consecutiveDays(2)
        set.sleeps = [EngineFixtures.sleep(day: 1)]      // 只有第二夜
        set.recoveries[CycleID("1")] = nil
        let rows = build(set)

        #expect(rows.count == 2)
        #expect(rows[0].sleepOnset == nil)
        #expect(rows[0].totalSleepTime == nil)
        #expect(rows[1].sleepOnset == EngineFixtures.date(day: 1, hour: 23))
    }

    @Test("缺主睡眠或缺 recovery 的周期仍出一行，字段为 nil")
    func cycleWithoutSleepOrRecoveryStillYieldsRow() throws {
        let cycle = EngineFixtures.cycle(day: 0, offset: 3600)
        let rows = FeatureRowBuilder.rows(
            cycles: [cycle], sleeps: [], recoveries: [:], appleDailies: [:], labels: [:]
        )
        let row = try #require(rows.first)
        #expect(rows.count == 1)
        #expect(row.cycleID == CycleID("1"))
        #expect(row.cycleStart == cycle.start)
        #expect(row.timezoneOffset == 3600)
        #expect(row.strain == 12)
        #expect(!row.isScored)
        #expect(row.lnRMSSD == nil)
        #expect(row.sleepRHR == nil)
        #expect(row.sleepOnset == nil)
        #expect(row.totalSleepTime == nil)
    }

    @Test("Apple 日聚合与标签按 cycleID 落位")
    func appleDailyAndLabelsAttachByCycleID() {
        let set = EngineFixtures.consecutiveDays(2)
        let daily = EngineFixtures.appleDaily(day: 0)
        let rows = build(set, appleDailies: [CycleID("1"): daily], labels: [CycleID("1"): [.late]])

        #expect(rows[0].steps == 8_000)
        #expect(rows[0].walkingSpeed == 1.3)
        #expect(rows[0].standHours == 11)
        #expect(rows[0].vo2Max == nil)
        #expect(rows[0].labels == [.late])
        #expect(rows[1].steps == nil)
        #expect(rows[1].labels.isEmpty)
    }

    @Test("只戴 Apple Watch 的周期（aw-，车道 I T33b）：负荷进 strain 槽的用法把日聚合的白天负荷填进去（已打分、已结束、单日窗才填）；L∅ 不填；WHOOP 周期不动")
    func appleLoadFillsTheStrainSlot() {
        func cycle(_ day: Int, open: Bool = false) -> CycleRecord {
            let start = EngineFixtures.date(day: day, hour: 23)
            return CycleRecord(
                cycleID: CycleID("aw-2026-01-0\(day + 1)"), start: start, end: open ? nil : start.addingTimeInterval(24 * 3_600),
                timezoneOffset: 0, strain: nil, scoreState: .scored, updatedAt: start
            )
        }
        func daily(_ day: Int, hours: Double = 16, load: Double?) -> AppleDailyRecord {
            let start = EngineFixtures.date(day: day + 1, hour: 7)
            return AppleDailyRecord(
                cycleID: CycleID("aw-2026-01-0\(day + 1)"), windowStart: start, windowEnd: start.addingTimeInterval(hours * 3_600),
                steps: 8_000, walkingSpeed: nil, vo2Max: nil, standHours: nil, heartSampleCount: 140, fetchedAt: start, daytimeLoad: load
            )
        }
        let cycles = [cycle(0), cycle(1), cycle(2), cycle(3, open: true)]
        let dailies = Dictionary(uniqueKeysWithValues: [
            daily(0, load: 450), daily(1, hours: 30, load: 900), daily(2, load: nil), daily(3, load: 300),
        ].map { ($0.cycleID, $0) })
        func strains(_ use: AppleLoadUse) -> [Double?] {
            FeatureRowBuilder.rows(cycles: cycles, sleeps: [], recoveries: [:], appleDailies: dailies, labels: [:], appleLoad: use).map(\.strain)
        }
        #expect(strains(.strainSlot) == [450, nil, nil, nil], "多日窗、没读到、进行中的周期都不填")
        #expect(strains(.regressionColumn) == [450, nil, nil, nil])
        #expect(strains(.off) == [nil, nil, nil, nil])
        #expect(strains(EngineParameters.Covariates.appleLoadProduction) == strains(.strainSlot), "生产是 L1（2.19.0）：填")

        // WHOOP 周期：日聚合带了负荷也不读，strain 仍是 WHOOP 的。
        let set = EngineFixtures.consecutiveDays(2)
        let start = EngineFixtures.date(day: 1, hour: 7)
        let whoopDaily = AppleDailyRecord(
            cycleID: CycleID("1"), windowStart: start, windowEnd: start.addingTimeInterval(16 * 3_600), steps: 8_000, walkingSpeed: nil,
            vo2Max: nil, standHours: nil, heartSampleCount: 140, fetchedAt: start, daytimeLoad: 999
        )
        let fed = FeatureRowBuilder.rows(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, appleDailies: [CycleID("1"): whoopDaily], labels: [:],
            appleLoad: .regressionColumn
        )
        #expect(fed.map(\.strain) == build(set).map(\.strain))
    }

    @Test("窗长超过一个清醒日（> 18 h，2026-09-24 之前的口径落库的多日窗）的日聚合：步数与站立按缺失，步速与 VO2 max 照用；18 h 以内照用")
    func multiDayAppleWindowDropsAdditiveFields() throws {
        let set = EngineFixtures.consecutiveDays(2)
        func daily(day: Int, hours: Double) -> AppleDailyRecord {
            let start = EngineFixtures.date(day: day + 1, hour: 7)
            return AppleDailyRecord(
                cycleID: CycleID("\(day + 1)"), windowStart: start, windowEnd: start.addingTimeInterval(hours * 3_600),
                steps: 16_000, walkingSpeed: 1.3, vo2Max: 44, standHours: 22, heartSampleCount: 400, fetchedAt: start
            )
        }
        let rows = build(set, appleDailies: [CycleID("1"): daily(day: 0, hours: 40), CycleID("2"): daily(day: 1, hours: 18)])
        #expect(rows[0].steps == nil)
        #expect(rows[0].standHours == nil)
        #expect(rows[0].walkingSpeed == 1.3)
        #expect(rows[0].vo2Max == 44)
        #expect(rows[1].steps == 16_000)
        #expect(rows[1].standHours == 22)
        #expect(!daily(day: 0, hours: 40).coversSingleWakingDay)
        #expect(daily(day: 1, hours: 18).coversSingleWakingDay)
    }

    @Test("夜前白天零步心率（阶段 7 Task 13）：第 t 行取第 t − 1 个周期的白天值（与 precedingDaytimeStrain 同配对）；首行、占位行之后、多日窗都是 nil")
    func precedingDaytimeZeroStepHR() {
        var set = EngineFixtures.consecutiveDays(3)                 // 第 0、1、2 天
        set.append(EngineFixtures.consecutiveDays(2, from: 4))      // 第 4、5 天，第 3 天缺
        func daily(_ id: String, day: Int, zeroStep: Double, hours: Double = 16) -> AppleDailyRecord {
            let start = EngineFixtures.date(day: day + 1, hour: 7)
            return AppleDailyRecord(
                cycleID: CycleID(id), windowStart: start, windowEnd: start.addingTimeInterval(hours * 3_600),
                steps: 8_000, walkingSpeed: 1.3, vo2Max: nil, standHours: 11, heartSampleCount: 400, fetchedAt: start,
                zeroStepHeartRate: zeroStep
            )
        }
        let dailies: [CycleID: AppleDailyRecord] = [
            CycleID("1"): daily("1", day: 0, zeroStep: 61), CycleID("2"): daily("2", day: 1, zeroStep: 64, hours: 40),
            CycleID("3"): daily("3", day: 2, zeroStep: 66), CycleID("5"): daily("5", day: 4, zeroStep: 70),
        ]
        let rows = build(set, appleDailies: dailies)
        #expect(rows.map(\.cycleID.rawValue) == ["1", "2", "3", "missing-2026-09-04", "5", "6"])
        #expect(rows.map(\.precedingDaytimeZeroStepHR) == [nil, 61, nil, nil, nil, 70])
    }

    @Test("间隔恰好 36 小时不算缺周期，超过 36 小时才插占位")
    func gapThresholdIsExclusive() {
        let first = EngineFixtures.cycle(day: 0)
        let at36 = bareCycle("b", start: first.start.addingTimeInterval(36 * 3600), end: nil)
        let at37 = bareCycle("c", start: first.start.addingTimeInterval(37 * 3600), end: nil)

        let tight = FeatureRowBuilder.rows(cycles: [first, at36], sleeps: [], recoveries: [:], appleDailies: [:], labels: [:])
        let loose = FeatureRowBuilder.rows(cycles: [first, at37], sleeps: [], recoveries: [:], appleDailies: [:], labels: [:])
        #expect(tight.map(\.cycleID.rawValue) == ["1", "b"])
        #expect(loose.map(\.cycleID.rawValue) == ["1", "missing-2026-09-02", "c"])
    }

    @Test("长间隔按名义周期 24 小时插多条占位，日期连续")
    func longGapInsertsOnePlaceholderPerDay() {
        let first = EngineFixtures.cycle(day: 0)
        let later = EngineFixtures.cycle(day: 3)      // 72 小时之后
        let rows = FeatureRowBuilder.rows(cycles: [first, later], sleeps: [], recoveries: [:], appleDailies: [:], labels: [:])

        #expect(rows.map(\.cycleID.rawValue) == ["1", "missing-2026-09-02", "missing-2026-09-03", "4"])
        #expect(rows[1].cycleStart == EngineFixtures.date(day: 1, hour: 23))
        #expect(rows[2].cycleStart == EngineFixtures.date(day: 2, hour: 23))
    }

    @Test("占位行的日期用前一周期时区的本地日历日")
    func placeholderDateUsesPreviousCyclesTimezone() {
        // 2026-09-03T22:00Z 在 +08:00 是 09-04 06:00；+24 小时的占位在本地是 09-05，UTC 却还是 09-04。
        let start = Date(timeIntervalSince1970: 1_788_472_800)
        let first = bareCycle("a", start: start, end: start.addingTimeInterval(24 * 3600), offset: 8 * 3600)
        let later = bareCycle("b", start: start.addingTimeInterval(48 * 3600), end: nil, offset: 8 * 3600)
        let rows = FeatureRowBuilder.rows(cycles: [first, later], sleeps: [], recoveries: [:], appleDailies: [:], labels: [:])

        #expect(rows.map(\.cycleID.rawValue) == ["a", "missing-2026-09-05", "b"])
        #expect(rows[1].timezoneOffset == 8 * 3600)
        #expect(rows[1].cycleStart == start.addingTimeInterval(24 * 3600))
    }

    @Test("无标签建行再贴标签（EngineService 的单遍建行）与带标签重建逐字段相等，含占位行")
    func labelingAfterBuildEqualsRebuild() {
        var set = EngineFixtures.consecutiveDays(4)
        set.append(EngineFixtures.consecutiveDays(3, from: 6))       // 第 4、5 天缺 → 两条占位行
        let labels: [CycleID: Set<ContextLabel>] = [
            CycleID("1"): [.weekend], CycleID("3"): [.late, .travel], CycleID("7"): [.training], CycleID("9"): [],
        ]
        let rebuilt = build(set, labels: labels)
        let relabeled = build(set).map { $0.adding(labels: labels[$0.cycleID] ?? []) }
        #expect(rebuilt.count == 9)
        #expect(relabeled == rebuilt)
    }

    @Test("recovery.sleepID 指向不在候选里的睡眠时记为配对不一致，其余周期不记")
    func pairingMismatchOnlyWhenRecoveryPointsElsewhere() {
        var set = EngineFixtures.consecutiveDays(3)
        set.recoveries[CycleID("2")] = EngineFixtures.recovery(day: 1, sleepID: "ghost")
        let mismatches = FeatureRowBuilder.pairingMismatches(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries
        )
        #expect(mismatches == [SleepPairingMismatch(
            cycleID: CycleID("2"), recoverySleepID: SleepID("ghost"), mainSleepID: SleepID("s2")
        )])
        // 一致时不记；没有 recovery 也不记。
        set.recoveries[CycleID("2")] = EngineFixtures.recovery(day: 1)
        set.recoveries[CycleID("3")] = nil
        #expect(FeatureRowBuilder.pairingMismatches(cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries).isEmpty)
    }

    /// 核验（2026-09-24 白天窗 18 h 上限）：连续两夜不戴 WHOOP，逐个清醒日核对步数去向——每个清醒日至多进一行（不重复计），
    /// 没戴的夜之后那个清醒日不进任何行（占位行不承接，规格 4.4 缺失不插值），其余清醒日各自完整进自己那一行。
    /// 窗口走生产的两条路：回填 `BackfillPlanner.dailyTargets` 与结算的「上一周期」（`CycleSelection.previous` + 入睡配对的
    /// `DayBoundary.mainSleep`），两者必须给出同一个窗；步数由逐小时的 HealthKit 桶按窗求和（模拟 `.cumulativeSum`）。
    @Test("连续两夜不戴 WHOOP：周期 1 延到第 3 天 23:00，白天窗只含第 1 个清醒日；两条占位行没有步数；每个清醒日至多计一次、合计不重复")
    func twoUnwornNightsCountEachWakingDayAtMostOnce() throws {
        // 每夜 23:00 → 次日 07:00 睡（没戴的夜人照样睡）；第 1、2 天夜里没戴 → 没有周期、没有睡眠记录。
        var set = EngineFixtures.consecutiveDays(1)                     // 周期 "1"：第 0 天 23:00 起
        set.cycles[0] = bareCycle("1", start: EngineFixtures.date(day: 0, hour: 23), end: EngineFixtures.date(day: 3, hour: 23))
        set.append(EngineFixtures.consecutiveDays(2, from: 3))           // 周期 "4"、"5"
        set.cycles.append(EngineFixtures.cycle(day: 5, isOpen: true))    // 周期 "6" 进行中
        // 清醒日 k = [第 k 天 07:00, 第 k 天 23:00)，步数 10000 + 1000k，16 个整点桶均摊。
        let wakingDays = 1...5
        func stepsOfWakingDay(_ k: Int) -> Double { 10_000 + 1_000 * Double(k) }
        var buckets: [(start: Date, steps: Double, wakingDay: Int)] = []
        for k in wakingDays {
            for hour in 7..<23 {
                buckets.append((EngineFixtures.date(day: k, hour: Double(hour)), stepsOfWakingDay(k) / 16, k))
            }
        }

        let plan = BackfillPlanner.dailyTargets(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, existingWindows: [:]
        )
        #expect(plan.targets.map(\.cycleID) == [CycleID("1"), CycleID("4"), CycleID("5")])
        #expect(plan.unavailable == 0)
        // 周期 "1"：起床第 1 天 07:00，截到 18 h 后的第 2 天 01:00（旧口径到第 3 天 23:00，含第 1–3 个清醒日）。
        #expect(plan.targets.first?.window == EngineFixtures.date(day: 1, hour: 7)..<EngineFixtures.date(day: 2, hour: 1))

        // 结算路径（第 4 天清晨结算进行中的 "4"，上一周期 = "1"，不带 recovery 按入睡配对）给出同一个窗。
        let settling = try #require(set.cycles.first { $0.cycleID == CycleID("4") })
        let previous = try #require(CycleSelection.previous(in: set.cycles, before: settling))
        #expect(previous.cycleID == CycleID("1"))
        let previousSleep = try #require(DayBoundary.mainSleep(for: previous, recovery: nil, in: set.sleeps))
        #expect(DayBoundary.daytimeWindow(for: previous, mainSleep: previousSleep) == plan.targets.first?.window)

        var dailies: [CycleID: AppleDailyRecord] = [:]
        var countedWakingDays: [Int: Int] = [:]
        for target in plan.targets {
            let inWindow = buckets.filter { target.window.contains($0.start) }
            for day in Set(inWindow.map(\.wakingDay)) {
                countedWakingDays[day, default: 0] += 1
                #expect(inWindow.filter { $0.wakingDay == day }.count == 16, "清醒日 \(day) 被窗 \(target.cycleID.rawValue) 截断")
            }
            dailies[target.cycleID] = AppleDailyRecord(
                cycleID: target.cycleID, windowStart: target.window.lowerBound, windowEnd: target.window.upperBound,
                steps: inWindow.map(\.steps).reduce(0, +), walkingSpeed: 1.3, vo2Max: nil, standHours: 11,
                heartSampleCount: 140, fetchedAt: target.window.upperBound
            )
        }
        // 每个清醒日至多进一个窗，且进窗的都是整天（16 个桶全在同一个窗里）。
        #expect(countedWakingDays == [1: 1, 4: 1, 5: 1])
        for (cycleID, daily) in dailies {
            #expect(daily.coversSingleWakingDay, "\(cycleID.rawValue)")
        }

        let rows = build(set, appleDailies: dailies)
        #expect(rows.map(\.cycleID.rawValue) == ["1", "missing-2026-09-02", "missing-2026-09-03", "4", "5", "6"])
        #expect(rows.map(\.steps) == [stepsOfWakingDay(1), nil, nil, stepsOfWakingDay(4), stepsOfWakingDay(5), nil])
        // 合计：只少了没戴的两夜之后的第 2、3 个清醒日，没有任何一天被计两次。
        let total = rows.compactMap(\.steps).reduce(0, +)
        let expected = wakingDays.filter { $0 != 2 && $0 != 3 }.map(stepsOfWakingDay).reduce(0, +)
        #expect(total == expected)
        #expect(total < wakingDays.map(stepsOfWakingDay).reduce(0, +))
    }

    // MARK: - 硬件更换（阶段 4 Task 4）

    /// 按 `changes` 建行后被标为更换行的下标。
    private func marked(_ set: EngineFixtures.DaySet, changes: [Date]) -> [Int] {
        let rows = FeatureRowBuilder.rows(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, appleDailies: [:], labels: [:],
            hardwareChanges: changes
        )
        return rows.indices.filter { rows[$0].hardwareChanged }
    }

    @Test("硬件更换：每个时刻标 cycleStart ≥ 它的第一行；恰好等于入睡时刻也算；重复时刻只标一行；无序输入结果相同；空列表与缺省逐位相同")
    func hardwareChangeMarksFirstRowAtOrAfter() {
        let set = EngineFixtures.consecutiveDays(10)   // 第 d 行 cycleStart = 第 d 天 23:00Z
        #expect(marked(set, changes: [EngineFixtures.date(day: 4, hour: 12)]) == [4])
        #expect(marked(set, changes: [EngineFixtures.date(day: 4, hour: 23)]) == [4])
        #expect(marked(set, changes: [EngineFixtures.date(day: 4, hour: 23.5)]) == [5])
        #expect(marked(set, changes: [EngineFixtures.date(day: 7, hour: 12), EngineFixtures.date(day: 3, hour: 12)]) == [3, 7])
        #expect(marked(set, changes: [EngineFixtures.date(day: 3, hour: 12), EngineFixtures.date(day: 3, hour: 20)]) == [3])
        #expect(build(set) == FeatureRowBuilder.rows(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, appleDailies: [:], labels: [:], hardwareChanges: []
        ))
        #expect(build(set).allSatisfy { !$0.hardwareChanged })
    }

    @Test("硬件更换：落在第 0 行（不晚于库里第一个周期）的时刻不标——没有旧设备的夜；晚于最后一行的时刻暂不标")
    func hardwareChangeSkipsFirstRowAndFuture() {
        let set = EngineFixtures.consecutiveDays(10)
        #expect(marked(set, changes: [EngineFixtures.date(day: -30)]).isEmpty)
        #expect(marked(set, changes: [EngineFixtures.date(day: 0, hour: 12)]).isEmpty)
        #expect(marked(set, changes: [EngineFixtures.date(day: 9, hour: 23.5)]).isEmpty)
        #expect(marked(set, changes: [EngineFixtures.date(day: 0, hour: 23.5)]) == [1])
    }

    @Test("硬件更换：同一时刻在逐日建行（库里多一天是一天）与整段建行里标在同一行；落在空洞里时标在占位行上")
    func hardwareChangeStableAcrossGrowth() {
        let change = EngineFixtures.date(day: 12, hour: 12)
        let full = EngineFixtures.consecutiveDays(30)
        #expect(marked(full, changes: [change]) == [12])
        for count in 1..<30 {
            let prefix = EngineFixtures.consecutiveDays(count)
            #expect(marked(prefix, changes: [change]) == (count > 12 ? [12] : []), "库里 \(count) 天")
        }

        // 第 12 天没戴（占位行 missing-2026-09-13）：更换标在那一行上，引擎按日历天从那一天起计 14 天。
        var gap = EngineFixtures.consecutiveDays(12)
        gap.append(EngineFixtures.consecutiveDays(5, from: 13))
        let rows = FeatureRowBuilder.rows(
            cycles: gap.cycles, sleeps: gap.sleeps, recoveries: gap.recoveries, appleDailies: [:], labels: [:],
            hardwareChanges: [change]
        )
        #expect(rows[12].cycleID.rawValue == "missing-2026-09-13")
        #expect(rows.indices.filter { rows[$0].hardwareChanged } == [12])
    }
}
