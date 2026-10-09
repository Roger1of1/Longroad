import Foundation
import Ingestion
import Insights
import ModelEngine
import Storage
import VitalsCore

extension InsightsService {

    // MARK: - 行为关联（阶段 7 Task 25，裁定 R-P7-31）

    /// 回看多少天的记录：关联窗 120 天 + 个人窗 60 天（步数中位、负荷百分位）+ 前一天与次夜的余量。
    static let associationLookbackDays = InsightsConstants.Associations.windowDays + InsightsConstants.Associations.personalWindowDays + 3

    /// 第 `weekIndex` 周此刻有效的一次行为关联（这一周最后一条 `behaviorAssociations` 事件）；没有或读不到为 nil。
    public func behaviorAssociations(weekIndex: Int) async -> BehaviorAssociationRun? {
        do {
            return try await Self.associationRuns(store: store).last { $0.weekIndex == weekIndex }
        } catch {
            logger.error("读行为关联失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 算第 `weekIndex` 周（周一…周日，`calendar` 的周界）的行为关联：窗截至这一周的周日（行为日），近 120 天；落 `behaviorAssociations`
    /// 事件（与这一周最后一条相同就不落，幂等）。周任务（`BehaviorAssociationJob`）在下一周的第一次结算成功后调它，排在周报之前——
    /// 周报第五句的「试一试」读同一周这一份。自我实验排程的种子 = 引擎种子（App Group 的 `engine.seed`；还没有时 0）。读库失败照抛。
    @discardableResult
    public func assembleBehaviorAssociations(weekIndex: Int, calendar: Calendar) async throws -> BehaviorAssociationRun {
        guard let start = ExperimentAnalysisJob.weekStart(weekIndex, calendar: calendar) else {
            throw ExperimentAnalysisJob.WeekStartUnavailable(weekIndex: weekIndex)
        }
        let asOf = LocalDay(date: start, calendar: calendar).adding(days: 6)
        let days = try await BehaviorDays.table(behaviorFacts(asOf: asOf))
        let seed = preferences.defaults.string(forKey: EngineSeed.defaultsKey).flatMap(UInt64.init) ?? 0
        let evaluated = BehaviorAssociationRunner.evaluate(days: days, asOf: asOf, behaviors: BehaviorKey.allCases.map(\.rawValue)).count
        let run = BehaviorAssociationRun(
            weekIndex: weekIndex, asOf: asOf, evaluatedPairs: evaluated,
            associations: BehaviorAssociationRunner.associations(days: days, asOf: asOf, seed: seed)
        )
        let detail = try CanonicalJSON.encode(run)
        let cycleID = try await store.latestSettlement()?.cycleID ?? ""
        try await store.appendEvent(cycleID: cycleID, kind: BehaviorAssociationRun.eventKind, at: now(), sameCycleOnly: false) { existing in
            let latest = existing.last { (try? CanonicalJSON.decode(BehaviorAssociationRun.self, from: $0.detail))?.weekIndex == weekIndex }
            return latest?.detail == detail ? nil : detail
        }
        return run
    }

    /// 全部行为关联（解不开的跳过），按记录时刻升序。
    static func associationRuns(store: VitalsStore) async throws -> [BehaviorAssociationRun] {
        try await store.events(kind: BehaviorAssociationRun.eventKind).compactMap {
            try? CanonicalJSON.decode(BehaviorAssociationRun.self, from: $0.detail)
        }
    }

    /// 截至 `asOf` 的行为日原料（读库；`BehaviorFactsBuilder`）。
    func behaviorFacts(asOf: LocalDay) async throws -> [BehaviorDayFacts] {
        let earliest = Date(timeIntervalSince1970: TimeInterval(asOf.dayNumber - Self.associationLookbackDays) * 86_400)
        let latest = Date(timeIntervalSince1970: TimeInterval(asOf.dayNumber + 3) * 86_400)
        let cycles = try await store.cycles(from: .distantPast, to: latest)
        let windowCycleIDs = Set(cycles.filter { $0.start >= earliest }.map(\.cycleID.rawValue))
        let outputs = DailyReportAssembler.latestOutputs(
            in: try await store.events(kind: EngineService.engineRunEventKind, cycleIDs: windowCycleIDs)
        )
        let decoder = JSONDecoder()
        let activities = try await store.events(kind: ActivityEquivalentsEvent.kind, from: earliest, to: latest).compactMap {
            try? decoder.decode(ActivityEquivalentsEvent.self, from: $0.detail)
        }
        let facts = BehaviorFactsBuilder.facts(
            cycles: cycles, sleeps: try await store.sleeps(from: earliest, to: latest),
            recoveries: try await store.recoveries(forCycles: cycles.map(\.cycleID)),
            appleDailies: try await store.appleDailies(from: earliest, to: latest), outputs: outputs,
            relabels: await sources.relabels(), workouts: try await store.whoopWorkouts(from: earliest, to: latest),
            journalTags: try await store.journalTags(from: earliest.addingTimeInterval(-86_400), to: latest),
            checkIns: try await FeelCheckInService.checkIns(store: store), activities: activities, holidays: sources.holidays,
            hardwareChanges: try await HardwareChanges.all(registered: sources.hardwareChanges(), store: store)
        )
        return facts.filter { $0.day <= asOf }
    }
}
