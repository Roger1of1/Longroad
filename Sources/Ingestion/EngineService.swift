import Foundation
import ModelEngine
import os
import Storage
import VitalsCore

/// 驱动 `ModelEngine` 的服务：从存储建行 → 决定重放还是推进 → 落事件 → 存快照（规格 11.2 的 Feature Store → ModelEngine 一段）。
///
/// # 行与下标（Task 14 风险闸的调用约定，逐字遵守）
///
/// 每次运行都从库里**第一个**周期建到目标周期，缺失周期用占位行补齐，`advance` 的 `t` 是绝对下标。快照里
/// `lastDayIndex` / `firstScoredDay` / `relabels` 的键 / `lastCalibrationDay` / `lastRedDay` / `alarmDay` /
/// `swc.lastRecomputeDay` 全是绝对周期序号——任何窗口式切片（「最近 60 行 + 新增」）都会让行为层永久屏蔽、
/// 红色永不确认、改标失效。代价可忽略：行是内存值，一年 365 行，读库四次范围 / 批量查询。
///
/// # 增量还是重放
///
/// 增量路径要**同时**满足四个前置条件，任一不满足就全量重放（`EngineReplayReason` 记下是哪一条）：
/// (i) `rows[snapshot.lastDayIndex].cycleID == snapshot.lastCycleID`（回填插入了更早周期就错位）；
/// (ii) 目标下标 > `lastDayIndex`（同日重跑：临时→正式、修正、I1）；
/// (iii) `rows[0...lastDayIndex]` 内容与上次一致——引擎自己看不出来，由调用方在目标之前的周期的记录 `.replaced`
///       （上一周期闭合、回看窗内别的睡眠被编辑）或 Apple 日聚合有新内容时传 `forceReplay`（承接清单 I1）；
///       目标自己的记录变了不必 `forceReplay`：目标没处理过就是增量，处理过由 (ii) 兜住；
/// (iv) app 当前 `UserProfile` 与 `snapshot.profile` 相等（R-14-2：周期长度 28 → 30 改变状态布局，别处没有任何降级信号）。
/// 另外 `engineVersion != ModelEngine.version`、没有快照、快照解不开也重放。多天推进：`for t in (lastDayIndex+1)...target`。
///
/// # 事件（R-17-2、契约修订第 7 条）
///
/// - `engineRun`：detail = `DailyEngineOutput` 的 JSON。重放时只为 dayIndex > 上次 `lastDayIndex` 的天写，
///   **加上目标周期那一天**（同日重跑要留下当时的统计量）；正常日更两者集合相同，不多写。
/// - `finding`：每条 `LongTermFinding` / `BehaviorFinding` 一条（`EngineFindingEvent`）。
/// - `degraded`：`DailyEngineOutput.degradations` 逐条，以及同一集合的行里 recovery.sleepID ≠ 主睡眠 sleepID 的周期（R-17-4）。
/// - `engineReplay`：每次全量重放一条摘要（`EngineReplayEvent`），记在目标周期名下。
/// 同一次运行的全部事件共用一个 `recordedAt`（注入的时钟），一次 `appendEvents`；先写事件再存快照——
/// 快照没存成会在下次重放里把事件再写一遍（可去重），事件没写成而快照存了就永远丢了那几天。
///
/// **导入去重（阶段 3 Task 11，承接清单第一节第 2 条）**：换机恢复备份后库里有全部历史事件但没有快照，首次运行走
/// `noSnapshot` 全量重放；若照 R-17-2 为每一天都写 engineRun / finding / degraded，变化收件箱里每条 finding 就出现两次。
/// 所以 `noSnapshot` 时先取 `store.cycleIDs(withEventKind: "engineRun")`，这些周期的三种每日事件不再写（含目标周期——
/// 它的事件也在备份里），`engineReplay` 摘要照写并带 `skippedEventCycles`。其它重放理由不去重：快照在，R-17-2 已保证只写新天。
/// `.missing` 降级只对夜间五键落事件（`SettlementDegradation.shouldRecord`）。
///
/// # 快照
///
/// `_snapshot` 一行，`payload` = `EngineSnapshot` 的 JSON（`.sortedKeys`），`at` = 目标周期的开始时刻，
/// 所以编排器 `invalidateDerivedState(fromCycleStart: cycle.start)` 正好把覆盖到该周期的快照作废（Task 15 语义澄清）。
///
/// # 月经锚点（阶段 3 Task 2）
///
/// 每次运行在建行前调 `anchorProvider`（组合根给女性且有经期记录的档案注入：HealthKit 最近 180 天经期起点 +
/// `profile.menstrualCycleLengthDays`）。锚点进标签序列器（LUTEAL）与快照（相位）；**锚点变化不触发重放**——
/// 增量路径直接把新锚点写进快照再推进，相位项的 β 由折扣 DLM 吸收；LUTEAL 标签在行里、行每次重建，
/// 分层基线窗自然跟着变。锚点读取失败只记日志、按无锚点运行（相位退回占位、不打 LUTEAL），不让引擎停摆。
public actor EngineService: EngineRunning {

    public static let engineRunEventKind = "engineRun"
    public static let findingEventKind = "finding"
    public static let replayEventKind = "engineReplay"

    /// 读取月经锚点的闭包；nil = 该档案没有锚点（男性、或无经期记录）。
    public typealias AnchorProvider = @Sendable () async throws -> MenstrualAnchor?

    private let store: VitalsStore
    private let profile: UserProfile
    private let seed: UInt64
    private let now: @Sendable () -> Date
    private let engine: any EngineDriving
    private let anchorProvider: AnchorProvider?
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "engine")

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()
    private static let decoder = JSONDecoder()

    /// - `profile`：app 当前档案；与快照里的不等即全量重放（前置条件 iv）。
    /// - `seed`：引擎内一切随机性的种子（AR(1) 校准）；`replay` 用它，`advance` 从快照里取（R-10-2）。
    /// - `now`：事件 `recordedAt` 的时钟；库代码不读系统时钟。
    /// - `engine`：生产用默认的 `EngineRunnerDriver()`，测试注入假引擎。
    /// - `anchorProvider`：月经锚点来源（见类型注释「月经锚点」）；默认 nil。
    public init(
        store: VitalsStore, profile: UserProfile, seed: UInt64,
        now: @escaping @Sendable () -> Date,
        engine: any EngineDriving = EngineRunnerDriver(),
        anchorProvider: AnchorProvider? = nil
    ) {
        self.store = store
        self.profile = profile
        self.seed = seed
        self.now = now
        self.engine = engine
        self.anchorProvider = anchorProvider
    }

    /// 增量或全量：见类型注释。返回目标周期当天的输出；目标周期不在库里返回 nil（不调引擎、不写任何东西）。
    public func run(upTo cycleID: CycleID, forceReplay: Bool) async throws -> DailyEngineOutput? {
        let timestamp = now()
        let anchor = await loadAnchor()
        let inputs = try await loadInputs()

        // 主睡眠配对索引建一次，建行、标签序列器、配对不一致检查三处共用（与逐周期 `DayBoundary.mainSleep` 逐项相等）。
        let mainSleeps = MainSleepIndex(sleeps: inputs.sleeps)
        // 建一遍无标签的行给序列器算统计量，再把标签贴上去喂引擎。`FeatureRow.init(cycle:…)` 对 `labels` 只是原样存储，
        // 所以贴标签（空集 ∪ labels）与带标签重建逐字段相同；占位行在 `labels` 里没有键，仍是空集——
        // 占位行号是 `missing-yyyy-MM-dd`，与 WHOOP 的数字周期号不会撞。
        let unlabeled = FeatureRowBuilder.rows(
            cycles: inputs.cycles, mainSleeps: mainSleeps, recoveries: inputs.recoveries,
            appleDailies: inputs.appleDailies, labels: [:]
        )
        let labels = ContextLabelSequencer.labels(
            cycles: inputs.cycles, mainSleeps: mainSleeps, recoveries: inputs.recoveries, rows: unlabeled, anchor: anchor
        )
        let allRows = unlabeled.map { $0.adding(labels: labels[$0.cycleID] ?? []) }
        guard let targetIndex = allRows.firstIndex(where: { $0.cycleID == cycleID }) else {
            logger.notice("周期 \(cycleID.rawValue, privacy: .public) 不在库里，引擎本次不运行")
            return nil
        }
        // 目标之后的周期（回填乱序时可能有）不参与本次运行；目标就是最后一行。前面的行一行不少。
        let rows = Array(allRows[...targetIndex])

        let mode = try await resolveMode(history: allRows, targetIndex: targetIndex, forceReplay: forceReplay)
        var snapshot: EngineSnapshot
        var loggedOutputs: [DailyEngineOutput] = []
        let targetOutput: DailyEngineOutput
        /// 事件集合 = {下标 ≥ firstNewIndex} ∪ {目标}。
        ///
        /// 重放路径的 firstNewIndex 取**上次的最后一行本身**而不是它的下一行：WHOOP 模型下
        /// 行 N 的白天字段（strain、steps、walkingSpeed、vo2Max、standHours）要到 N+1 清晨
        /// 才有，N+1 清晨的重放才第一次算出 N 的完整输出——不重写 N 的 engineRun，
        /// 行为项的偏离量就永远没有落点（收口闸 Important 1）。因此同一 cycleID 会有多条
        /// engineRun，消费方取 recordedAt 最新的一条。
        let firstNewIndex: Int
        var entries: [(cycleID: String, kind: String, detail: Data, at: Date)] = []

        /// 导入去重：已有 engineRun 事件的周期（只在 noSnapshot 重放时非空）。
        var alreadyLogged: Set<String> = []

        switch mode {
        case .replay(let reason, let previousLastDayIndex):
            let result = engine.replay(rows: rows, profile: profile, seed: seed, anchor: anchor)
            snapshot = result.snapshot
            targetOutput = result.outputs[targetIndex]
            firstNewIndex = previousLastDayIndex ?? 0
            if reason == .noSnapshot {
                alreadyLogged = try await store.cycleIDs(withEventKind: Self.engineRunEventKind)
            }
            let candidates = result.outputs.enumerated()
                .filter { Self.isLogged($0.offset, firstNewIndex: firstNewIndex, targetIndex: targetIndex) }
                .map(\.element)
            loggedOutputs = candidates.filter { !alreadyLogged.contains($0.cycleID.rawValue) }
            let skipped = candidates.count - loggedOutputs.count
            if skipped > 0 {
                logger.notice("导入去重：\(skipped, privacy: .public) 个周期已有 engineRun 事件，本次不重写")
            }
            let summary = EngineReplayEvent(
                engineVersion: ModelEngine.version, reason: reason,
                rows: rows.count, from: 0, to: targetIndex,
                previousLastDayIndex: previousLastDayIndex, skippedEventCycles: skipped
            )
            entries.append((
                cycleID: cycleID.rawValue, kind: Self.replayEventKind,
                detail: try Self.encoder.encode(summary), at: timestamp
            ))
            logger.notice(
                "引擎全量重放 \(rows.count, privacy: .public) 行到周期 \(cycleID.rawValue, privacy: .public)，原因 \(reason.rawValue, privacy: .public)"
            )

        case .advance(let stored):
            snapshot = stored
            // 锚点变化不触发重放：新锚点直接写进快照再推进（类型注释「月经锚点」）。
            snapshot.anchor = anchor
            firstNewIndex = stored.lastDayIndex + 1
            for t in firstNewIndex...targetIndex {
                loggedOutputs.append(engine.advance(&snapshot, rows: rows, at: t))
            }
            // 上面的循环至少跑一轮（resolveMode 保证 targetIndex > lastDayIndex），最后一轮就是目标。
            guard let last = loggedOutputs.last else {
                preconditionFailure("增量路径必须至少推进一天（targetIndex > lastDayIndex）")
            }
            targetOutput = last
        }

        // 每日事件：engineRun → finding → degraded，按天序。
        for output in loggedOutputs {
            let cycleRaw = output.cycleID.rawValue
            entries.append((
                cycleID: cycleRaw, kind: Self.engineRunEventKind,
                detail: try Self.encoder.encode(output), at: timestamp
            ))
            for finding in output.longTermFindings {
                let event = EngineFindingEvent(dayIndex: output.dayIndex, layer: .longTerm, longTerm: finding, behavior: nil)
                entries.append((cycleID: cycleRaw, kind: Self.findingEventKind, detail: try Self.encoder.encode(event), at: timestamp))
            }
            for finding in output.behaviorFindings {
                let event = EngineFindingEvent(dayIndex: output.dayIndex, layer: .behavior, longTerm: nil, behavior: finding)
                entries.append((cycleID: cycleRaw, kind: Self.findingEventKind, detail: try Self.encoder.encode(event), at: timestamp))
            }
            for degradation in output.degradations where SettlementDegradation.shouldRecord(degradationKey: degradation.key) {
                let detail = DegradationDetail(key: degradation.key, reason: degradation.reason)
                entries.append((cycleID: cycleRaw, kind: EventLogEntry.degradedKind, detail: try Self.encoder.encode(detail), at: timestamp))
            }
        }

        // R-17-4：recovery 与主睡眠配对不一致，只对本次写了事件的行记（新处理的行 ∪ 目标）。
        let loggedCycleIDs = Set(rows.indices
            .filter { Self.isLogged($0, firstNewIndex: firstNewIndex, targetIndex: targetIndex) }
            .map { rows[$0].cycleID }
            .filter { !alreadyLogged.contains($0.rawValue) })
        let mismatches = FeatureRowBuilder.pairingMismatches(
            cycles: inputs.cycles, mainSleeps: mainSleeps, recoveries: inputs.recoveries
        )
        for mismatch in mismatches where loggedCycleIDs.contains(mismatch.cycleID) {
            let detail = DegradationDetail(
                key: SettlementDegradation.recoverySleepMismatch,
                reason: "周期 \(mismatch.cycleID.rawValue) 的 recovery 指向睡眠 \(mismatch.recoverySleepID.rawValue)，"
                    + "配到的主睡眠是 \(mismatch.mainSleepID.rawValue)；该行的六个睡眠字段按缺失处理"
            )
            entries.append((
                cycleID: mismatch.cycleID.rawValue, kind: EventLogEntry.degradedKind,
                detail: try Self.encoder.encode(detail), at: timestamp
            ))
        }

        try await store.appendEvents(entries)
        try await store.saveEngineSnapshot(
            try Self.encoder.encode(snapshot),
            engineVersion: ModelEngine.version,
            at: rows[targetIndex].cycleStart
        )
        return targetOutput
    }

    // MARK: - 私有

    private struct Inputs {
        let cycles: [CycleRecord]
        let sleeps: [SleepRecord]
        let recoveries: [CycleID: RecoveryRecord]
        let appleDailies: [CycleID: AppleDailyRecord]
    }

    /// 事件集合的成员判定：{下标 ≥ firstNewIndex} ∪ {目标行}（契约修订第 7 条；firstNewIndex 语义见 run 内注释）。
    private static func isLogged(_ index: Int, firstNewIndex: Int, targetIndex: Int) -> Bool {
        index >= firstNewIndex || index == targetIndex
    }

    /// 月经锚点：没有来源或读取失败都是 nil（失败只记日志，引擎照常运行）。
    private func loadAnchor() async -> MenstrualAnchor? {
        guard let anchorProvider else { return nil }
        do {
            return try await anchorProvider()
        } catch {
            logger.notice("读取月经锚点失败，本次按无锚点运行：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 库里的全部原始观测。四次查询；睡眠与 Apple 日聚合不设下限，配对按 `DayBoundary.mainSleep` 的规则按周期做
    ///（`MainSleepIndex`）。
    private func loadInputs() async throws -> Inputs {
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        let sleeps = try await store.sleeps(from: .distantPast, to: .distantFuture)
        let recoveries = try await store.recoveries(forCycles: cycles.map(\.cycleID))
        let dailies = try await store.appleDailies(from: .distantPast, to: .distantFuture)
        let appleDailies = Dictionary(dailies.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, newer in newer })
        return Inputs(cycles: cycles, sleeps: sleeps, recoveries: recoveries, appleDailies: appleDailies)
    }

    /// 重放还是推进。判定顺序：没快照 → 版本 → 解码 → 档案 → forceReplay → 历史错位 → 目标已处理 → 推进。
    /// `history` 是库里的**全部**行（含目标之后的），快照的 `lastCycleID` 要在整段历史里找——重跑更早的一天时
    /// 目标之前的切片里根本没有它，那是「目标已处理」而不是「历史错位」。
    private func resolveMode(history: [FeatureRow], targetIndex: Int, forceReplay: Bool) async throws -> EngineRunMode {
        guard let stored = try await store.loadEngineSnapshot() else {
            return .replay(reason: .noSnapshot, previousLastDayIndex: nil)
        }
        guard stored.engineVersion == ModelEngine.version else {
            // 旧版本的快照能解开就用它的 lastDayIndex 决定事件范围（R-17-2），解不开也无妨——反正要重放。
            let previous = try? Self.decoder.decode(EngineSnapshot.self, from: stored.data).lastDayIndex
            logger.notice(
                "引擎版本 \(stored.engineVersion, privacy: .public) → \(ModelEngine.version, privacy: .public)，全量重放"
            )
            return .replay(reason: .versionChanged, previousLastDayIndex: previous)
        }
        let snapshot: EngineSnapshot
        do {
            snapshot = try Self.decoder.decode(EngineSnapshot.self, from: stored.data)
        } catch {
            logger.error("引擎快照解码失败，全量重放：\(String(describing: error), privacy: .public)")
            return .replay(reason: .undecodableSnapshot, previousLastDayIndex: nil)
        }
        // 前置条件 (iv)：档案变了（例如月经周期长度 28 → 30）状态布局就变了，增量会静默错算，只有这里能抓住。
        guard snapshot.profile == profile else {
            logger.notice("用户档案与快照不一致，全量重放")
            return .replay(reason: .profileChanged, previousLastDayIndex: snapshot.lastDayIndex)
        }
        // 前置条件 (iii)：调用方发现历史观测变了。
        if forceReplay {
            return .replay(reason: .forced, previousLastDayIndex: snapshot.lastDayIndex)
        }
        // 前置条件 (i)：快照的最后一行仍在同一个下标上。
        guard let lastCycleID = snapshot.lastCycleID,
              let lastIndex = history.firstIndex(where: { $0.cycleID == lastCycleID }),
              lastIndex == snapshot.lastDayIndex else {
            return .replay(reason: .historyChanged, previousLastDayIndex: snapshot.lastDayIndex)
        }
        // 前置条件 (ii)：目标在快照之后。
        guard targetIndex > lastIndex else {
            return .replay(reason: .targetAlreadyProcessed, previousLastDayIndex: snapshot.lastDayIndex)
        }
        return .advance(from: snapshot)
    }
}

/// 一次运行的模式。伴生于 `EngineService`。
enum EngineRunMode {
    case replay(reason: EngineReplayReason, previousLastDayIndex: Int?)
    case advance(from: EngineSnapshot)
}
