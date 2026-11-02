import ActionEngine
import Foundation
import Ingestion
import ModelEngine
import os
import Storage
import VitalsCore

/// 检测器通知的协调器（规格 7.4「所有本地通知只由主 app 调度；后台拉取把事件写入变化收件箱，主 app 下次运行或后台任务内再调度」；
/// 阶段 4 Task 12）。决定本身是纯函数（`AcutePushPolicy`、`WeeklyDigestPolicy`、`DetectorTightening`），这里只做读库、组抑制条件、
/// 落事件与调度。事件表是唯一真相：
///
/// | 事件 | 何时落 | detail |
/// |---|---|---|
/// | `notificationSent` | 急性：决定推送、过了日闸之后立即（先落事件再调度——宁可丢一条也不重推）；周报：过了送达时刻后的下一次运行 | `NotificationRecord` |
/// | `notificationScheduled` | 周报预约或改约、且内容与当前预约不同 | `NotificationRecord` |
/// | `notificationRevised` | 已推送的急性红夜后来被改标 TRANSIENT_IMMUNE（规格 7.1 R3），每条一次；不推送 | `NotificationRevision` |
/// | `notificationUpdated` | A later red night of a cluster whose push has gone out (decision 12, F3: one push per red cluster); not pushed, the cluster's landing card shows it; one per night and content | `NotificationUpdate` |
/// | `notificationFeedback` | 「有用 / 无关」动作 | `NotificationFeedback` |
/// | `actionFeedback` | 只有周动作 W 的周报收到「有用 / 无关」（阶段 4b Task 16，裁定 R-A18） | `NotificationFeedback`（层 = 行为层） |
///
/// detail 一律 `CanonicalJSON`（`.sortedKeys` + 日期 `.secondsSince1970`）。当前预约着的周报另存一份在 App Group（`weeklyPendingDefaultsKey`）：
/// 取消时删掉，这样被取消的周报不会在过了送达时刻后被误记成送达。
///
/// **入口**（`TriggerHub` 调）：
/// - `afterSettlement()`：结算成功后——确认已过时刻的周报 → R3 改写 → 急性决定（今夜 = 最新结算的周期）→ 周报重算。
///   (The blood pressure prompt after an Apple Watch hypertension notification is gone: Roger, 1 November 2026, decision 12, F1.
///   Since AgeEngine 3.7.0, 2 November 2026, the notifications are not read at all.)
/// - `appBecameActive()`：进前台没有新结算时——确认周报 → 周报重算。
/// - `recordFeedback(notificationID:useful:)`：app 的通知中心代理转来的动作。
///
/// **抑制条件**每次现读（`NotificationGuards`）：跨源偏移变化（Task 6 `EngineService.latestCrossSourceStatus()` 的 `suppressesRHRAlerts`，
/// 阶段 7 Task 5 起只有 `shifted` 抑制；进程重启后读库里最近一条 `crossSourceRHR` 事件）、`AppPreferences.defersAcuteAlertsToWhoop`、`NotificationReadiness`、全部反馈事件折叠出的收紧级、`isForeground()`。
/// 读反馈失败按不收紧（宁可多推）；读不到跨源状态按一致（Task 6 同一取舍：证据不全不抑制）。
///
/// **周动作**（阶段 4b Task 16 规则 E）：周报重算时经注入的 `weeklyAction(deliverAt, weekIndex)` 取「一件事」候选
///（组合根接 `ActionService.weeklyCandidate`），交给 `WeeklyDigestPolicy.select`；没注入时恒 nil（没有周动作）。
///
/// **串行**：各入口按到达顺序排队（同 `EngineService.run`），前一个完整结束后下一个才读库——并发的两次结算不会各推一遍同一夜。
/// **跨实例**（档案重建时组合根建新协调器，旧的可能还在跑；锁屏冷启动时 app 直接调静态的 `recordFeedback`）：周报的送达确认与 R3 改写
/// 经 `VitalsStore.appendEvent(…decide:)` 在库的 actor 里一次完成「查已有 → 落」（同 id 的 `notificationSent`、同一通知的
/// `notificationRevised` 至多一条）；急性推送由共享的 `AcuteNotificationGate`（每日 1 条）兜住。
/// 读库或落事件失败只记日志、不向上抛（触发是尽力而为，下一次触发会再来）。时刻只经注入的 `now`，日历由组合根给（app 的日历）。
public actor NotificationCoordinator {
    private let store: VitalsStore
    private let engine: EngineService
    private let scheduler: any NotificationScheduling
    private let gate: AcuteNotificationGate
    private let defaults: SharedDefaults
    private let now: @Sendable () -> Date
    private let calendar: Calendar
    private let isForeground: @Sendable () -> Bool
    /// 周报的「一件事」候选（类型注释「周动作」）；nil = 没有周动作。
    private let weeklyAction: (@Sendable (Date, Int) async -> WeeklyActionCandidate?)?
    /// 通知文案的语言（阶段 5 copy-en；组合根在边界上决定）。记录里只存结构化的四要素，调度时按它渲染。
    private let language: CopyLanguage
    private let logger = Logger(subsystem: "com.longroad.app", category: "notification-decisions")
    /// 串行队列的队尾。
    private var queueTail: Task<Void, Never>?

    /// - `weeklyAction`：周报的「一件事」候选（送达时刻、周序号 → 候选）；缺省 nil = 没有周动作。
    /// - `language`：通知文案的语言（没有缺省值：漏传是编译错误）。
    public init(
        store: VitalsStore, engine: EngineService, scheduler: any NotificationScheduling, gate: AcuteNotificationGate,
        defaults: SharedDefaults, now: @escaping @Sendable () -> Date, calendar: Calendar,
        isForeground: @escaping @Sendable () -> Bool,
        weeklyAction: (@Sendable (Date, Int) async -> WeeklyActionCandidate?)? = nil,
        language: CopyLanguage
    ) {
        self.store = store
        self.engine = engine
        self.scheduler = scheduler
        self.gate = gate
        self.defaults = defaults
        self.now = now
        self.calendar = calendar
        self.isForeground = isForeground
        self.weeklyAction = weeklyAction
        self.language = language
    }

    /// 结算成功之后：确认周报送达 → R3 改写 → 急性决定 → 周报重算。
    public func afterSettlement() async {
        await serially {
            let at = self.now()
            await self.confirmDeliveredWeekly(at: at)
            let guards = await self.currentGuards()
            await self.reviseTransientImmune(at: at)
            await self.decideAcute(at: at, guards: guards)
            await self.refreshWeekly(at: at, guards: guards)
        }
    }

    /// 进前台（没有新结算）：确认周报送达 → 周报重算。
    public func appBecameActive() async {
        await serially {
            let at = self.now()
            await self.confirmDeliveredWeekly(at: at)
            await self.refreshWeekly(at: at, guards: await self.currentGuards())
        }
    }

    /// 「有用 / 无关」反馈：按 id 找到送出的那条（还没确认送达的周报先确认），落 `notificationFeedback`。找不到的 id 只记日志。
    public func recordFeedback(notificationID: String, useful: Bool) async {
        await serially {
            do {
                try await Self.recordFeedback(
                    store: self.store, defaults: self.defaults, notificationID: notificationID, useful: useful, at: self.now()
                )
            } catch {
                self.logger.error("记录通知反馈失败：\(String(describing: error), privacy: .public)")
            }
        }
    }

    /// 反馈的本体，不需要引擎：组合根还没建好协调器（锁屏时从通知动作冷启动、HealthKit 未就绪）时 app 直接调它，反馈不丢。
    /// 返回落下的那条；id 找不到时 nil。
    ///
    /// 只有周动作的周报（`featureKey == nil`）不是检测器的发现、不进 PPV：带 W 的（`actionID == "W"`）落 `actionFeedback`
    ///（阶段 4b Task 16，裁定 R-A18；`DetectorTightening` 只读 `notificationFeedback`，收紧级不变），其余（这一版之前、没有动作码的）
    /// 照旧忽略、返回 nil。
    @discardableResult
    public static func recordFeedback(
        store: VitalsStore, defaults: SharedDefaults, notificationID: String, useful: Bool, at: Date
    ) async throws -> NotificationFeedback? {
        let logger = Logger(subsystem: "com.longroad.app", category: "notification-decisions")
        try await confirmDeliveredWeekly(store: store, defaults: defaults, at: at)
        guard let record = try await sentRecords(store: store).last(where: { $0.id == notificationID }) else {
            logger.notice("反馈的通知 \(notificationID, privacy: .private(mask: .hash)) 不在已送出记录里，忽略")
            return nil
        }
        let kind: String
        if record.facts.featureKey != nil {
            kind = AppCoreConstants.Notification.feedbackEventKind
        } else if record.facts.actionID == ActionID.weeklyAerobic.rawValue {
            kind = AppCoreConstants.Action.feedbackEventKind
        } else {
            logger.notice("只有周动作、又没有动作码的周报的反馈不进检测器 PPV，忽略")
            return nil
        }
        let feedback = NotificationFeedback(notificationID: notificationID, layer: record.facts.layer, useful: useful, at: at)
        try await store.appendEvent(
            cycleID: record.cycleID ?? "", kind: kind, detail: try CanonicalJSON.encode(feedback), at: at
        )
        return feedback
    }

    // MARK: - 私有：抑制条件

    private func currentGuards() async -> NotificationGuards {
        await Self.guards(
            store: store, defaults: defaults, crossSource: await engine.latestCrossSourceStatus(), appInForeground: isForeground()
        )
    }

    /// 抑制与收紧条件的本体（类型注释「抑制条件」）：跨源状态与前台由调用方给。阶段 7 Task 24：周报 v2 找「与推送同窗、同去重」的其余发现
    /// 时用同一份条件（`InsightsService.assembleWeeklyDigest`），不另写一份。
    static func guards(
        store: VitalsStore, defaults: SharedDefaults, crossSource: CrossSourceRHRStatus?, appInForeground: Bool
    ) async -> NotificationGuards {
        let feedback: [NotificationFeedback]
        do {
            feedback = try await store.events(kind: AppCoreConstants.Notification.feedbackEventKind).compactMap {
                try? CanonicalJSON.decode(NotificationFeedback.self, from: $0.detail)
            }
        } catch {
            Logger(subsystem: "com.longroad.app", category: "notification-decisions")
                .error("读取通知反馈失败，本次按不收紧：\(String(describing: error), privacy: .public)")
            feedback = []
        }
        return NotificationGuards(
            deviceInconsistent: crossSource?.suppressesRHRAlerts ?? false,
            acuteDeferredToWhoop: AppPreferences.load(from: defaults).defersAcuteAlertsToWhoop,
            readiness: NotificationReadiness.load(from: defaults),
            tightening: DetectorTightening.levels(feedback: feedback),
            appInForeground: appInForeground
        )
    }

    // MARK: - 私有：急性

    /// 今夜 = 最新结算那个周期的最新一条 engineRun；没有结算或引擎这次没跑出它（引擎失败不挡结算）就不决定——不拿更早的夜顶替。
    private func decideAcute(at: Date, guards: NotificationGuards) async {
        do {
            guard let settled = try await store.latestSettlement()?.cycleID else { return }
            let nights = try await recentNights(at: at)
            guard let tonight = nights.first(where: { $0.cycleID == settled }) else {
                logger.notice("最新结算的周期 \(settled, privacy: .private(mask: .hash)) 没有引擎输出，急性不决定")
                return
            }
            let delivered = try await Self.sentRecords(store: store)
            let decision = AcutePushPolicy.decide(
                tonight: tonight, history: nights, delivered: delivered, guards: guards, now: at, calendar: calendar
            )
            let record: NotificationRecord
            switch decision {
            case .none(let reason):
                if tonight.isRed {
                    logger.notice("红夜 \(tonight.cycleID, privacy: .private(mask: .hash)) 不推送：\(reason, privacy: .public)")
                }
                return
            case .updateCard(let update):
                try await recordUpdate(update, at: at)
                return
            case .deliver(let deliver):
                record = deliver
            }
            guard await gate.permitAcuteRed(on: record.deliverAt) else {
                logger.notice("红夜 \(tonight.cycleID, privacy: .private(mask: .hash)) 被急性日上限挡下")
                return
            }
            try await store.appendEvent(
                cycleID: tonight.cycleID, kind: AppCoreConstants.Notification.sentEventKind,
                detail: try CanonicalJSON.encode(record), at: at
            )
            await scheduler.schedule([Self.requestSpec(record, isTimeSensitive: true, language: language)])
            logger.notice("急性通知 \(record.id, privacy: .private(mask: .hash))（\(record.kind.rawValue, privacy: .public)）已预约")
        } catch {
            logger.error("急性通知决定失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// A later red night of a cluster that has had its push (decision 12, F3): log `notificationUpdated` for the cluster's
    /// notification, schedule nothing. A night settled again with the same facts (provisional to final) is not logged twice;
    /// the check and the append are one store call, so two coordinators cannot both log it (type comment, 跨实例).
    private func recordUpdate(_ update: NotificationUpdate, at: Date) async throws {
        let detail = try CanonicalJSON.encode(update)
        let written = try await store.appendEvent(
            cycleID: update.cycleID, kind: AppCoreConstants.Notification.updatedEventKind, at: at, sameCycleOnly: true
        ) { existing in
            existing.contains { (try? CanonicalJSON.decode(NotificationUpdate.self, from: $0.detail))?.repeats(update) == true }
                ? nil : detail
        }
        guard written != nil else { return }
        logger.notice("红夜 \(update.cycleID, privacy: .private(mask: .hash)) 不推送：更新了急性通知 \(update.notificationID, privacy: .private(mask: .hash)) 的落点卡片")
    }

    /// 回看窗内每个周期最新的一条 engineRun（按记录时刻，后写的覆盖先写的：同日重跑、N−1 次日补全）。解不开的跳过。
    /// Rows that start before the window are left out (`EngineRunWindow`), so the morning after a full replay does not decode
    /// the whole history.
    private func recentNights(at: Date) async throws -> [AcuteNight] {
        let from = at.addingTimeInterval(-TimeInterval(AppCoreConstants.Notification.acuteHistoryLookbackDays) * 86_400)
        let events = try await EngineRunWindow.events(in: store, since: from)
        var latest: [String: AcuteNight] = [:]
        for event in events {
            guard let digest = try? Self.engineRunDecoder.decode(EngineRunDigest.self, from: event.detail) else {
                logger.notice("engineRun 事件解不开，跳过（周期 \(event.cycleID, privacy: .private(mask: .hash))）")
                continue
            }
            latest[digest.cycleID.rawValue] = AcuteNight(
                cycleID: digest.cycleID.rawValue, dayIndex: digest.dayIndex, isRed: digest.cusumIsRed,
                statistic: digest.cusumStatistic, threshold: digest.cusumThreshold, labels: digest.labels.sorted(),
                respiratoryZ: digest.baselineZ?[.respiratoryRate], skinTempZ: digest.baselineZ?[.skinTemp], verdict: digest.acute
            )
        }
        return latest.values.sorted { $0.dayIndex < $1.dayIndex }
    }

    /// R3：已推送的急性红夜在当前快照里被改标 TRANSIENT_IMMUNE → 落一条改写（每条通知一次），不推送。
    private func reviseTransientImmune(at: Date) async {
        do {
            let relabels = await engine.currentRelabels()
            guard relabels.values.contains(.transientImmune) else { return }
            let revised = Set(try await store.events(kind: AppCoreConstants.Notification.revisedEventKind).compactMap {
                try? CanonicalJSON.decode(NotificationRevision.self, from: $0.detail).notificationID
            })
            for record in try await Self.sentRecords(store: store) where record.isAcute && !revised.contains(record.id) {
                guard let day = record.dayIndex, relabels[day] == .transientImmune else { continue }
                let revision = NotificationRevision(
                    notificationID: record.id, dayIndex: day, label: ContextLabel.transientImmune.rawValue, revisedAt: at
                )
                let detail = try CanonicalJSON.encode(revision)
                let id = record.id
                let written = try await store.appendEvent(
                    cycleID: record.cycleID ?? "", kind: AppCoreConstants.Notification.revisedEventKind, at: at, sameCycleOnly: false
                ) { existing in
                    existing.contains { (try? CanonicalJSON.decode(NotificationRevision.self, from: $0.detail))?.notificationID == id } ? nil : detail
                }
                guard written != nil else { continue }
                logger.notice("急性通知 \(record.id, privacy: .private(mask: .hash)) 改写为短暂扰动（R3）")
            }
        } catch {
            logger.error("R3 通知改写失败：\(String(describing: error), privacy: .public)")
        }
    }

    // MARK: - 私有：周报

    /// 重算下一个周日 20:00 的周报：有就预约（同 id 覆盖），内容变了落 `notificationScheduled`；没有就取消本周 id。
    private func refreshWeekly(at: Date, guards: NotificationGuards) async {
        let deliverAt = WeeklyDigestPolicy.nextDelivery(after: at, calendar: calendar)
        let weekIndex = WeekIndex.index(of: deliverAt, calendar: calendar)
        let id = WeeklyDigestPolicy.id(weekIndex: weekIndex)
        do {
            let delivered = try await Self.sentRecords(store: store)
            let since = delivered.filter { $0.kind == .weekly }.map(\.deliverAt).max() ?? .distantPast
            let earliest = max(since, deliverAt.addingTimeInterval(-TimeInterval(AppCoreConstants.Weekly.candidateMaxAgeDays) * 86_400))
            // 记录时刻早于 earliest 的发现，所在周期只会更早（周期先于记录），反正作废，库里就不取。
            let findings = try await Self.datedFindings(
                try await store.events(kind: EngineService.findingEventKind, from: earliest, to: .distantFuture), store: store
            )
            let action = await weeklyAction?(deliverAt, weekIndex)
            let record = WeeklyDigestPolicy.select(
                candidates: WeeklyDigestPolicy.candidates(findings: findings), delivered: delivered, guards: guards,
                since: since, weeklyAction: action, deliverAt: deliverAt, weekIndex: weekIndex
            )
            let pending = Self.loadPending(defaults)
            guard let record else {
                await scheduler.cancel(ids: [id])
                if pending?.id == id {
                    Self.savePending(nil, defaults)
                    logger.notice("周报 \(id, privacy: .public) 已没有候选，取消")
                }
                return
            }
            await scheduler.schedule([Self.requestSpec(record, isTimeSensitive: false, language: language)])
            if pending != record {
                let cycleID = try await store.latestSettlement()?.cycleID ?? ""
                try await store.appendEvent(
                    cycleID: cycleID, kind: AppCoreConstants.Notification.scheduledEventKind,
                    detail: try CanonicalJSON.encode(record), at: at
                )
                Self.savePending(record, defaults)
            }
        } catch {
            logger.error("周报重算失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// `finding` 事件 → 周报候选的输入（解不开的跳过）。周报按发现所在周期判龄（`WeeklyDigestPolicy` 类型注释「候选」）：
    /// 事件带 `cycleStart` 就用它；这一版之前落的事件没有，按事件的周期号查库里的周期补上——首次回填的全量重放正是在这一版之前
    /// 把 90 天历史的发现以「此刻」记下的。查不到（占位行、周期被删）留 nil，策略退回记录时刻。全部事件都带 `cycleStart` 时不查库；
    /// 带旧事件的窗口至多 4 周（记录时刻早于那的不取），这笔查询随之消失。
    static func datedFindings(
        _ events: [EventLogSnapshot], store: VitalsStore
    ) async throws -> [(event: EngineFindingEvent, recordedAt: Date)] {
        // 同一条发现被细化过时只留最后一版（R-P5-C6）。
        let decoded = LatestFindings.reduce(events, decoder: engineRunDecoder).map {
            (event: $0.event, recordedAt: $0.recordedAt, cycleID: $0.cycleID)
        }
        let undated = Set(decoded.filter { $0.event.cycleStart == nil }.map(\.cycleID))
        guard !undated.isEmpty else { return decoded.map { ($0.event, $0.recordedAt) } }
        let starts = Dictionary(
            try await store.cycles(from: .distantPast, to: .distantFuture)
                .filter { undated.contains($0.cycleID.rawValue) }
                .map { ($0.cycleID.rawValue, $0.start) },
            uniquingKeysWith: { first, _ in first }
        )
        return decoded.map { item in
            guard item.event.cycleStart == nil, let start = starts[item.cycleID] else { return (item.event, item.recordedAt) }
            let event = EngineFindingEvent(
                dayIndex: item.event.dayIndex, layer: item.event.layer, longTerm: item.event.longTerm,
                behavior: item.event.behavior, cycleStart: start
            )
            return (event, item.recordedAt)
        }
    }

    private func confirmDeliveredWeekly(at: Date) async {
        do {
            try await Self.confirmDeliveredWeekly(store: store, defaults: defaults, at: at)
        } catch {
            logger.error("周报送达确认失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// 预约着的周报过了送达时刻 → 落 `notificationSent`（同 id 已有就不再落；查重与追加在库的 actor 里一次完成，类型注释「跨实例」），
    /// 清掉预约。
    private static func confirmDeliveredWeekly(store: VitalsStore, defaults: SharedDefaults, at: Date) async throws {
        guard let pending = loadPending(defaults), at >= pending.deliverAt else { return }
        let detail = try CanonicalJSON.encode(pending)
        let id = pending.id
        try await store.appendEvent(
            cycleID: "", kind: AppCoreConstants.Notification.sentEventKind, at: at, sameCycleOnly: false
        ) { existing in
            existing.contains { (try? CanonicalJSON.decode(NotificationRecord.self, from: $0.detail))?.id == id } ? nil : detail
        }
        savePending(nil, defaults)
    }

    // MARK: - 私有：读写

    /// 全部已送出的通知（解不开的跳过）。模块内可见：`ActionService` 的周冷却与 W 采纳读同一份（不另写一份解码）。
    static func sentRecords(store: VitalsStore) async throws -> [NotificationRecord] {
        try await store.events(kind: AppCoreConstants.Notification.sentEventKind).compactMap {
            try? CanonicalJSON.decode(NotificationRecord.self, from: $0.detail)
        }
    }

    /// 点开通知时找原文用（阶段 6 裁定 R-P6-12 的落点卡片，`NotificationLandingResolver`）：全部已送出的记录（按记录时刻升序），
    /// 再加上预约着、已过送达时刻、还没落 `notificationSent` 的那条周报——周报的送达确认在下一次运行才落，点开它的那一刻常常还没落。
    /// 只读：不落事件、不清预约（确认送达仍由下一次运行或反馈做）。
    public static func landingRecords(store: VitalsStore, defaults: SharedDefaults, at: Date) async throws -> [NotificationRecord] {
        var records = try await sentRecords(store: store)
        if let pending = loadPending(defaults), at >= pending.deliverAt {
            records.append(pending)
        }
        return records
    }

    /// 点开通知时用（落点卡片）：全部 R3 改写（`notificationRevised`，按记录时刻升序；解不开的跳过）。只读。
    public static func landingRevisions(store: VitalsStore) async throws -> [NotificationRevision] {
        try await store.events(kind: AppCoreConstants.Notification.revisedEventKind).compactMap {
            try? CanonicalJSON.decode(NotificationRevision.self, from: $0.detail)
        }
    }

    /// For the landing card: every later red night logged for a pushed cluster (`notificationUpdated`, decision 12 F3; oldest
    /// first, undecodable ones skipped). Read only.
    public static func landingUpdates(store: VitalsStore) async throws -> [NotificationUpdate] {
        try await store.events(kind: AppCoreConstants.Notification.updatedEventKind).compactMap {
            try? CanonicalJSON.decode(NotificationUpdate.self, from: $0.detail)
        }
    }

    private static func loadPending(_ defaults: SharedDefaults) -> NotificationRecord? {
        guard let data = defaults.data(forKey: AppCoreConstants.Notification.weeklyPendingDefaultsKey) else { return nil }
        return try? CanonicalJSON.decode(NotificationRecord.self, from: data)
    }

    private static func savePending(_ record: NotificationRecord?, _ defaults: SharedDefaults) {
        defaults.set(record.flatMap { try? CanonicalJSON.encode($0) }, forKey: AppCoreConstants.Notification.weeklyPendingDefaultsKey)
    }

    /// 检测器通知 → 本地通知请求：带「有用 / 无关」类别；文案是占位（`NotificationCopy`），按 `language` 渲染。
    private static func requestSpec(
        _ record: NotificationRecord, isTimeSensitive: Bool, language: CopyLanguage
    ) -> NotificationRequestSpec {
        let copy = NotificationCopy.render(record, language: language)
        return NotificationRequestSpec(
            id: record.id, at: record.deliverAt, title: copy.title, body: copy.body, isTimeSensitive: isTimeSensitive,
            categoryID: AppCoreConstants.Notification.feedbackCategoryID
        )
    }

    /// engineRun / finding 的 detail 是 `EngineService` 的默认日期口径（其中没有日期），用普通解码器。
    private static let engineRunDecoder = JSONDecoder()

    /// engineRun detail 里急性决定用得到的几个键（整份 `DailyEngineOutput` 约 10 KB，特征输出不解）。`baselineZ` and `acute`
    /// name the secondary channel (decision 12, F4); both are in every engineRun the engine writes, optional here only so that a
    /// detail without them still gives its night.
    private struct EngineRunDigest: Decodable {
        let cycleID: CycleID
        let dayIndex: Int
        let labels: [String]
        let cusumStatistic: Double
        let cusumIsRed: Bool
        let cusumThreshold: Double?
        let baselineZ: [AcuteChannel: Double]?
        let acute: AcuteVerdict?
    }

    /// 串行（类型注释）：排在前一个入口之后执行。
    private func serially(_ body: @escaping @Sendable () async -> Void) async {
        let previous = queueTail
        let task = Task {
            await previous?.value
            await body()
        }
        queueTail = task
        await task.value
    }
}
