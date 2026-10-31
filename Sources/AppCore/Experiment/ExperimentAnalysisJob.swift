import Experiment
import Foundation
import Ingestion
import ModelEngine
import os
import Storage
import VitalsCore

/// 每周一次的实验分析与生命周期推进（规格 9.3、9.2–9.4；阶段 4 计划 Task 10）：`WeeklyJobRunner` 在每个 ISO 周（周一起）
/// 第一次结算成功后调它。
///
/// 一次运行（第 w 周）：
/// 1. 实验关闭（`AppPreferences.experimentEnabled == false`）→ 什么也不做、正常返回：生命周期冻结（不推进、不回写，已定案的赢家
///    照旧经 `PersonalRhythm` 生效），不落事件。计划那边由 `ExperimentPlanner` 按 `SkipReason.disabled` 整场跳过。
/// 2. 状态里已记过第 w 周（或更晚）→ 返回（幂等：同一周重跑不重复写）。
/// 3. 截止 = 第 w 周周一 00:00（`calendar` 的当地时间）。只读**自己的周序号** < w 的单元：周序号按单元计划时记下的时区
///    （`ExperimentAnalysisInputsBuilder.calendar(for:base:)`，旧单元没有记就用 `calendar`，此时等价于 `plannedStart` 早于截止）——
///    换时区之后重跑，哪些单元属于哪一周不变。`asOf` 与生命周期的 `now` 都取截止——分析与状态只取决于库里的数据与周序号，
///    同一库同一周重跑逐位相同，与哪一刻跑无关。
/// 4. 引擎输出（最新的 `engineRun`）、快照的事后改标（`EngineSnapshot.relabels`：R1b 确认的 EXOGENOUS、R3 的 TRANSIENT_IMMUNE）、
///   周期记录与 journal 标签（饮酒，调节分析用）整理成 `AnalysisInputs`（`ExperimentAnalysisInputsBuilder`）→
///    `ExperimentAnalyzer.analyze` → 记起点（首个随机化单元）→ `ExperimentLifecycle.advance`。
/// 5. 一批写事件（单次 save）：有单元时一条 `experimentAnalysis`（detail = 分析，`ExperimentCodec`）；模式变了再加一条
///    `experimentLifecycle`（detail = 新状态）。事件挂在最新结算的周期上（库里没有为 ""），记录时刻取注入的 `now`。
///    然后存状态（`"experiment.lifecycle"`）。任何一步读写失败都抛出——运行器不记本周，下次结算补跑。
///
/// 事件与状态分两处写：事件落库后、状态存入前进程被杀，补跑会把同一周的（逐位相同的）分析再写一条；生命周期不会多计一票
///（状态没存，补跑从同一个旧状态推进到同一个新状态）。
public struct ExperimentAnalysisJob: WeeklyJob {
    public static let jobID = "experimentAnalysis"

    public var id: String { Self.jobID }
    public var everyWeeks: Int { 1 }

    private let store: VitalsStore
    private let defaults: SharedDefaults
    private let calendar: Calendar
    private let now: @Sendable () -> Date
    private static let logger = Logger(subsystem: "com.longroad.app", category: "experiment")

    /// 周序号换不成日期（不可能的公历配置）。
    public struct WeekStartUnavailable: Error, Equatable {
        public let weekIndex: Int
    }

    /// - `calendar`：与运行器同一个日历（周一换周、单元归日）；组合根传 app 的日历。
    /// - `now`：只用作事件的记录时刻。
    public init(store: VitalsStore, defaults: SharedDefaults, calendar: Calendar, now: @escaping @Sendable () -> Date) {
        self.store = store
        self.defaults = defaults
        self.calendar = calendar
        self.now = now
    }

    public func run(weekIndex: Int) async throws {
        guard AppPreferences.load(from: defaults).experimentEnabled else {
            Self.logger.notice("实验已关闭，本周不分析、生命周期冻结")
            return
        }
        let state = ExperimentLifecycleState.load(from: defaults)
        if let last = state.lastAnalyzedWeek, weekIndex <= last { return }
        guard let cutoff = Self.weekStart(weekIndex, calendar: calendar) else {
            throw WeekStartUnavailable(weekIndex: weekIndex)
        }

        // 单元按自己的时区归周：库里先多取到截止之后 `unitWeekMargin`，再逐个比周序号。
        let units = try await store.experimentUnits(from: .distantPast, to: cutoff.addingTimeInterval(Self.unitWeekMargin))
            .compactMap(Self.decode)
            .filter { unit in
                WeekIndex.index(of: unit.plannedStart, calendar: ExperimentAnalysisInputsBuilder.calendar(for: unit, base: calendar)) < weekIndex
            }
        let inputs = try await analysisInputs(units: units)
        let analysis = ExperimentAnalyzer.analyze(inputs, asOf: cutoff)
        let advanced = ExperimentLifecycle.advance(
            ExperimentLifecycle.noteStart(state, units: units), analysis: analysis, weekIndex: weekIndex, now: cutoff
        )

        let cycleID = try await store.latestSettlement()?.cycleID ?? ""
        let at = now()
        var entries: [(cycleID: String, kind: String, detail: Data, at: Date)] = []
        if !units.isEmpty {
            let detail = try ExperimentCodec.encode(analysis)
            entries.append((cycleID: cycleID, kind: AppCoreConstants.ExperimentData.analysisEventKind, detail: detail, at: at))
        }
        if advanced.modes != state.modes {
            let detail = try ExperimentCodec.encode(advanced)
            entries.append((cycleID: cycleID, kind: AppCoreConstants.ExperimentData.lifecycleEventKind, detail: detail, at: at))
            Self.logger.notice("实验生命周期模式变化：\(Self.describe(advanced.modes), privacy: .public)")
        }
        try await store.appendEvents(entries)
        try advanced.save(to: defaults)
    }

    /// 第 `weekIndex` 周的周一 00:00（`calendar` 的当地时间）= `WeekIndex` 纪元 + 7 · weekIndex 天。
    public static func weekStart(_ weekIndex: Int, calendar: Calendar) -> Date? {
        guard let epoch = calendar.date(from: WeekIndex.epochComponents) else { return nil }
        return calendar.date(byAdding: .day, value: 7 * weekIndex, to: calendar.startOfDay(for: epoch))
    }

    // MARK: - 私有

    /// 单元按自己的时区归周时，库里多取到截止之后多久：两个时区的 UTC 偏移最多差 36 h（各 ±18 h，`TimeZone` 的上限），
    /// 自己的周序号 < w 的单元一定早于截止 + 36 h；再留半天给夏令时。
    private static let unitWeekMargin: TimeInterval = 48 * 3_600

    /// 单元用得到的周期记录、引擎输出与快照改标：从最早单元往前回看 `analysisContextLookback`（见该常量）。没有单元时不读。
    private func analysisInputs(units: [ExperimentUnit]) async throws -> AnalysisInputs {
        guard let earliest = units.map(\.plannedStart).min() else {
            return ExperimentAnalysisInputsBuilder.inputs(units: [], outputs: [:], cycles: [], calendar: calendar)
        }
        let from = earliest.addingTimeInterval(-AppCoreConstants.ExperimentData.analysisContextLookback)
        let cycles = try await Self.contextCycles(store: store, from: from)
        let needed = ExperimentAnalysisInputsBuilder.neededCycles(units: units, cycles: cycles)
        // Only the needed rows' events (still those recorded since `from`): after a full replay every day's `engineRun` is
        // recorded anew, and the recording time alone fetched the whole history.
        let events = try await store.events(kind: EngineService.engineRunEventKind, cycleIDs: needed, recordedSince: from)
        let outputs = ExperimentAnalysisInputsBuilder.latestOutputs(events, cycles: needed)
        // journal 标签（规格 11.7，调节分析的 alcohol 一项）：与周期同一回看起点，再放宽对齐容差——起点最早的那个周期的标签
        // 可以比它早一点点。
        let tags = try await store.journalTags(
            from: from.addingTimeInterval(-AppCoreConstants.ExperimentData.journalCycleMatchTolerance), to: .distantFuture
        )
        return ExperimentAnalysisInputsBuilder.inputs(
            units: units, outputs: outputs, cycles: cycles, calendar: calendar, journalTags: tags, relabels: try await relabels()
        )
    }

    /// 分析用的周期表：开始不早于 `from` 的全部周期，再加 `from` 之前的最后一个（阶段 4b 收口闸，R4-C-4 的边界）。
    /// 占位日的旅行倒计时（`PlaceholderTravel`）里，窗内第一个周期的时区偏移差要对着**它之前的最后一个真实周期**算——没戴 WHOOP 的
    /// 空洞跨过 `from` 时那个周期在窗外，只取窗内会把这次换时区当成 0、倒计时里的占位日判成合格，与引擎的标签序列器不同。多取一个就够：
    /// 它自己留下的倒计时至多 7 行（每行 ≤ 36 h）后走完，早于最早的单元；单元只锚定 14 天内的周期（`analysisContextLookback`），
    /// 落不到它上面。
    static func contextCycles(store: VitalsStore, from: Date) async throws -> [CycleRecord] {
        let window = try await store.cycles(from: from, to: .distantFuture)
        guard let reference = try await store.latestCycle(before: from) else { return window }
        return [reference] + window
    }

    /// 引擎快照里的事后改标（收口 M2）。读法与回退同 `EngineService.currentRelabels()` 读库的那一支：库里的 `_snapshot` 行解出
    /// `EngineSnapshot.relabels`（快照版本旧了也照用——改标是历史事实）；没有这一行为空，解不开记日志、按空。本作业只在结算成功
    ///（引擎刚存过快照）之后跑，库里的就是最近一次运行的。读库失败照抛（运行器不记本周、下次补跑），与本作业其余读库一致。
    private func relabels() async throws -> [Int: ContextLabel] {
        guard let row = try await store.loadEngineSnapshot() else { return [:] }
        do {
            return try JSONDecoder().decode(EngineSnapshot.self, from: row.data).relabels
        } catch {
            Self.logger.error("引擎快照解不开，本周分析按没有事后改标：\(String(describing: error), privacy: .public)")
            return [:]
        }
    }

    private static func decode(_ row: ExperimentUnitSnapshot) -> ExperimentUnit? {
        do {
            return try ExperimentCodec.decodeUnit(row.payload)
        } catch {
            logger.error("实验单元 \(row.unitID, privacy: .public) 解不开，本周分析跳过它：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    private static func describe(_ modes: [ExperimentFactor: FactorMode]) -> String {
        ExperimentFactor.allCases.map { "\($0.rawValue)=\((modes[$0] ?? .randomized).rawValue)" }.joined(separator: ", ")
    }
}
