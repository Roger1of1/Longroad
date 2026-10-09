import ActionEngine
import Experiment
import Foundation
import Ingestion
import Storage
import VitalsCore

/// 采纳（阶段 4b Task 16 规则 A；判据见 `AdoptionJudge`，Task 15 规则 A）：窗口已关、还没有采纳事件的有效决定各判一次，落一条
/// `actionAdoption`（每条决定至多一条：日动作按周期号认、W 按周序号认，重跑先查）。E 与没投放的决定没有窗口、不落——
/// 上不了屏、一直没被替代的决定也不算投放（裁定 R-A26 修订；它若之后被替代，判的是替代的那条）。
///
/// | 动作 | 何时判 | 输入 |
/// |---|---|---|
/// | A | 决定当地日 20:00 + 2 h 之后 | 当地日读书会话里已采纳走动段的分钟（实验单元 `walkAdopted`）；不够时当天与之前 28 天（跳过 TRAVEL 行）的 12:00–20:00 步数（HealthKit；`actions-v1` 的旧决定：当天与前一天） |
/// | B / C | 下一行（周期 t + 1）有了结算之后 | 下一行的主睡眠（没有 → 不可判）；`actions-v1` 的 C 另要决定那一行的主睡眠 TST（`actions-v2` 的 C 看入睡、用决定里的钟点） |
/// | D | 决定当地日 24:00 + 2 h 之后 | 决定当地日**开始**的锻炼，Apple 与 WHOOP 的原始记录都给（`MergedWorkoutReader.records`，判据自己合并、回退 WHOOP 区间） |
/// | W | 送出的 W 周报 + 7 天之后 | 窗内锻炼与合格 VO2 max 样本；采纳事件挂最新结算周期 |
///
/// **读不到 ≠ 没有**（Task 15 实现注）：锻炼读不到时绝不传空数组（那会把 D 判成「无锻炼 → 采纳」）。**顺延**（裁定 R-A19）：窗口已关但
/// 输入这次取不到——HealthKit 读失败（锁屏等）、读库失败、次夜仍是临时结算而 C 要的 TST 还没打分——不落事件，下一次结算成功后再判；
/// 名义关闭时刻 + 72 小时（`AppCoreConstants.Action.adoptionDeferralLimit`）后仍取不到才落 `unassessable`，证据记原因码。
///
/// 已知缺口（记在账本）：WHOOP 锻炼只在当日请求预算有余量时拉（`SettlementCoordinator` 的锻炼一步），库里没有「锻炼拉到了哪一刻」的
/// 水位，所以「WHOOP 那一天的锻炼还没拉到」判不出来、不会顺延；Apple 那一半照常。次日清晨结算的 48 h 回看窗通常已补上。
extension ActionService {

    // MARK: - 入口

    /// 判一轮，返回这一轮新落的采纳（调用方并进已有的，今天的决定据它认昨天的采纳）。
    /// - decisions：近期的有效决定（按周期）；只看决定时刻在近 `adoptionLookbackDays` 天内的。adoptions：已有的全部采纳（查重）。
    func judgeAdoptions(
        history: History, decisions: [String: DailyActionDecision], adoptions: [ActionAdoption], latestCycleID: String, at: Date
    ) async -> [ActionAdoption] {
        let earliest = at.addingTimeInterval(-TimeInterval(AppCoreConstants.Action.adoptionLookbackDays) * 86_400)
        let judgedCycles = Set(adoptions.compactMap(\.cycleID))
        let pending = decisions.values
            .filter { $0.decidedAt >= earliest && !judgedCycles.contains($0.cycleID) }
            .sorted { ($0.decidedAt, $0.cycleID) < ($1.decidedAt, $1.cycleID) }
        var recorded: [ActionAdoption] = []
        for decision in pending {
            guard let window = AdoptionJudge.window(for: decision, calendar: calendar) else { continue }
            let attempt = await attempt(decision, window: window, history: history, at: at)
            if let adoption = await finish(
                attempt, action: decision.action, cycleID: decision.cycleID, weekIndex: nil,
                nominalClose: nominalClose(decision, window: window), eventCycleID: decision.cycleID, at: at
            ) {
                recorded.append(adoption)
            }
        }
        recorded += await judgeWeeklyAdoptions(
            judgedWeeks: Set(adoptions.compactMap(\.weekIndex)), latestCycleID: latestCycleID, at: at
        )
        return recorded
    }

    // MARK: - 日动作

    /// 一条日动作决定的判定尝试（见类型注释的表）。
    func attempt(_ decision: DailyActionDecision, window: AdoptionWindow, history: History, at: Date) async -> ActionAdoptionAttempt {
        switch window {
        case .closesAt(let close):
            guard at >= close else { return .notDue }
            switch decision.action {
            case .walk: return await attemptWalk(decision, history: history)
            case .easyDay: return await attemptEasyDay(decision)
            case .bedtime, .extraSleep, .hold, .weeklyAerobic: return .notDue
            }
        case .nextMainSleep:
            let t = history.byCycle[decision.cycleID]?.dayIndex ?? decision.dayIndex
            guard let latest = history.days.last, latest.dayIndex > t else { return .notDue }
            let next = history.byIndex[t + 1]
            switch decision.action {
            case .bedtime:
                guard let x = decision.parameters.bedtimeMinuteOfDay else { return .judged(.unassessable, evidence: [:]) }
                let night = next?.lastNight
                return .judged(
                    AdoptionJudge.bedtime(targetMinuteOfDay: x, nextNight: night),
                    evidence: AdoptionJudge.bedtimeEvidence(targetMinuteOfDay: x, nextNight: night)
                )
            case .extraSleep:
                guard let m = decision.parameters.extraSleepMinutes else { return .judged(.unassessable, evidence: [:]) }
                let night = next?.lastNight
                // actions-v2（阶段 7 Task 27）：提前上床——次夜入睡对决定时的钟点（临时结算里入睡时刻已经在了，不顺延）。
                guard decision.libraryTag == ActionEngine.legacyLibraryTagV1 else {
                    let clock = decision.parameters.extraSleepBedtimeMinuteOfDay
                    return .judged(
                        AdoptionJudge.extraSleep(minutes: m, bedtimeMinuteOfDay: clock, nextNight: night),
                        evidence: AdoptionJudge.extraSleepEvidence(minutes: m, bedtimeMinuteOfDay: clock, nextNight: night)
                    )
                }
                guard let lastNight = history.byCycle[decision.cycleID]?.lastNight else {
                    return .judged(.unassessable, evidence: [:])
                }
                let evidence = AdoptionJudge.extraSleepEvidence(minutes: m, lastNight: lastNight, nextNight: night)
                if let next, next.isProvisional, night != nil, night?.totalSleepTime == nil {
                    return .deferred(reason: ActionAdoptionAttempt.inputPendingKey, evidence: evidence)
                }
                return .judged(AdoptionJudge.extraSleep(minutes: m, lastNight: lastNight, nextNight: night), evidence: evidence)
            case .walk, .easyDay, .hold, .weeklyAerobic:
                return .notDue
            }
        }
    }

    /// A：会话那条够了就不查步数（不因一次 HealthKit 读失败顺延）；否则当天 12:00–20:00 步数对个人基线——之前 28 天同一时段、跳过 TRAVEL 行
    ///（阶段 7 Task 27；`actions-v1` 的旧决定对前一天）。读不到 → 顺延。
    private func attemptWalk(_ decision: DailyActionDecision, history: History) async -> ActionAdoptionAttempt {
        guard let n = decision.parameters.walkMinutes else { return .judged(.unassessable, evidence: [:]) }
        let legacy = decision.libraryTag == ActionEngine.legacyLibraryTagV1
        let day = localDay(containing: decision.decidedAt)
        let adopted: Double
        do {
            adopted = try await adoptedWalkMinutes(in: day)
        } catch {
            logger.notice("A 的采纳：读实验单元失败，顺延：\(String(describing: error), privacy: .public)")
            return .deferred(reason: ActionAdoptionAttempt.readFailedKey, evidence: ["walkMinutes": Double(n)])
        }
        func evidence(today: Double?, yesterday: Double?, baseline: Double?, baselineDays: Int?) -> [String: Double] {
            legacy
                ? AdoptionJudge.walkEvidence(
                    minutes: n, adoptedWalkMinutes: adopted, stepsWindowToday: today, stepsWindowYesterday: yesterday
                )
                : AdoptionJudge.walkEvidence(
                    minutes: n, adoptedWalkMinutes: adopted, stepsWindowToday: today, stepsBaseline: baseline, baselineDays: baselineDays
                )
        }
        if adopted >= Double(n) {
            return .judged(
                AdoptionJudge.walk(minutes: n, adoptedWalkMinutes: adopted, stepsWindowToday: nil, stepsBaseline: nil),
                evidence: evidence(today: nil, yesterday: nil, baseline: nil, baselineDays: nil)
            )
        }
        let startHour = ActionConstants.Adoption.walkStepsWindowStartHour
        let endHour = ActionConstants.Adoption.walkStepsWindowEndHour
        func window(on start: Date) async throws -> Double? {
            try await sources.steps(localTime(hour: startHour, on: start), localTime(hour: endHour, on: start))
        }
        do {
            let today = try await window(on: day.start)
            if legacy {
                let previousDay = localDay(containing: day.start.addingTimeInterval(-1))
                let yesterday = try await window(on: previousDay.start)
                return .judged(
                    AdoptionJudge.walk(minutes: n, adoptedWalkMinutes: adopted, stepsWindowToday: today, stepsWindowYesterday: yesterday),
                    evidence: evidence(today: today, yesterday: yesterday, baseline: nil, baselineDays: nil)
                )
            }
            var windows: [Double?] = []
            var cursor = day
            for k in 1...ActionConstants.Adoption.walkBaselineDays {
                cursor = localDay(containing: cursor.start.addingTimeInterval(-1))
                if history.byIndex[decision.dayIndex - k]?.labels.contains(.travel) == true { continue }
                windows.append(try await window(on: cursor.start))
            }
            let baseline = AdoptionJudge.walkStepsBaseline(windows)
            let baselineDays = windows.compactMap { $0 }.filter(\.isFinite).count
            return .judged(
                AdoptionJudge.walk(minutes: n, adoptedWalkMinutes: adopted, stepsWindowToday: today, stepsBaseline: baseline),
                evidence: evidence(today: today, yesterday: nil, baseline: baseline, baselineDays: baselineDays)
            )
        } catch {
            logger.notice("A 的采纳：步数读不到，顺延：\(String(describing: error), privacy: .public)")
            return .deferred(
                reason: ActionAdoptionAttempt.readFailedKey, evidence: evidence(today: nil, yesterday: nil, baseline: nil, baselineDays: nil)
            )
        }
    }

    /// D：决定当地日开始的锻炼（两个来源的原始记录）。读不到 → 顺延，**绝不**当成没有锻炼。
    private func attemptEasyDay(_ decision: DailyActionDecision) async -> ActionAdoptionAttempt {
        let day = localDay(containing: decision.decidedAt)
        let workouts: [WorkoutRecord]
        do {
            workouts = try await sources.workoutRecords(day.start, day.end).filter { $0.start >= day.start && $0.start < day.end }
        } catch {
            logger.notice("D 的采纳：锻炼读不到，顺延：\(String(describing: error), privacy: .public)")
            return .deferred(reason: ActionAdoptionAttempt.readFailedKey, evidence: [:])
        }
        return .judged(AdoptionJudge.easyDay(workouts: workouts), evidence: AdoptionJudge.easyDayEvidence(workouts: workouts))
    }

    /// 决定当地日读书会话里已采纳（`walkAdopted == true`，段内步数 ≥ 80 × 段长）的走动段分钟：该日开始的实验单元的 `walkBeforeMinutes` 之和。
    private func adoptedWalkMinutes(in day: DateInterval) async throws -> Double {
        var minutes: Double = 0
        for row in try await store.experimentUnits(from: day.start, to: day.end) {
            guard let unit = try? ExperimentCodec.decodeUnit(row.payload) else {
                logger.notice("实验单元 \(row.unitID, privacy: .public) 解不开，A 的采纳不计它")
                continue
            }
            if unit.walkAdopted == true, let walk = unit.walkBeforeMinutes { minutes += Double(walk) }
        }
        return minutes
    }

    // MARK: - W

    /// 送出的 W 周报（`notificationSent` 里 `facts.actionID == "W"`）过 7 天后判一次；采纳事件挂最新结算周期。
    private func judgeWeeklyAdoptions(judgedWeeks: Set<Int>, latestCycleID: String, at: Date) async -> [ActionAdoption] {
        let sent: [NotificationRecord]
        do {
            sent = try await NotificationCoordinator.sentRecords(store: store).filter(Self.carriesWeeklyAction)
        } catch {
            logger.error("W 的采纳：读已送出的周报失败：\(String(describing: error), privacy: .public)")
            return []
        }
        var recorded: [ActionAdoption] = []
        var seen = Set<Int>()
        for record in sent {
            let week = weekIndex(of: record)
            guard !judgedWeeks.contains(week), seen.insert(week).inserted else { continue }
            let window = AdoptionJudge.weeklyInterval(deliverAt: record.deliverAt)
            guard at >= window.end else { continue }
            let attempt: ActionAdoptionAttempt
            do {
                let workouts = try await sources.workoutRecords(window.start, window.end)
                let samples = try await sources.vo2MaxSamples(window.start, window.end)
                let dates = AgeInputsBuilder.qualifiedVO2Samples(samples, now: window.end).map(\.date)
                attempt = .judged(
                    AdoptionJudge.weeklyAerobic(workouts: workouts, vo2SampleDates: dates, window: window),
                    evidence: AdoptionJudge.weeklyAerobicEvidence(workouts: workouts, vo2SampleDates: dates, window: window)
                )
            } catch {
                logger.notice("W 的采纳：锻炼或 VO2 max 读不到，顺延：\(String(describing: error), privacy: .public)")
                attempt = .deferred(reason: ActionAdoptionAttempt.readFailedKey, evidence: [:])
            }
            if let adoption = await finish(
                attempt, action: .weeklyAerobic, cycleID: nil, weekIndex: week, nominalClose: window.end,
                eventCycleID: latestCycleID, at: at
            ) {
                recorded.append(adoption)
            }
        }
        return recorded
    }

    /// 带周动作 W 的周报（只有 W 的、或发现 + W 的都算：W 都送出去了）。
    static func carriesWeeklyAction(_ record: NotificationRecord) -> Bool {
        record.kind == .weekly && record.facts.actionID == ActionID.weeklyAerobic.rawValue
    }

    /// 周报的周序号：从 id（`"weekly.<WeekIndex>"`）解出；解不出（不该发生）按送达时刻现算。
    func weekIndex(of record: NotificationRecord) -> Int {
        let prefix = AppCoreConstants.Notification.weeklyIDPrefix
        if record.id.hasPrefix(prefix), let week = Int(record.id.dropFirst(prefix.count)) { return week }
        return WeekIndex.index(of: record.deliverAt, calendar: calendar)
    }

    // MARK: - 落事件（含顺延）

    /// 判定完成 → 落；顺延 → 未到上限不落，到了落 `unassessable`（证据带原因码与 `deferralExpired`）；未到窗口 → 不落。
    /// 返回落下的那条（落库失败为 nil：下次结算重判；这条决定已有采纳——另一个实例刚落——为 nil、不重复落）。
    private func finish(
        _ attempt: ActionAdoptionAttempt, action: ActionID, cycleID: String?, weekIndex: Int?, nominalClose: Date,
        eventCycleID: String, at: Date
    ) async -> ActionAdoption? {
        let outcome: AdoptionOutcome
        var evidence: [String: Double]
        switch attempt {
        case .notDue:
            return nil
        case .judged(let judged, let judgedEvidence):
            outcome = judged
            evidence = judgedEvidence
        case .deferred(let reason, let partial):
            guard at >= nominalClose.addingTimeInterval(AppCoreConstants.Action.adoptionDeferralLimit) else { return nil }
            outcome = .unassessable
            evidence = partial
            evidence[reason] = 1
            evidence[ActionAdoptionAttempt.deferralExpiredKey] = 1
        }
        let adoption = ActionAdoption(
            cycleID: cycleID, weekIndex: weekIndex, action: action, outcome: outcome, evidence: evidence, evaluatedAt: at
        )
        do {
            // 查重与追加在库的 actor 里一次完成（另一个实例可能刚判完同一条）：日动作的采纳挂在决定的周期上，只查这一周期的；
            // W 的挂最新结算周期，按周序号查全部。
            let detail = try CanonicalJSON.encode(adoption)
            let written = try await store.appendEvent(
                cycleID: eventCycleID, kind: AppCoreConstants.Action.adoptionEventKind, at: at, sameCycleOnly: cycleID != nil
            ) { existing in
                ActionEventLog.alreadyJudged(adoption, in: existing) ? nil : detail
            }
            guard written != nil else {
                logger.notice("采纳已由别的实例落过（周期 \(cycleID ?? "-", privacy: .private(mask: .hash))，周 \(weekIndex.map(String.init) ?? "-", privacy: .public)），不重复落")
                return nil
            }
            return adoption
        } catch {
            logger.error("actionAdoption 落库失败（下次结算重判）：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    // MARK: - 当地日

    /// 顺延的名义关闭时刻：A、D 是窗口的 `closesAt`；B、C 取决定当地日的次日零点（当晚那一夜的名义终点）。
    func nominalClose(_ decision: DailyActionDecision, window: AdoptionWindow) -> Date {
        switch window {
        case .closesAt(let close): close
        case .nextMainSleep: localDay(containing: decision.decidedAt).end
        }
    }

    /// `date` 所在的当地日 [零点, 次日零点)（按当地日历；算不出时退回 86,400 秒）。
    func localDay(containing date: Date) -> DateInterval {
        let start = calendar.startOfDay(for: date)
        let next = calendar.date(byAdding: .day, value: 1, to: start).map { calendar.startOfDay(for: $0) }
            ?? start.addingTimeInterval(86_400)
        return DateInterval(start: start, end: next)
    }

    /// 当地日 `dayStart` 的钟面 `hour`:00（跨夏令时按当地钟点，与 `ActionSubtitle` 的时窗同一算法）。
    func localTime(hour: Int, on dayStart: Date) -> Date {
        calendar.date(bySettingHour: hour, minute: 0, second: 0, of: dayStart)
            ?? dayStart.addingTimeInterval(TimeInterval(hour) * 3_600)
    }
}
