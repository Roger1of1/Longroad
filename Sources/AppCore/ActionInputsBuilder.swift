import ActionEngine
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
/// **标签**：该周期最新一条引擎输出的 `labels`（引擎输出缺时退回结算行的 `contextLabels`），并入快照里的事后改标
///（`EngineService.currentRelabels()`：R1 次夜确认的 EXOGENOUS、R3 的 TRANSIENT_IMMUNE）——次夜被改标 EXOGENOUS 的那天因此变成暂停日。
///
/// 只为**有结算**的周期出一条（缺结算的周期、占位行没有 `ActionDay`，下标照样占位）；结算与引擎输出同一周期多条时取数组里最后一条
///（调用方按结算时刻 / 记录时刻升序给）。结果按 `dayIndex` 升序。
public enum ActionInputsBuilder {

    public static func days(
        settlements: [DailySettlementSnapshot],
        engineRuns: [DailyEngineOutput],
        cycles: [CycleRecord],
        sleeps: [SleepRecord],
        recoveries: [CycleID: RecoveryRecord],
        appleDailies: [AppleDailyRecord],
        relabels: [Int: ContextLabel]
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
            guard let settlement = settled[row.cycleID.rawValue], let cycle = cyclesByID[row.cycleID] else { continue }
            let dayIndex = number + offset
            let output = outputs[row.cycleID]
            var labels = output?.labels ?? Set(settlement.contextLabels.compactMap(ContextLabel.init(rawValue:)))
            if let relabel = relabels[dayIndex] { labels.insert(relabel) }
            days.append(ActionDay(
                cycleID: row.cycleID.rawValue,
                dayIndex: dayIndex,
                labels: labels,
                isProvisional: settlement.isProvisional,
                engine: output.map(EngineSlice.init(output:)),
                yesterdaySteps: number > 0 ? rows[number - 1].steps : nil,
                lastNight: lastNight(row: row, cycle: cycle, recovery: recoveries[cycle.cycleID], mainSleeps: mainSleeps),
                precedingDayStrain: FeatureRow.precedingDaytimeStrain(rows: rows, at: number),
                microlives: settlement.microlives,
                microlivesEvaluable: settlement.microlivesIsEvaluable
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

    /// 周期 N 的主睡眠 → `SleepNight`：与引擎行同一配对与规则 3（`row.sleepOnset` 非 nil 才有这一夜）；时长与睡眠需求只在打分后给。
    private static func lastNight(
        row: FeatureRow, cycle: CycleRecord, recovery: RecoveryRecord?, mainSleeps: MainSleepIndex
    ) -> SleepNight? {
        guard row.sleepOnset != nil, let sleep = mainSleeps.mainSleep(for: cycle, recovery: recovery) else { return nil }
        return SleepNight(
            onset: sleep.start, end: sleep.end, timezoneOffset: sleep.timezoneOffset,
            totalSleepTime: row.totalSleepTime, sleepNeeded: sleep.scoreState.hasScore ? sleep.sleepNeeded : nil
        )
    }
}
