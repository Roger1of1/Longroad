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
///    （跨源偏移、换了设备）、感觉摘要（这天的打卡：结算前就打了卡的也在这里补上，Task 22）、动作引擎的版本；身体年龄等 T7 的呈现类别。在库的 actor 里原子地「取最后一份 → 补齐 →
///    不同才落」（`DailyReportLog.update`）：决定画面的字段原样保留，补齐改不了档。
/// 2. **升版重算历史**（用户需求 P0-1「模型版本变化时重算历史并标注」）：每个进程第一次补齐成功、且今天的报告已是当前版本（引擎已按新版
///    跑过）时查一次；最后一份报告的 ModelEngine / AgeEngine / Insights 版本不是当前的周期，按库重建（`DailyReportAssembler.rebuiltInputs`，
///    与结算时同一个纯函数）、带上旧报告的补齐字段，经粘性得到 `revision(engineUpgraded)`（上过屏的档照样粘住），一次批量落事件。
///
/// 读库或落事件失败只记日志、不向上抛（触发是尽力而为，下一次结算会再来）。时刻只经注入的 `now`。
public actor InsightsService {

    let store: VitalsStore
    let sources: InsightsSources
    /// App Group 偏好（T7 的「关闭身体年龄」等在这里读；Task 19 只随签名带着）。
    private let preferences: SharedDefaults
    private let now: @Sendable () -> Date
    let logger = Logger(subsystem: "com.longroad.app", category: "insights")
    /// 本进程查过升版重算没有（类型注释第 2 条）。
    private var historyChecked = false

    /// 生产装配（计划 Task 19 的签名；Task 23 加档案的基线选项与假日表，缺省与男性档案、只判星期相同）：外部量走 `InsightsSources.live`。
    public init(
        store: VitalsStore, engine: EngineService, preferences: SharedDefaults, now: @escaping @Sendable () -> Date,
        baselineOptions: BaselineOptions = .standard, holidays: HolidayCalendar = .weekdayOnly
    ) {
        self.init(
            store: store,
            sources: .live(engine: engine, preferences: preferences, baselineOptions: baselineOptions, holidays: holidays),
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
            do {
                let count = try await recomputeOutdatedHistory(excluding: cycleID, at: at)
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
            return try await DailyReportLog.latest(store: store, cycleID: cycleID)
        } catch {
            logger.error("读报告失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 当地日落在 `days` 里的报告，每个周期一份（最后一条），按日升序。
    public func reports(days: ClosedRange<LocalDay>) async -> [DailyReport] {
        do {
            return try await DailyReportLog.latestReports(store: store).filter { days.contains($0.day) }
        } catch {
            logger.error("读报告失败：\(String(describing: error), privacy: .public)")
            return []
        }
    }

    // MARK: - 私有

    /// 补齐（类型注释第 1 条）。这个周期还没有报告（旧周期、报告核心没建成）→ nil。
    private func enrich(cycleID: CycleID, at: Date) async throws -> DailyReport? {
        guard let current = try await DailyReportLog.latest(store: store, cycleID: cycleID) else { return nil }
        let decision = ActionEventLog.lastDecision(
            in: try await store.events(kind: AppCoreConstants.Action.decisionEventKind, cycleIDs: [cycleID.rawValue])
        )
        let action = decision.map(InsightsInputsBuilder.actionLine)
        let notes = InsightsInputsBuilder.dataNotes(
            crossSource: await sources.crossSource(), hardwareChanges: sources.hardwareChanges(), day: current.day,
            calendar: Calendar.deterministic(offset: try await timezoneOffset(of: cycleID, near: current.day))
        )
        let version = ActionEngine.version
        let checkIns = try await FeelCheckInService.checkIns(store: store)
        let written = try await DailyReportLog.update(cycleID: cycleID, at: at, store: store) { latest in
            let feel = FeelCheckInRules.summary(
                checkIns: FeelCheckInRules.checkIns(for: latest.day, in: checkIns), displayTier: latest.displayTier
            )
            return latest.enriched(bodyAge: latest.bodyAge, action: action, feel: feel, dataNotes: notes, actionVersion: version)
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
        let outdated = eventsByCycle.keys.sorted().compactMap { key -> (latest: DailyReport, previous: [DailyReport])? in
            let reports = DailyReportLog.reports(in: eventsByCycle[key] ?? [])
            guard let latest = reports.last, latest.cycleID != cycleID,
                  ReportStickiness.versionsDiffer(latest.versions, current) else { return nil }
            return (latest, reports)
        }
        guard !outdated.isEmpty else { return 0 }
        let history = try await ReportHistory.load(store: store)
        let relabels = await sources.relabels()
        var shownAt: [String: Date] = [:]
        for event in try await store.events(kind: ReportShown.eventKind) where shownAt[event.cycleID] == nil {
            shownAt[event.cycleID] = event.recordedAt
        }
        var entries: [(cycleID: String, kind: String, detail: Data, at: Date)] = []
        for (old, previous) in outdated {
            guard let inputs = DailyReportAssembler.rebuiltInputs(
                cycleID: old.cycleID, history: history, settlementKind: old.settlementKind, generatedAt: at, versions: current,
                relabels: relabels
            ) else {
                logger.notice("历史报告的周期在库里缺行、结算或引擎输出，不重算")
                continue
            }
            let rebuilt = DailyReportBuilder.build(inputs).enriched(
                bodyAge: old.bodyAge, action: old.action, feel: old.feel, dataNotes: old.dataNotes, actionVersion: current.action
            )
            let resolved = ReportStickiness.resolve(new: rebuilt, previous: previous, shownAt: shownAt[old.cycleID.rawValue])
            entries.append((old.cycleID.rawValue, DailyReport.eventKind, try CanonicalJSON.encode(resolved), at))
        }
        try await store.appendEvents(entries)
        return entries.count
    }

    /// 周期自己的时区偏移（数据说明的当地日用）：在报告日前后两天的周期里按周期号找；找不到按 0（只影响「换了设备」落在哪一天）。
    private func timezoneOffset(of cycleID: CycleID, near day: LocalDay) async throws -> TimeInterval {
        let midnight = Date(timeIntervalSince1970: TimeInterval(day.dayNumber) * 86_400)
        let cycles = try await store.cycles(from: midnight.addingTimeInterval(-2 * 86_400), to: midnight.addingTimeInterval(3 * 86_400))
        return cycles.first { $0.cycleID == cycleID }?.timezoneOffset ?? 0
    }
}
