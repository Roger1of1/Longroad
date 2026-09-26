import ActionEngine
import AgeEngine
import Foundation
import Ingestion
import ModelEngine
import Storage
import VitalsCore

/// 动作引擎的逐日输入组装（阶段 4b Task 16；「偏离量的来源」表）：库里的结算、引擎输出与原始观测 → `ActionDay`。纯函数。
///
/// **行与下标**：`ActionDay.dayIndex` 是引擎的绝对行下标（`DailyEngineOutput.dayIndex`）。行由 `FeatureRowBuilder.rows` 建
///（与引擎同一套：周期排序、没戴 WHOOP 的夜插占位行、同一主睡眠配对与规则 3、同一 Apple 日聚合口径），下标用最近一次运行写的
/// `engineRun`（`engineRuns` 的最后一条落在这些行上的）对齐：下标 = 行号 + (该输出的 `dayIndex` − 它的行号)。给入的周期只要连续覆盖
/// 所需的那段（更早的周期不影响相对行号）；一条能对齐的输出都没有时给空数组（不知道引擎的下标，不编一个）。
///
/// **周期配对**（与 `AgeService` 的「昨日行为项」、`FeatureRow.precedingDaytimeStrain` 同一配对）：周期 N 这一行的步数是**上一行**
///（周期 N − 1；占位行没有）的 Apple 白天步数，睡眠是周期 N 自己的主睡眠（`MainSleepIndex`，小睡与 recovery 指向别的睡眠时没有），
/// strain 是上一行周期自己白天的（进行中周期没有）。
///
/// **活动步数**（阶段 7 Task 7，裁定 R-P7-33）：`activities` 是结算时 `AgeService` 落的 `activityEquivalents` 事件（按白天所属周期键控，
/// 同一周期取最后一条）；上一行的周期有这一条时 `ActionDay.yesterdayActivity` 就是它，触发 2 的表岁当量与微生命步数项读同一个数。
/// 没有这条事件的白天（没有可折的锻炼、也不是轮椅使用者，或阶段 7 之前的日子）活动步数就是步数。
///
/// **标签**：该周期最新一条引擎输出的 `labels`（引擎输出缺时退回结算行的 `contextLabels`），并入快照里的事后改标
///（`EngineService.currentRelabels()`：R1 次夜确认的 EXOGENOUS、R3 的 TRANSIENT_IMMUNE）——次夜被改标 EXOGENOUS 的那天因此变成暂停日。
///
/// `days` 只为**有结算**的周期出一条（缺结算的周期、占位行没有 `ActionDay`，下标照样占位）；结算与引擎输出同一周期多条时取数组里
/// 最后一条（调用方按结算时刻 / 记录时刻升序给）。结果按 `dayIndex` 升序。派生触发的校准另用 `calibrationDays`（裁定 R-A25）：
/// 没有结算、但有引擎输出的行也出一条。
public enum ActionInputsBuilder {

    public static func days(
        settlements: [DailySettlementSnapshot],
        engineRuns: [DailyEngineOutput],
        cycles: [CycleRecord],
        sleeps: [SleepRecord],
        recoveries: [CycleID: RecoveryRecord],
        appleDailies: [AppleDailyRecord],
        relabels: [Int: ContextLabel],
        activities: [CycleID: ActivityEquivalents] = [:]
    ) -> [ActionDay] {
        build(
            settlements: settlements, engineRuns: engineRuns, cycles: cycles, sleeps: sleeps, recoveries: recoveries,
            appleDailies: appleDailies, relabels: relabels, activities: activities, unsettled: nil
        )
    }

    /// 派生触发校准的逐日输入（裁定 R-A25：校准用窗内**每一天**触发输入齐的日子，不只是有结算的）。首次装机的 90 天回填只写周期、
    /// 睡眠、Apple 日聚合与 `engineRun`，不写结算；没开 app 的日子也没有结算——只数有结算的日子，新用户的首 60 天全是回填来的，
    /// 两个触发都会「计数日 < 30」、校准一次就烧掉（它只校准一次）。
    ///
    /// 有结算的周期与 `days` 逐位相同。没有结算、但有引擎输出的行也出一条：标签 = 引擎输出的标签（并入事后改标），`isProvisional`
    /// 按 false（触发判定不读它）；步数、睡眠、strain 与有结算的行同一配对。结算才有的量是微生命：按结算同一纯函数
    ///（`DailyMicrolifeSettler.settle`，`AgeService` 的日更）从同一行的输入重建——昨日步数（上一行的，R-A24）、昨夜主睡眠 TST（打分后才有）、
    /// 引擎标签（TRAVEL 不可评估）、同一档案与寿命表；没有主睡眠的行没有（结算要主睡眠），寿命表缺（年龄结算退回骨架，结算里的微生命也是
    /// 骨架 0）时没有。与当时真结算的值只在上一行是占位行时不同：结算取上一个真实周期的白天，这里按上一行缺（部分）。
    /// 没有结算也没有引擎输出的行（回填还没重放完）不出——标签不知道，判不了计数日。
    public static func calibrationDays(
        settlements: [DailySettlementSnapshot],
        engineRuns: [DailyEngineOutput],
        cycles: [CycleRecord],
        sleeps: [SleepRecord],
        recoveries: [CycleID: RecoveryRecord],
        appleDailies: [AppleDailyRecord],
        relabels: [Int: ContextLabel],
        profile: UserProfile,
        lifeTable: LifeTable?,
        activities: [CycleID: ActivityEquivalents] = [:]
    ) -> [ActionDay] {
        build(
            settlements: settlements, engineRuns: engineRuns, cycles: cycles, sleeps: sleeps, recoveries: recoveries,
            appleDailies: appleDailies, relabels: relabels, activities: activities, unsettled: (profile, lifeTable)
        )
    }

    /// `unsettled` 为 nil：只出有结算的行（`days`）；否则没有结算、有引擎输出的行也出，微生命按它重建（`calibrationDays`）。
    private static func build(
        settlements: [DailySettlementSnapshot],
        engineRuns: [DailyEngineOutput],
        cycles: [CycleRecord],
        sleeps: [SleepRecord],
        recoveries: [CycleID: RecoveryRecord],
        appleDailies: [AppleDailyRecord],
        relabels: [Int: ContextLabel],
        activities: [CycleID: ActivityEquivalents],
        unsettled: (profile: UserProfile, lifeTable: LifeTable?)?
    ) -> [ActionDay] {
        let sortedCycles = FeatureRowBuilder.sortedByStart(cycles)
        let mainSleeps = MainSleepIndex(sleeps: sleeps)
        var dailies: [CycleID: AppleDailyRecord] = [:]
        for daily in appleDailies {
            dailies[daily.cycleID] = daily
        }
        let rows = FeatureRowBuilder.rows(
            cycles: sortedCycles, mainSleeps: mainSleeps, recoveries: recoveries, appleDailies: dailies, labels: [:]
        )
        var rowNumber: [CycleID: Int] = [:]
        for (number, row) in rows.enumerated() {
            rowNumber[row.cycleID] = number
        }
        guard let anchor = engineRuns.last(where: { rowNumber[$0.cycleID] != nil }),
              let anchorRow = rowNumber[anchor.cycleID] else { return [] }
        let offset = anchor.dayIndex - anchorRow

        var outputs: [CycleID: DailyEngineOutput] = [:]
        for output in engineRuns {
            outputs[output.cycleID] = output
        }
        var settled: [String: DailySettlementSnapshot] = [:]
        for settlement in settlements {
            settled[settlement.cycleID] = settlement
        }
        var cyclesByID: [CycleID: CycleRecord] = [:]
        for cycle in sortedCycles where cyclesByID[cycle.cycleID] == nil {
            cyclesByID[cycle.cycleID] = cycle
        }

        var days: [ActionDay] = []
        for (number, row) in rows.enumerated() {
            let settlement = settled[row.cycleID.rawValue]
            let output = outputs[row.cycleID]
            guard let cycle = cyclesByID[row.cycleID], settlement != nil || (unsettled != nil && output != nil) else { continue }
            let dayIndex = number + offset
            let yesterdaySteps = number > 0 ? rows[number - 1].steps : nil
            let yesterdayActivity = number > 0 ? activities[rows[number - 1].cycleID] : nil
            let lastNight = lastNight(
                row: row, cycle: cycle, recovery: recoveries[cycle.cycleID], mainSleeps: mainSleeps,
                personalNeed: AppleNightRecord.isAppleNight(cycle.cycleID) ? personalSleepNeed(rows: rows, at: number) : nil
            )
            var labels: Set<ContextLabel>
            let microlives: Double?
            let microlivesEvaluable: Bool
            let isProvisional: Bool
            if let settlement {
                labels = output?.labels ?? Set(settlement.contextLabels.compactMap(ContextLabel.init(rawValue:)))
                microlives = settlement.microlives
                microlivesEvaluable = settlement.microlivesIsEvaluable
                isProvisional = settlement.isProvisional
            } else if let unsettled, let output {
                labels = output.labels
                let settledMicrolives = lastNight == nil ? nil : unsettled.lifeTable.map {
                    DailyMicrolifeSettler.settle(
                        activity: yesterdayActivity ?? .stepsOnly(yesterdaySteps), totalSleepTime: lastNight?.totalSleepTime,
                        labels: output.labels, profile: unsettled.profile, lifeTable: $0
                    )
                }
                microlives = settledMicrolives?.value
                microlivesEvaluable = settledMicrolives?.isEvaluable ?? false
                isProvisional = false
            } else {
                continue  // 上面的守卫已排除
            }
            if let relabel = relabels[dayIndex] { labels.insert(relabel) }
            days.append(ActionDay(
                cycleID: row.cycleID.rawValue,
                dayIndex: dayIndex,
                labels: labels,
                isProvisional: isProvisional,
                engine: output.map(EngineSlice.init(output:)),
                yesterdaySteps: yesterdaySteps,
                lastNight: lastNight,
                precedingDayStrain: FeatureRow.precedingDaytimeStrain(rows: rows, at: number),
                microlives: microlives,
                microlivesEvaluable: microlivesEvaluable,
                yesterdayActivity: yesterdayActivity
            ))
        }
        return days
    }

    /// D 的冷启动门「约 19 有效夜」（规格 8.4）：有 ln rMSSD 偏离量（`EngineSlice.hasLnRMSSDObservation` 同一口径）的周期数，
    /// 同一周期多条取数组里最后一条。数哪一段由调用方给的输出决定（`AppCoreConstants.Action.historyLookbackDays`，裁定 R-A20）。
    public static func hrvNights(engineRuns: [DailyEngineOutput]) -> Int {
        var latest: [CycleID: DailyEngineOutput] = [:]
        for output in engineRuns {
            latest[output.cycleID] = output
        }
        return latest.values.filter { $0.features[.lnRMSSD]?.deviationFromLevel != nil }.count
    }

    /// 累计打分夜数（N 的「第 90 夜」门，裁定 R-A7）：开始不晚于 `through` 的周期里 recovery 已打分的个数（与 `FeatureRow.isScored` 同口径）。
    public static func scoredNights(cycles: [CycleRecord], recoveries: [CycleID: RecoveryRecord], through: Date) -> Int {
        cycles.filter { cycle in
            cycle.start <= through && (recoveries[cycle.cycleID].map { $0.scoreState.hasScore } ?? false)
        }.count
    }

    // MARK: - 私有

    /// 只戴 Apple Watch 的夜没有 WHOOP 的睡眠需求（`AppleNightAssembler` 恒 nil）：C（睡眠债）的需求改用个人近 28 夜（不含当夜）TST 中位，
    /// 窗内有 TST 的夜 < 14 为 nil（C 不评估）。阶段 7 车道 I T35；WHOOP 的夜不走这里（逐位不变）。
    static func personalSleepNeed(rows: [FeatureRow], at number: Int) -> TimeInterval? {
        let start = max(0, number - AppCoreConstants.Action.personalSleepNeedWindowNights)
        let history = rows[start..<number].compactMap { $0.totalSleepTime }.filter { $0.isFinite }
        guard history.count >= AppCoreConstants.Action.personalSleepNeedMinimumNights else { return nil }
        return DeterministicStats.median(history)
    }

    /// 周期 N 的主睡眠 → `SleepNight`：与引擎行同一配对与规则 3（`row.sleepOnset` 非 nil 才有这一夜）；时长与睡眠需求只在打分后给。
    /// `personalNeed`：WHOOP 的需求缺时（只戴 Apple Watch 的夜）顶上的个人需求（`personalSleepNeed`）；WHOOP 的夜传 nil。
    private static func lastNight(
        row: FeatureRow, cycle: CycleRecord, recovery: RecoveryRecord?, mainSleeps: MainSleepIndex, personalNeed: TimeInterval?
    ) -> SleepNight? {
        guard row.sleepOnset != nil, let sleep = mainSleeps.mainSleep(for: cycle, recovery: recovery) else { return nil }
        let scored = sleep.scoreState.hasScore
        return SleepNight(
            onset: sleep.start, end: sleep.end, timezoneOffset: sleep.timezoneOffset,
            totalSleepTime: row.totalSleepTime, sleepNeeded: scored ? (sleep.sleepNeeded ?? personalNeed) : nil
        )
    }
}
