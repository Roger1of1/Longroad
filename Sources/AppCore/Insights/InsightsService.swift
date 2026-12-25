import ActionEngine
import AgeEngine
import Foundation
import Ingestion
import Insights
import ModelEngine
import os
import SceneEngine
import Storage
import VitalsCore

/// 数据产品在主 app 进程里的服务（阶段 7 Task 19，裁定 R-P7-2、R-P7-3）：详情层的读口，以及结算之后才能做的两件事。
///
/// **分工**：当天报告的核心（覆盖、基线深度、haze、置信、持续档、显示档、粘性与修订）在结算时由 Ingestion 建好、与 `statusTier` 同一步
/// 写下（`SettlementCoordinator.writeSettlement`）——画面与详情的档从同一处来。本服务只做结算之后才有的：
/// 1. **补齐**（`afterSettlement`，触发中枢在动作一步之后、场景刷新之前调）：今天的动作行（`actionDecision` 的最后一条）、数据说明
///    （跨源偏移、换了设备）、感觉摘要（这天的打卡：结算前就打了卡的也在这里补上，Task 22）、动作引擎的版本、身体年龄（结算行上的周估计按
///    T7 的呈现类别分类，`InsightsInputsBuilder.bodyAge`；关闭身体年龄时为 nil，已补上的也清掉）、准备度的解释（T20，按这一份的显示档排，
///    `InsightsService+Readiness`）。在库的 actor 里原子地「取最后一份 → 补齐 → 不同才落」（`DailyReportLog.update`）：决定画面的字段
///    原样保留，补齐改不了档。
///
/// 读口（`report(for:)`、`reports(days:)`）在关闭身体年龄时不给 `bodyAge`（关之前补上的也不给；事件原样留着，关了再开历史都在）。
/// 2. **升版重算历史**（用户需求 P0-1「模型版本变化时重算历史并标注」）：补齐成功、今天的报告已是当前版本（引擎已按新版跑过）、且
///    App Group 里「查过历史的版本」记号不是当前的三个版本时查一次（风险名单审查第 7 条：查完就记，之后每次启动不再整表读）；最后一份报告的
///    ModelEngine / AgeEngine / Insights 版本不是当前的周期，按库重建（`DailyReportAssembler.rebuiltInputs`，与结算时同一个纯函数）、
///    带上旧报告的补齐字段、经粘性得到 `revision(engineUpgraded)`（上过屏的档照样粘住）。逐周期在库的 actor 里一步写（与补齐同一种
///    一步式：此刻最新的一份已是当前版本——并发的结算刚落了新核心——就不写）。重建不了的周期（缺行、结算或引擎输出）跳过，记号照记。
///
/// 读库或落事件失败只记日志、不向上抛（触发是尽力而为，下一次结算会再来）。时刻只经注入的 `now`。
public actor InsightsService {

    let store: VitalsStore
    let sources: InsightsSources
    /// App Group 偏好：「关闭身体年龄」（`AppPreferences.bodyAgeOptOut`，每次补齐与读报告时读一次）与「查过历史的版本」记号。
    let preferences: SharedDefaults
    let now: @Sendable () -> Date
    let logger = Logger(subsystem: "com.longroad.app", category: "insights")
    /// 本进程查过升版重算没有（类型注释第 2 条；另有跨进程的记号，`AppCoreConstants.Reports.historyCheckedDefaultsKey`）。
    private var historyChecked = false

    /// 生产装配（计划 Task 19 的签名；Task 23 加档案的基线选项与假日表，缺省与男性档案、只判星期相同）：外部量走 `InsightsSources.live`。
    public init(
        store: VitalsStore, engine: EngineService, preferences: SharedDefaults, now: @escaping @Sendable () -> Date,
        baselineOptions: BaselineOptions = .standard, holidays: HolidayCalendar = .weekdayOnly, ageYears: Double? = nil
    ) {
        self.init(
            store: store,
            sources: .live(
                engine: engine, preferences: preferences, baselineOptions: baselineOptions, holidays: holidays, ageYears: ageYears
            ),
            preferences: preferences, now: now
        )
    }

    /// 外部量由调用方给（测试注入假的）。
    public init(store: VitalsStore, sources: InsightsSources, preferences: SharedDefaults, now: @escaping @Sendable () -> Date) {
        self.store = store
        self.sources = sources
        self.preferences = preferences
        self.now = now
    }

    /// 当前各包的版本（报告的 `versions`）。
    public static var currentVersions: EngineVersions {
        EngineVersions(
            model: ModelEngine.version, age: AgeEngine.version, scene: SceneEngine.version, action: ActionEngine.version,
            insights: Insights.version
        )
    }

    // MARK: - 结算之后

    /// 补齐 `cycleID` 的报告，需要时升版重算历史（类型注释）。返回这个周期此刻有效的报告；没有（旧周期、报告核心没建成）为 nil。
    @discardableResult
    public func afterSettlement(cycleID: CycleID) async -> DailyReport? {
        let signposter = AppCoreSignposts.pipeline
        let interval = signposter.beginInterval("reportCompletion", id: signposter.makeSignpostID())
        defer { signposter.endInterval("reportCompletion", interval) }
        let at = now()
        let report: DailyReport?
        do {
            report = try await enrich(cycleID: cycleID, at: at)
        } catch {
            logger.error("补齐当天的报告失败：\(String(describing: error), privacy: .public)")
            return nil
        }
        if !historyChecked, let report, !ReportStickiness.versionsDiffer(report.versions, Self.currentVersions) {
            historyChecked = true
            let marker = Self.historyMarker(Self.currentVersions)
            guard preferences.data(forKey: AppCoreConstants.Reports.historyCheckedDefaultsKey) != marker else { return report }
            do {
                let count = try await recomputeOutdatedHistory(excluding: cycleID, at: at)
                preferences.set(marker, forKey: AppCoreConstants.Reports.historyCheckedDefaultsKey)
                if count > 0 { logger.notice("升版重算了 \(count, privacy: .public) 份历史报告") }
            } catch {
                historyChecked = false
                logger.error("升版重算历史报告失败，下次结算再试：\(String(describing: error), privacy: .public)")
            }
        }
        return report
    }

    // MARK: - 详情层的读口

    /// 一个周期此刻有效的报告（最后一条）；读不到为 nil。
    public func report(for cycleID: CycleID) async -> DailyReport? {
        do {
            return try await DailyReportLog.latest(store: store, cycleID: cycleID).map(presented)
        } catch {
            logger.error("读报告失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 当地日落在 `days` 里的报告，每个周期一份（最后一条），按日升序。
    public func reports(days: ClosedRange<LocalDay>) async -> [DailyReport] {
        do {
            return try await DailyReportLog.latestReports(store: store).filter { days.contains($0.day) }.map(presented)
        } catch {
            logger.error("读报告失败：\(String(describing: error), privacy: .public)")
            return []
        }
    }

    // MARK: - 私有

    /// 关闭身体年龄时去掉报告里的 `bodyAge`（读口用；类型注释）。
    private func presented(_ report: DailyReport) -> DailyReport {
        guard report.bodyAge != nil, AppPreferences.load(from: preferences).bodyAgeOptOut else { return report }
        return report.enriched(
            bodyAge: nil, action: report.action, feel: report.feel, dataNotes: report.dataNotes, actionVersion: report.versions.action
        )
    }

    /// 补齐（类型注释第 1 条）。这个周期还没有报告（旧周期、报告核心没建成）→ nil。
    private func enrich(cycleID: CycleID, at: Date) async throws -> DailyReport? {
        guard let current = try await DailyReportLog.latest(store: store, cycleID: cycleID) else { return nil }
        let bodyAge = AppPreferences.load(from: preferences).bodyAgeOptOut
            ? nil
            : try await store.settlement(forCycle: cycleID).flatMap(InsightsInputsBuilder.bodyAge)
        let decision = ActionEventLog.lastDecision(
            in: try await store.events(kind: AppCoreConstants.Action.decisionEventKind, cycleIDs: [cycleID.rawValue])
        )
        let action = decision.map(InsightsInputsBuilder.actionLine)
        let notes = InsightsInputsBuilder.dataNotes(
            crossSource: await sources.crossSource(),
            hardwareChanges: try await HardwareChanges.all(registered: sources.hardwareChanges(), store: store), day: current.day,
            calendar: Calendar.deterministic(offset: try await timezoneOffset(of: cycleID, near: current.day))
        )
        let version = ActionEngine.version
        let checkIns = try await FeelCheckInService.checkIns(store: store)
        let readiness = await readinessContextIfReadable(days: current.day...current.day)
        let options = sources.baselineOptions
        let written = try await DailyReportLog.update(cycleID: cycleID, at: at, store: store) { latest in
            let feel = FeelCheckInRules.summary(
                checkIns: FeelCheckInRules.checkIns(for: latest, in: checkIns), displayTier: latest.displayTier
            )
            let enriched = latest.enriched(bodyAge: bodyAge, action: action, feel: feel, dataNotes: notes, actionVersion: version)
            return Self.explaining(enriched, context: readiness, options: options)
        }
        if let written { return written }
        return try await DailyReportLog.latest(store: store, cycleID: cycleID)
    }

    /// 升版重算（类型注释第 2 条）。返回重算的份数。
    private func recomputeOutdatedHistory(excluding cycleID: CycleID, at: Date) async throws -> Int {
        let current = Self.currentVersions
        var eventsByCycle: [String: [EventLogSnapshot]] = [:]
        for event in try await store.events(kind: DailyReport.eventKind) {
            eventsByCycle[event.cycleID, default: []].append(event)
        }
        let outdated = eventsByCycle.keys.sorted().compactMap { key -> DailyReport? in
            guard let latest = DailyReportLog.reports(in: eventsByCycle[key] ?? []).last, latest.cycleID != cycleID,
                  ReportStickiness.versionsDiffer(latest.versions, current) else { return nil }
            return latest
        }
        guard !outdated.isEmpty else { return 0 }
        let history = try await ReportHistory.load(store: store)
        let relabels = await sources.relabels()
        let options = sources.baselineOptions
        // 解释（T20）：按日升序重算，之前的显示档随刚写下的更新；最后今天那份的档位变化也随之重给。
        let today = try await DailyReportLog.latest(store: store, cycleID: cycleID)
        let days = outdated.map(\.day) + (today.map { [$0.day] } ?? [])
        let readiness = await readinessContextIfReadable(days: (days.min() ?? outdated[0].day)...(days.max() ?? outdated[0].day))
        var cores: [(cycleID: CycleID, core: DailyReport)] = []
        for old in outdated.sorted(by: { ($0.day, $0.cycleID.rawValue) < ($1.day, $1.cycleID.rawValue) }) {
            guard let inputs = DailyReportAssembler.rebuiltInputs(
                cycleID: old.cycleID, history: history, settlementKind: old.settlementKind, generatedAt: at, versions: current,
                relabels: relabels
            ) else {
                logger.notice("历史报告的周期在库里缺行、结算或引擎输出，不重算")
                continue
            }
            cores.append((old.cycleID, DailyReportBuilder.build(inputs)))
        }
        // D7 (8 November 2026): every revision in one store call (one read of the two report kinds, one save) instead of one
        // call, one scan of the event table and one save per cycle. The decisions are the old loop's (`rebuiltRevisions`).
        let todayID: CycleID? = today == nil ? nil : cycleID
        let rebuiltCores = cores
        var cycles = Set(rebuiltCores.map(\.cycleID.rawValue))
        if let todayID { cycles.insert(todayID.rawValue) }
        guard !cycles.isEmpty else { return 0 }
        let written = try await store.appendEvents(cycleIDs: cycles, reading: DailyReportLog.kinds, at: at) { existing in
            try Self.rebuiltRevisions(
                cores: rebuiltCores, today: todayID, existing: existing, context: readiness, current: current, options: options
            )
        }
        return written.filter { $0.cycleID != todayID?.rawValue }.count
    }

    /// The revisions of an upgrade's rebuild (D7), decided inside the store's one call from what it holds now, exactly as the
    /// per-cycle calls before decided them: in day order, each cycle whose latest report is still of other versions (a
    /// concurrent settlement may have written a current one) gets its rebuilt core with the latest one's enrichments, made
    /// sticky against its previous reports and its shown mark, and explained with the readiness context, which then holds that
    /// revision as it reads back from the store, so the later days' explanations follow it; a revision equal to the latest is
    /// not written. Last, today's latest report is explained again with the final context. Returns the events to append.
    static func rebuiltRevisions(
        cores: [(cycleID: CycleID, core: DailyReport)], today: CycleID?, existing: [String: [String: [EventLogSnapshot]]],
        context initial: ReadinessContext?, current: EngineVersions, options: BaselineOptions
    ) throws -> [(cycleID: String, events: [VitalsStore.PendingEvent])] {
        var context = initial
        var revisions: [(cycleID: String, events: [VitalsStore.PendingEvent])] = []
        for (cycleID, core) in cores {
            let events = existing[cycleID.rawValue] ?? [:]
            let previous = DailyReportLog.reports(in: events[DailyReport.eventKind] ?? [])
            // 此刻最新的一份已是当前版本（并发的结算刚落了新核心）→ 不写。
            guard let latest = previous.last, ReportStickiness.versionsDiffer(latest.versions, current) else { continue }
            let rebuilt = core.enriched(
                bodyAge: latest.bodyAge, action: latest.action, feel: latest.feel, dataNotes: latest.dataNotes,
                actionVersion: current.action
            )
            let shown = DailyReportLog.shownMark(in: events[ReportShown.eventKind] ?? [])
            let next = explaining(ReportStickiness.resolve(new: rebuilt, previous: previous, shown: shown), context: context, options: options)
            guard next != latest else { continue }
            let encoded = try CanonicalJSON.encode(next)
            revisions.append((cycleID.rawValue, [(DailyReport.eventKind, encoded)]))
            let stored = try CanonicalJSON.decode(DailyReport.self, from: encoded)
            context?.reports[stored.cycleID] = stored
        }
        if let today, let context,
           let latest = DailyReportLog.reports(in: existing[today.rawValue]?[DailyReport.eventKind] ?? []).last {
            let next = explaining(latest, context: context, options: options)
            if next != latest {
                revisions.append((today.rawValue, [(DailyReport.eventKind, try CanonicalJSON.encode(next))]))
            }
        }
        return revisions
    }

    /// 「查过历史的版本」记号的内容：三个决定报告数值的版本（`ReportStickiness.versionsDiffer` 同一口径）。
    static func historyMarker(_ versions: EngineVersions) -> Data {
        Data("\(versions.model)|\(versions.age)|\(versions.insights)".utf8)
    }

    /// 周期自己的时区偏移（数据说明的当地日用）：在报告日前后两天的周期里按周期号找；找不到按 0（只影响「换了设备」落在哪一天）。
    private func timezoneOffset(of cycleID: CycleID, near day: LocalDay) async throws -> TimeInterval {
        let midnight = Date(timeIntervalSince1970: TimeInterval(day.dayNumber) * 86_400)
        let cycles = try await store.cycles(from: midnight.addingTimeInterval(-2 * 86_400), to: midnight.addingTimeInterval(3 * 86_400))
        return cycles.first { $0.cycleID == cycleID }?.timezoneOffset ?? 0
    }
}
