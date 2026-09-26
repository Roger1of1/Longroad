import Foundation
import Ingestion
import Insights
import ModelEngine
import Storage
import VitalsCore

/// 库里的记录 → 行为关联的行为日原料（阶段 7 Task 25，裁定 R-P7-31、R-P7-E32）。纯函数。行按引擎同一口径从**全部**周期建（`FeatureRowBuilder`，
/// 下标与引擎的绝对下标一致，事后改标按下标并进去），标签取每个周期最后一条 `engineRun` 的有效标签。
///
/// 行为日 d = 周期 t 的白天（主睡眠醒来 → 周期结束），日 = 周期 t 那一夜的夜锚点日 + 1；次夜 = 周期 t + 1 开头那一夜（占位行 = 没戴，
/// 次夜的结局都不知道）。
/// - 锻炼只读库里的 WHOOP 锻炼（全天佩戴、自动识别；Apple 锻炼经 HealthKit 现查、不落库，一周一次回看 180 天不值得，裁定 R-P7-E32）：
///   开始落在白天窗里的算这一天的锻炼；小睡同理（WHOOP 的小睡记录）。WHOOP 这个周期没打分（或还在进行）时两者都是不知道。
/// - 活动步数：这个周期白天的 `activityEquivalents` 事件的总量（T7 的步当量）优先，没有就是步数。
/// - journal：饮酒、晚间咖啡因两问按周期起点对齐（与实验分析同一个最近周期、1 小时容差；同一周期多条任一「是」即是）；没答的周期缺键。
/// - 次夜的 LATE：只在那个周期有引擎输出时知道（标签是引擎的有效标签）。次晨感觉：次夜醒来那个当地日的早上时段最后一条打卡。
/// - 休息日：居住地假日表（周末与法定假日）。
public enum BehaviorFactsBuilder {

    public static func facts(
        cycles: [CycleRecord], sleeps: [SleepRecord], recoveries: [CycleID: RecoveryRecord], appleDailies: [AppleDailyRecord],
        outputs: [CycleID: DailyEngineOutput], relabels: [Int: ContextLabel], workouts: [WhoopWorkoutRecord],
        journalTags: [ExportEnvelope.JournalTag], checkIns: [FeelCheckIn], activities: [ActivityEquivalentsEvent],
        holidays: HolidayCalendar, hardwareChanges: [Date] = []
    ) -> [BehaviorDayFacts] {
        let sorted = FeatureRowBuilder.sortedByStart(cycles)
        let cycleByID = Dictionary(sorted.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, later in later })
        let dailies = Dictionary(appleDailies.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, later in later })
        let base = FeatureRowBuilder.rows(
            cycles: sorted, mainSleeps: MainSleepIndex(sleeps: sleeps), recoveries: recoveries, appleDailies: dailies,
            labels: outputs.mapValues(\.labels), hardwareChanges: hardwareChanges
        )
        let rows = base.indices.map { index in relabels[index].map { base[index].adding(labels: [$0]) } ?? base[index] }
        let equivalents = Dictionary(
            activities.map { ($0.daytimeCycleID, $0.equivalents.total) }, uniquingKeysWith: { _, later in later }
        )
        let alcohol = answers(journalTags, question: .alcohol, cycles: sorted)
        let caffeine = answers(journalTags, question: .caffeineLate, cycles: sorted)
        var mornings: [LocalDay: Int] = [:]
        for checkIn in FeelCheckInRules.effective(checkIns) where checkIn.slot == .morning {
            mornings[FeelCheckInRules.localDay(of: checkIn)] = checkIn.feel
        }
        let naps = sleeps.filter(\.isNap)

        return rows.indices.compactMap { t -> BehaviorDayFacts? in
            let row = rows[t]
            guard let cycle = cycleByID[row.cycleID] else { return nil }
            let day = DailyReportBuilder.day(of: row).adding(days: 1)
            let dayStart = row.sleepEnd ?? cycle.start
            let dayEnd = cycle.end ?? dayStart.addingTimeInterval(DayBoundary.maximumDaytimeLength)
            let next = t + 1 < rows.count ? rows[t + 1] : nil
            let nextIsReal = next.map { cycleByID[$0.cycleID] != nil } ?? false
            let nextOutput = next.flatMap { outputs[$0.cycleID] }
            let wakeDay = next.flatMap { night in
                night.sleepEnd.map { LocalDay(date: $0, calendar: Calendar.deterministic(offset: night.timezoneOffset)) }
            }
            return BehaviorDayFacts(
                day: day, isRestDay: isRestDay(day, holidays: holidays),
                steps: equivalents[cycle.cycleID] ?? nil ?? row.steps,
                whoopDayKnown: cycle.scoreState == .scored && cycle.end != nil,
                workoutEnds: workouts.filter { $0.start >= dayStart && $0.start < dayEnd }.map(\.end).sorted(),
                naps: naps.filter { $0.start >= dayStart && $0.start < dayEnd }.count,
                priorNightSleepHours: row.totalSleepTime.map { $0 / 3_600 },
                strain: row.strain, strainDayBefore: t > 0 ? rows[t - 1].strain : nil,
                alcohol: alcohol[cycle.cycleID.rawValue], lateCaffeine: caffeine[cycle.cycleID.rawValue],
                nextNightOnset: nextIsReal ? next?.sleepOnset : nil,
                nextNightLate: nextIsReal && nextOutput != nil && next?.sleepOnset != nil ? next?.labels.contains(.late) : nil,
                nextNightHRVDeviation: nextIsReal ? nextOutput?.features[.lnRMSSD]?.deviationFromLevel : nil,
                nextNightRHRDeviation: nextIsReal ? nextOutput?.features[.sleepRHR]?.deviationFromLevel : nil,
                nextNightSleepHours: nextIsReal ? next?.totalSleepTime.map { $0 / 3_600 } : nil,
                nextMorningFeel: nextIsReal ? wakeDay.flatMap { mornings[$0] } : nil
            )
        }
    }

    /// journal 某一问的答案，按周期号（见类型注释）。
    static func answers(_ tags: [ExportEnvelope.JournalTag], question: JournalQuestion, cycles: [CycleRecord]) -> [String: Bool] {
        let starts = ExperimentAnalysisInputsBuilder.sortedStarts(cycles)
        var result: [String: Bool] = [:]
        for tag in tags where JournalQuestion.classify(tag.question) == question {
            guard let cycle = ExperimentAnalysisInputsBuilder.nearestCycle(
                to: tag.cycleStart, in: starts, tolerance: AppCoreConstants.ExperimentData.journalCycleMatchTolerance
            ) else { continue }
            result[cycle] = (result[cycle] ?? false) || tag.answeredYes
        }
        return result
    }

    /// 周末与法定假日（假日表的休息日；调休上班日算工作日）。
    static func isRestDay(_ day: LocalDay, holidays: HolidayCalendar) -> Bool {
        let weekday = ((day.dayNumber + 4) % 7 + 7) % 7 + 1
        return holidays.dayKind(year: day.year, month: day.month, day: day.day, weekday: weekday).kind == .restDay
    }
}
