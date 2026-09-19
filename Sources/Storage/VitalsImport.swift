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

/// 事件行的整行键。事件表没有自然键（同一周期同一种事件可以有多条），只能按四个字段全等去重。
private struct EventRow: Hashable {
    let recordedAt: Date
    let cycleID: String
    let kind: String
    let detail: Data

    init(_ entry: EventLogEntry) {
        recordedAt = entry.recordedAt
        cycleID = entry.cycleID
        kind = entry.kind
        detail = entry.detail
    }

    init(_ event: ExportEnvelope.Event) {
        recordedAt = event.recordedAt
        cycleID = event.cycleID
        kind = event.kind
        detail = event.detail
    }
}

extension VitalsStore {
    /// 把 `exportEnvelope()` 产出的载荷写回库里——换机与恢复备份的唯一入口
    /// （规格 11.1：存储文件不进 iCloud Backup，加密 JSON 导出是唯一备份路径；承接清单第五节）。
    ///
    /// 幂等：同一份载荷导两次，第二次每一行都计入 `unchanged`，不产生重复行。四张表各按自己的键合并：
    /// - 观测：键 (kind, externalID)，用 `sourceUpdatedAt` 判新旧——备份更新则覆盖（`updated`），
    ///   相同则不动（`unchanged`），备份更旧则以本地为准（`skipped`）。`kind` 原样写入、不校验
    ///   是否在 `ObservationKind` 里（R-18-1）：备份通道的首要性质是 export → import → export 逐字节相同。
    /// - 结算：键 cycleID，走 `applySettlement`（与 `upsertSettlement` 同一段 15 字段赋值）。
    ///   15 字段全等则 `unchanged`，否则以备份为准覆盖（R-18-1）。`dataQuality` 不是 `DataQuality`
    ///   的已知取值时整行 `skipped`——`DailySettlementSnapshot` 要的是枚举，猜一个值写进去比不写更糟。
    /// - 事件：追加写，从不改已有行。与本地逐字节相同（recordedAt, cycleID, kind, detail）的行不重复
    ///   插入；按多重集合做差：载荷里出现两次、本地一次，就补插一次。
    /// - Journal 标签：键 (cycleStart, question)，其余三个字段全等则 `unchanged`，否则覆盖。
    ///
    /// **不碰 `EngineStateRecord`**：与 `exportEnvelope()` 对称，派生状态不进备份、也不从备份来；
    /// 载荷里的 `engineVersion` 只是溯源信息（当年是哪个引擎产的结算），这里不读它、不据此建快照行。
    /// 导入的观测可能早于本地快照覆盖的周期，所以**调用方导入成功后必须
    /// `EngineService.run(upTo:forceReplay: true)` 整段重放**，不能只在旧快照上推进增量。
    /// 不追加 import 事件（R-18-1）。
    ///
    /// 整份载荷只 `save()` 一次；中途任何一步抛错都 `rollback()`，库里不会留半份备份，
    /// actor 的 context 里也不会残留等着被下一次无关 `save()` 顺手提交的脏数据。
    ///
    /// 版本门槛：`schemaVersion` 大于当前 VersionedSchema 的 major（`VitalsSchema.schema.version.major`，
    /// V2 → 2；与 `exportEnvelope()` 写的是同一个表达式，R-15-3）的来自更新的 app，
    /// 抛 `ExportError.unsupportedVersion`，一行都不写；小于等于的都能导。
    public func importEnvelope(_ envelope: ExportEnvelope) throws -> ImportSummary {
        // 载荷布局在 1 与 2 之间没有变（V1 → V2 只给不导出的 EngineStateRecord 加了一列），
        // 所以 ≤ 当前 major 的载荷全部直接导，不需要逐版本升级分支。将来载荷字段增删时，
        // 在这个 guard 之后按 envelope.schemaVersion 分支升级，并同步更新黄金向量测试。
        let currentMajor = VitalsSchema.schema.version.major
        guard envelope.schemaVersion <= currentMajor else {
            throw ExportError.unsupportedVersion(envelope.schemaVersion)
        }

        var tally = ImportTally()
        do {
            for observation in envelope.observations {
                let write = try applyObservation(
                    kindValue: observation.kind, externalID: observation.externalID,
                    payload: observation.payload, observedAt: observation.observedAt,
                    sourceUpdatedAt: observation.sourceUpdatedAt, fetchedAt: observation.fetchedAt
                )
                tally.record(write)
            }
            for settlement in envelope.settlements {
                try importSettlement(settlement, into: &tally)
            }
            try importEvents(envelope.events, into: &tally)
            for tag in envelope.journalTags {
                let write = try mergeJournalTag(tag)
                tally.record(write)
            }
            for sceneSnapshot in envelope.sceneSnapshots {
                let write = try applySceneSnapshot(SceneSnapshotSnapshot(
                    cycleID: sceneSnapshot.cycleID, generatedAt: sceneSnapshot.generatedAt,
                    reason: sceneSnapshot.reason, payload: sceneSnapshot.payload
                ))
                tally.record(write)
            }
            // 导入可能把本地已经裁剪到 keepSceneSnapshots 行的表重新撑大（备份带来的行 +
            // 本地已有的行），按同一条不变式再裁一次——只保留最近 keepSceneSnapshots 行
            // 这件事任何时候查询都必须成立，不只是 `saveSceneSnapshot` 那条路径上。
            if !envelope.sceneSnapshots.isEmpty {
                try trimSceneSnapshots()
            }
            for focusSession in envelope.focusSessions {
                let write = try applyFocusSession(FocusSessionSnapshot(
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
                ))
                tally.record(write)
            }
            try modelContext.save()
        } catch {
            // 这一支没有独立测试：能在这里抛的只有 SwiftData 自己的 fetch/save 错误，没有可注入的
            // 失败点。留着它是因为不 rollback 的后果很具体——半份载荷会被下一次无关的 save()
            // 顺手提交，而且没人知道。
            modelContext.rollback()
            throw error
        }
        return tally.summary
    }

    private func importSettlement(
        _ row: ExportEnvelope.Settlement, into tally: inout ImportTally
    ) throws {
        guard let quality = DataQuality(rawValue: row.dataQuality) else {
            tally.skipped += 1
            return
        }
        let incoming = DailySettlementSnapshot(
            cycleID: row.cycleID, sleepID: row.sleepID,
            sourceUpdatedAt: row.sourceUpdatedAt, settledAt: row.settledAt,
            microlives: row.microlives, microlivesLower: row.microlivesLower,
            microlivesUpper: row.microlivesUpper,
            baselineAgeLower: row.baselineAgeLower, baselineAgeUpper: row.baselineAgeUpper,
            statusTier: row.statusTier, contextLabels: row.contextLabels,
            headline: row.headline, advice: row.advice,
            dataQuality: quality, isProvisional: row.isProvisional
        )
        let write = try applySettlement(incoming)
        tally.record(write)
    }

    private func importEvents(
        _ events: [ExportEnvelope.Event], into tally: inout ImportTally
    ) throws {
        // 先把本地事件表整张读成多重集合（导出也是整张读，量级相同）。载荷里每一行能抵消一条
        // 本地相同行就计 unchanged，抵消不了的才插。这样：载荷里两条逐字节相同的事件、本地零条
        // → 插两条；再导一次 → 两条都被抵消。「存在即跳过」的朴素去重会把前者错成一条。
        var remaining: [EventRow: Int] = [:]
        for entry in try modelContext.fetch(FetchDescriptor<EventLogEntry>()) {
            remaining[EventRow(entry), default: 0] += 1
        }
        for event in events {
            let row = EventRow(event)
            if let count = remaining[row], count > 0 {
                remaining[row] = count - 1
                tally.unchanged += 1
                continue
            }
            modelContext.insert(EventLogEntry(
                recordedAt: event.recordedAt, cycleID: event.cycleID,
                kind: event.kind, detail: event.detail
            ))
            tally.inserted += 1
        }
    }

    private func mergeJournalTag(_ tag: ExportEnvelope.JournalTag) throws -> MergeWrite {
        let cycleStart = tag.cycleStart
        let question = tag.question
        let descriptor = FetchDescriptor<JournalTag>(
            predicate: #Predicate { $0.cycleStart == cycleStart && $0.question == question }
        )
        guard let existing = try modelContext.fetch(descriptor).first else {
            modelContext.insert(JournalTag(
                cycleStart: tag.cycleStart, cycleEnd: tag.cycleEnd,
                question: tag.question, answeredYes: tag.answeredYes, notes: tag.notes
            ))
            return .inserted
        }
        if existing.cycleEnd == tag.cycleEnd
            && existing.answeredYes == tag.answeredYes
            && existing.notes == tag.notes {
            return .unchanged
        }
        existing.cycleEnd = tag.cycleEnd
        existing.answeredYes = tag.answeredYes
        existing.notes = tag.notes
        return .updated
    }
}
