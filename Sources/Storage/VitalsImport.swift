import CryptoKit
import Foundation
import SwiftData

/// 导入的计数器。`ImportSummary` 的字段是 `let`（结果不可变），累加用这个文件内的可变镜像。
private struct ImportTally {
    var inserted = 0
    var updated = 0
    var unchanged = 0
    var skipped = 0

    mutating func record(_ write: ObservationWrite) {
        switch write {
        case .inserted: inserted += 1
        case .replaced: updated += 1
        case .unchanged: unchanged += 1
        case .stale: skipped += 1
        }
    }

    mutating func record(_ write: MergeWrite) {
        switch write {
        case .inserted: inserted += 1
        case .updated: updated += 1
        case .unchanged: unchanged += 1
        }
    }

    var summary: ImportSummary {
        ImportSummary(inserted: inserted, updated: updated, unchanged: unchanged, skipped: skipped)
    }
}

/// 观测的合并键 (kind, externalID)，导入时预取字典用。
private struct ObservationKey: Hashable {
    let kind: String
    let externalID: String
}

/// Journal 标签的合并键 (cycleStart, question)，导入时预取字典用。
private struct JournalKey: Hashable {
    let cycleStart: Date
    let question: String
}

/// 事件行的整行键。事件表没有自然键（同一周期同一种事件可以有多条），只能按四个字段全等去重。
///
/// The detail is held as its SHA-256 digest, not as its bytes (D3, 9 November 2026): the key set of a kind's local rows no
/// longer keeps a second copy of every detail (an `engineRun` is about 10 KB). Two different details with the same digest would
/// count as one row; for SHA-256 that is not a case to plan for.
private struct EventRow: Hashable {
    let recordedAt: Date
    let cycleID: String
    let kind: String
    let detail: SHA256Digest

    init(recordedAt: Date, cycleID: String, kind: String, detail: Data) {
        self.recordedAt = recordedAt
        self.cycleID = cycleID
        self.kind = kind
        self.detail = SHA256.hash(data: detail)
    }

    init(_ event: ExportEnvelope.Event) {
        self.init(recordedAt: event.recordedAt, cycleID: event.cycleID, kind: event.kind, detail: event.detail)
    }
}

extension VitalsStore {
    /// 把 `exportEnvelope()` 产出的载荷写回库里——换机与恢复备份的唯一入口
    /// （规格 11.1：存储文件不进 iCloud Backup，加密 JSON 导出是唯一备份路径；承接清单第五节）。
    ///
    /// 幂等：同一份载荷导两次，第二次每一行都计入 `unchanged`，不产生重复行。各表按自己的键合并：
    /// - 观测：键 (kind, externalID)，用 `sourceUpdatedAt` 判新旧——备份更新则覆盖（`updated`），
    ///   相同则不动（`unchanged`），备份更旧则以本地为准（`skipped`）。`kind` 原样写入、不校验
    ///   是否在 `ObservationKind` 里（R-18-1）：备份通道的首要性质是 export → import → export 逐字节相同。
    /// - 结算：键 cycleID，走 `applySettlement`（与 `upsertSettlement` 同一段 28 字段赋值）。28 字段全等则 `unchanged`，
    ///   否则以备份为准覆盖（R-18-1）。`dataQuality` 不是 `DataQuality`
    ///   的已知取值时整行 `skipped`——`DailySettlementSnapshot` 要的是枚举，猜一个值写进去比不写更糟。
    ///   The 13 age and microlife columns come from the row's `ageColumns` when it carries them. A row without them (a backup
    ///   from before 29 October 2026, or a row whose columns were all at their defaults) keeps a local row's 13 and takes only
    ///   the 15 fields, and a new row gets the defaults: an older backup never resets a day's age, ladder or facts.
    /// - 事件：追加写，从不改已有行。与本地逐字节相同（recordedAt, cycleID, kind, detail）的行不重复
    ///   插入；按多重集合做差：载荷里出现两次、本地一次，就补插一次。The detail is compared by its SHA-256 digest and the local
    ///   rows are read one kind at a time (D3, 9 November 2026; `importEvents`).
    /// - Journal 标签：键 (cycleStart, question)，其余三个字段全等则 `unchanged`，否则覆盖。
    /// - 场景快照：键 generatedAt；专注会话：键 sessionID（阶段 3）。内容全等则 `unchanged`，否则以备份为准覆盖。
    ///   Except a focus session the local row has taken further than the backup's (`isAhead(_:of:)`: ended, costed or rated
    ///   where the backup's is not): the local row stays (`skipped`), so an older backup neither reopens a finished session
    ///   nor drops its end, cost or rating.
    /// - 实验单元（V4，阶段 4 Task 8）：键 unitID。7 字段全等则 `unchanged`；备份的 `updatedAt` 早于本地则以本地为准
    ///  （`skipped`——结束、自评、迟到补填都只让单元往前走，旧备份不该把已定稿的结局退回去）；否则以备份为准覆盖（`updated`）。
    ///
    /// **不碰 `EngineStateRecord`**（唯一例外：插入了 `EventLogEntry.whoopReauthKey` 的 degraded 事件时删掉
    /// `EngineStateRecord.whoopReauthFeatureKey` 那一行——它是事件表的缓存，不是派生状态）：与 `exportEnvelope()` 对称，派生状态不进备份、也不从备份来；
    /// 载荷里的 `engineVersion` 只是溯源信息（当年是哪个引擎产的结算），这里不读它、不据此建快照行。
    /// 导入的观测可能早于本地快照覆盖的周期，所以**调用方导入成功后必须
    /// `EngineService.run(upTo:forceReplay: true)` 整段重放**，不能只在旧快照上推进增量。
    /// 不追加 import 事件（R-18-1）。
    ///
    /// **不碰 `envelope.appState`**（阶段 4 收口）：那一段属于 App Group 的 UserDefaults，Storage 不读写它；调用方在本方法成功之后
    /// 用 AppCore 的 `AppStateBackup.restore` 写回（先表后 App Group：表导入抛错时 App Group 一项都没动）。写回了引擎种子之后，
    /// 上面那条「整段重放」尤其不能省：快照里记着旧种子，增量路径按快照里的种子推进（`ImportReplay` 负责这一步）。
    ///
    /// 整份载荷在一个**导入专用的 `ModelContext`** 里写、只 `save()` 一次；中途任何一步抛错（含最后的 save）就把这个
    /// 上下文整个丢掉，库里不会留半份备份，actor 自己的 `modelContext` 从头到尾没碰过这份载荷，也就不会残留脏数据。
    /// 不在 actor 的上下文里写再 `rollback()`：实测（2026-09-24，Xcode 26.3 / macOS 15）`save()` 失败后 `rollback()`
    /// 并不可靠——有一种实体（V4 schema 下是 `RawObservation`）的未保存插入与改动会留在上下文里（`hasChanges` 已是 false，
    /// fetch 却照样读得到），这个 actor 之后的每次读都会看到并不存在于库里的观测。成功时导入上下文的 save 会合并进
    /// actor 的上下文（SwiftData 同一容器的上下文之间自动合并，已登记的对象也换成新值；同一实测）。
    /// `ImportTests.failedImportLeavesStoreUnchanged` 钉住「失败后各表与导入前逐字段相同」。
    ///
    /// 查既有行不逐条 fetch：六张按键合并的表各整表取一次建成字典（`index(_:by:)`），逐条查字典；
    /// 插入的新行放回字典，同一载荷里同键的下一条看到的就是它——与逐条 fetch 看得到未保存的插入是同一语义，
    /// `ImportSummary` 的四个计数逐条不变。（Written when `RawObservation` had no index and N fetches were N scans; since 6.0.0
    /// it has one on (kind, externalID), and one read per table is still the fewer reads.)
    ///
    /// 版本门槛：`schemaVersion` 大于当前 VersionedSchema 的 major（`VitalsSchema.schema.version.major`，
    /// V2 → 2；与 `exportEnvelope()` 写的是同一个表达式，R-15-3）的来自更新的 app，
    /// 抛 `ExportError.unsupportedVersion`，一行都不写；小于等于的都能导。
    public func importEnvelope(_ envelope: ExportEnvelope) throws -> ImportSummary {
        // 载荷布局在 1 与 2 之间没有变（V1 → V2 只给不导出的 EngineStateRecord 加了一列），
        // 所以 ≤ 当前 major 的载荷全部直接导，不需要逐版本升级分支。将来载荷字段增删时，
        // 在这个 guard 之后按 envelope.schemaVersion 分支升级，并同步更新黄金向量测试。
        // 4 → 5 changed only how the store keeps three columns (explicit `Data`), not the payload: a backup made by a 4.0.0
        // build imports as it is (`ImportTests.v4BackupImportsIntoV5`). 5 → 6 added indexes only (`ImportTests.v5BackupImportsIntoV6`).
        let currentMajor = VitalsSchema.schema.version.major
        guard envelope.schemaVersion <= currentMajor else {
            throw ExportError.unsupportedVersion(envelope.schemaVersion)
        }

        // 事件表可能多了 degraded 行与换夜间来源的记录（失败回滚也一样清：清记忆只会多一次重扫）。
        defer {
            forgetDegradationReasons()
            forgetNightSourceTimeline()
        }

        let context = ModelContext(modelContainer)
        context.autosaveEnabled = false
        var tally = ImportTally()
        do {
            if !envelope.observations.isEmpty {
                var observations = try index(RawObservationRecord.self, in: context) {
                    ObservationKey(kind: $0.kind, externalID: $0.externalID)
                }
                for observation in envelope.observations {
                    let key = ObservationKey(kind: observation.kind, externalID: observation.externalID)
                    let result = applyObservation(
                        kindValue: observation.kind, externalID: observation.externalID,
                        payload: observation.payload, observedAt: observation.observedAt,
                        sourceUpdatedAt: observation.sourceUpdatedAt, fetchedAt: observation.fetchedAt,
                        existing: observations[key], in: context
                    )
                    observations[key] = result.row
                    tally.record(result.write)
                }
            }
            if !envelope.settlements.isEmpty {
                var settlements = try index(DailySettlement.self, in: context) { $0.cycleID }
                for settlement in envelope.settlements {
                    importSettlement(settlement, into: &tally, index: &settlements, in: context)
                }
            }
            try importEvents(envelope.events, into: &tally, in: context)
            if !envelope.journalTags.isEmpty {
                var tags = try index(JournalTag.self, in: context) { JournalKey(cycleStart: $0.cycleStart, question: $0.question) }
                for tag in envelope.journalTags {
                    let key = JournalKey(cycleStart: tag.cycleStart, question: tag.question)
                    let result = mergeJournalTag(tag, existing: tags[key], in: context)
                    tags[key] = result.row
                    tally.record(result.write)
                }
            }
            if !envelope.sceneSnapshots.isEmpty {
                var scenes = try index(SceneSnapshotRecord.self, in: context) { $0.generatedAt }
                for sceneSnapshot in envelope.sceneSnapshots {
                    let result = applySceneSnapshot(
                        SceneSnapshotSnapshot(
                            cycleID: sceneSnapshot.cycleID, generatedAt: sceneSnapshot.generatedAt,
                            reason: sceneSnapshot.reason, payload: sceneSnapshot.payload
                        ),
                        existing: scenes[sceneSnapshot.generatedAt], in: context
                    )
                    scenes[sceneSnapshot.generatedAt] = result.row
                    tally.record(result.write)
                }
            }
            // 导入可能把本地已经裁剪到 keepSceneSnapshots 行的表重新撑大（备份带来的行 +
            // 本地已有的行），按同一条不变式再裁一次——只保留最近 keepSceneSnapshots 行
            // 这件事任何时候查询都必须成立，不只是 `saveSceneSnapshot` 那条路径上。
            if !envelope.sceneSnapshots.isEmpty {
                try trimSceneSnapshots(in: context)
            }
            if !envelope.focusSessions.isEmpty {
                var sessions = try index(FocusSessionRecord.self, in: context) { $0.sessionID }
                for focusSession in envelope.focusSessions {
                    let incoming = FocusSessionSnapshot(
                        sessionID: focusSession.sessionID, kind: focusSession.kind,
                        start: focusSession.start, end: focusSession.end,
                        endReason: focusSession.endReason, statusTier: focusSession.statusTier,
                        readingMinutes: focusSession.readingMinutes,
                        walkingMinutes: focusSession.walkingMinutes,
                        segmentsPayload: focusSession.segmentsPayload,
                        costPayload: focusSession.costPayload,
                        selfRating: focusSession.selfRating,
                        experimentArm: focusSession.experimentArm,
                        hrCoverage: focusSession.hrCoverage
                    )
                    if let existing = sessions[focusSession.sessionID],
                       Self.isAhead(FocusSessionSnapshot(existing), of: incoming) {
                        tally.skipped += 1
                        continue
                    }
                    let result = applyFocusSession(incoming, existing: sessions[focusSession.sessionID], in: context)
                    sessions[focusSession.sessionID] = result.row
                    tally.record(result.write)
                }
            }
            if !envelope.experimentUnits.isEmpty {
                var units = try index(ExperimentUnitRecord.self, in: context) { $0.unitID }
                for unit in envelope.experimentUnits {
                    let incoming = ExperimentUnitSnapshot(
                        unitID: unit.unitID, sessionID: unit.sessionID, readingIndex: unit.readingIndex,
                        cycleID: unit.cycleID, plannedStart: unit.plannedStart, payload: unit.payload,
                        updatedAt: unit.updatedAt
                    )
                    if let existing = units[unit.unitID], ExperimentUnitSnapshot(existing) != incoming,
                       unit.updatedAt < existing.updatedAt {
                        tally.skipped += 1
                        continue
                    }
                    let result = applyExperimentUnit(incoming, existing: units[unit.unitID], in: context)
                    units[unit.unitID] = result.row
                    tally.record(result.write)
                }
            }
            try context.save()
        } catch {
            // 能在这里抛的只有 SwiftData 自己的 fetch/save 错误。导入上下文随这次调用一起丢掉（见上方文档：不靠 rollback）；
            // rollback 只是让它在释放前不再挂着待写的对象。`ImportTests.failedImportLeavesStoreUnchanged` 用只读容器造出
            // 真实的 save() 失败，断言各表（含改写过的既有行）在 actor 的上下文里与导入前逐字段相同。
            context.rollback()
            throw error
        }
        return tally.summary
    }

    /// 整表取一次建成按键索引。键冲突（正常不会有：各写入路径都先查后写）保留先出现的那行——
    /// 与逐键 `fetch(...).first` 取到的是同一行：两者都不排序，按同一张表的扫描顺序。
    private func index<Model: PersistentModel, Key: Hashable>(
        _ type: Model.Type, in context: ModelContext, by key: (Model) -> Key
    ) throws -> [Key: Model] {
        var index: [Key: Model] = [:]
        for row in try context.fetch(FetchDescriptor<Model>()) {
            let rowKey = key(row)
            if index[rowKey] == nil { index[rowKey] = row }
        }
        return index
    }

    private func importSettlement(
        _ row: ExportEnvelope.Settlement, into tally: inout ImportTally,
        index: inout [String: DailySettlement], in context: ModelContext
    ) {
        guard let quality = DataQuality(rawValue: row.dataQuality) else {
            tally.skipped += 1
            return
        }
        let existing = index[row.cycleID]
        var incoming = DailySettlementSnapshot(
            cycleID: row.cycleID, sleepID: row.sleepID,
            sourceUpdatedAt: row.sourceUpdatedAt, settledAt: row.settledAt,
            microlives: row.microlives, microlivesLower: row.microlivesLower,
            microlivesUpper: row.microlivesUpper,
            baselineAgeLower: row.baselineAgeLower, baselineAgeUpper: row.baselineAgeUpper,
            statusTier: row.statusTier, contextLabels: row.contextLabels,
            headline: row.headline, advice: row.advice,
            dataQuality: quality, isProvisional: row.isProvisional
        )
        // The 13 age and microlife columns: the backup's when the row carries them; otherwise a local row's, so a backup
        // without them (older, or a row no age settlement wrote) does not reset them to defaults. A new row keeps the
        // defaults `DailySettlementSnapshot.init` gave it.
        if let columns = row.ageColumns {
            incoming.ageColumns = columns
        } else if let existing {
            incoming.ageColumns = snapshot(of: existing).ageColumns
        }
        let result = applySettlement(incoming, existing: existing, in: context)
        index[row.cycleID] = result.row
        tally.record(result.write)
    }

    /// Whether `local` has taken a focus session further than `backup`. A session only moves forward (`FocusSessionMachine`):
    /// it ends (`end`, `endReason`), its cost is computed (`costPayload`, `hrCoverage`), it is rated (`selfRating`), and none
    /// of these is ever undone. So a local row that has any of these steps the backup's row lacks is newer, and importing the
    /// backup's would undo it: a finished session would come back running, or lose its cost or rating. When each row has a
    /// step the other lacks (one copy rated, the other costed), the local row is kept too: the import never undoes a local step.
    private static func isAhead(_ local: FocusSessionSnapshot, of backup: FocusSessionSnapshot) -> Bool {
        (local.end != nil && backup.end == nil)
            || (local.costPayload != nil && backup.costPayload == nil)
            || (local.selfRating != nil && backup.selfRating == nil)
    }

    private func importEvents(
        _ events: [ExportEnvelope.Event], into tally: inout ImportTally, in context: ModelContext
    ) throws {
        // 本地事件读成多重集合，载荷里每一行能抵消一条本地相同行就计 unchanged，抵消不了的才插。这样：载荷里两条逐字节相同的事件、
        // 本地零条 → 插两条；再导一次 → 两条都被抵消。「存在即跳过」的朴素去重会把前者错成一条。
        // One kind at a time (D3, 9 November 2026): the local rows of each kind the backup carries are read on their own (a row
        // of another kind can never match), and that kind's set is dropped before the next is read. Before, the whole local
        // table was read at once, with every detail, and the set held each detail's bytes again. The decisions are the same,
        // and the new rows are inserted afterwards in the backup's own order, as before, so rows recorded at the same moment
        // export again in the order they came (export → import → export stays byte-identical).
        var reauthorizationTouched = false
        var positionsByKind: [String: [Int]] = [:]
        var kindOrder: [String] = []
        for (position, event) in events.enumerated() {
            if positionsByKind[event.kind] == nil { kindOrder.append(event.kind) }
            positionsByKind[event.kind, default: []].append(position)
        }
        var inserts = [Bool](repeating: false, count: events.count)
        for kind in kindOrder {
            var remaining: [EventRow: Int] = [:]
            for entry in try context.fetch(FetchDescriptor<EventLogRecord>(predicate: #Predicate { $0.kind == kind })) {
                let row = EventRow(recordedAt: entry.recordedAt, cycleID: entry.cycleID, kind: entry.kind, detail: entry.detail)
                remaining[row, default: 0] += 1
            }
            for position in positionsByKind[kind] ?? [] {
                let row = EventRow(events[position])
                if let count = remaining[row], count > 0 {
                    remaining[row] = count - 1
                    tally.unchanged += 1
                } else {
                    inserts[position] = true
                }
            }
        }
        for (position, event) in events.enumerated() where inserts[position] {
            context.insert(EventLogRecord(
                recordedAt: event.recordedAt, cycleID: event.cycleID,
                kind: event.kind, detail: event.detail
            ))
            tally.inserted += 1
            if !reauthorizationTouched, Self.isWhoopReauthEvent(kind: event.kind, detail: event.detail) {
                reauthorizationTouched = true
            }
        }
        // 备份带进了「需要重新授权」的事件：标志行（事件表的缓存）失效，下次读回退扫描。与插入同一次 save（整份导入只存一次）。
        if reauthorizationTouched {
            try forgetWhoopReauthorizationState(in: context)
        }
    }

    /// 按 (cycleStart, question) 合并一条标签；同键的既有行由调用方从预取字典里查好。返回写入结果与写入后的那一行。
    private func mergeJournalTag(
        _ tag: ExportEnvelope.JournalTag, existing: JournalTag?, in context: ModelContext
    ) -> (write: MergeWrite, row: JournalTag) {
        guard let existing else {
            let fresh = JournalTag(
                cycleStart: tag.cycleStart, cycleEnd: tag.cycleEnd,
                question: tag.question, answeredYes: tag.answeredYes, notes: tag.notes
            )
            context.insert(fresh)
            return (.inserted, fresh)
        }
        if existing.cycleEnd == tag.cycleEnd
            && existing.answeredYes == tag.answeredYes
            && existing.notes == tag.notes {
            return (.unchanged, existing)
        }
        existing.cycleEnd = tag.cycleEnd
        existing.answeredYes = tag.answeredYes
        existing.notes = tag.notes
        return (.updated, existing)
    }
}
