import Foundation
import Ingestion
import Insights
import os
import Storage
import VitalsCore

/// 一键「现在感觉怎样」（阶段 7 Task 22，裁定 R-P7-40；用户需求 P0-2「一键你感觉怎样」、第九条「尊重我的感觉」）。入口调 `record`：
/// 2026-10-08 起 app 场景屏底部的「我的感觉」（`CheckInPort`，组合根建这个服务）；组件 / 通知 / Live Activity 的入口随 UI 定稿再加。
///
/// `record(feel:energy:entry:exposure:at:)` 做三件事（取值不在 1…5 → 抛 `FeelCheckInError.outOfRange`，什么都不落）：
/// 1. 落一条 `feelCheckIn` 事件（全留；时段按注入日历的当地钟点，`FeelCheckInRules.slot`；周期号取打卡时库里最新的周期，只作归档）。
///    It is the typed energy record (31 October 2026, LP6 protocol section 11): the surface (`entry`) and the exposure come from the
///    entry point; the questions are the sheet's (`InsightsConstants.CheckIn.feelQuestion` and `.energyQuestion`, version 1), which
///    every entry point asks, the energy one recorded also when it was left blank. With a `contextProvider` the event also carries
///    what the person had just been doing (research EV-2, `CheckInContext`: steps of the last 10 minutes, a workout ended in the
///    last 90), read for at most `contextReadLimit`; past it, or without a provider, the check-in is stored without context;
/// 2. Forecast labels, reference time = check-in time (`ForecastLabelRecorder`, own event kind): an `.energy` label when the energy
///    question was answered and a `.feeling` label for the feel answer, both linked to the check-in (`ForecastLabel.checkInID`).
///    Only the energy label calibrates and scores the energy forecast (SceneEngine 3.7.0, research handoff LP2); a check-in without
///    energy adds no energy label.
/// 3. 醒来那天是打卡当地日的报告（`DailyReport.effectiveWakeDay`，`FeelCheckInRules.checkIns(for:in:)`）补上感觉摘要（最新一条 + 今晨对
///    显示档的一致性），原子的「取最后一份 → 换感觉 → 不同才落」，改不了档。那天还没有报告（结算前就打卡）→ 结算后的补齐会带上。
///    给了 `insights` 时再重给那份报告的准备度解释（感觉 1、2 是「记下的」之一，T20，`InsightsService.refreshExplanation`）。
///
/// 一致率 `stats(through:)`：到 `through` 为止的早上打卡（每天最后一条）对各自那天报告的显示档，可比的最近 60 条、< 20 条不出。
/// 只记录与报告，**永不**据打卡改任何阈值（校准清单第 57 条是将来的规则）。读库失败的读口给 nil；落事件失败照抛（打卡没记下要让入口知道）。
public actor FeelCheckInService {

    private let store: VitalsStore
    private let labels: ForecastLabelRecorder?
    /// Swapped when the device's time zone changes (`adopt(calendar:)`).
    private var calendar: Calendar
    /// 每次打卡时现取的数据产品服务（组合根随档案重建它，`InsightsServiceSlot`）。
    private let insightsProvider: @Sendable () -> InsightsService?
    /// Reads the check-in's context at its time (`CheckInContextReader.context(at:)` in production); nil = none recorded.
    private let contextProvider: (@Sendable (Date) async -> CheckInContext?)?
    private let logger = Logger(subsystem: "com.longroad.app", category: "insights")

    /// How long a check-in waits for its context before it is stored without one: HealthKit answers a 10-minute step total and
    /// a 90-minute workout query in milliseconds, and the sheet closes only once the check-in is stored.
    static let contextReadLimit: TimeInterval = 1

    /// - `labels`：预报标签的落点（生产传与自评同一个 `ForecastLabelRecorder`）；nil = 不落标签。
    /// - `calendar`：app 的日历（打卡的当地时段与时区偏移）。
    /// - `insights`：打卡后重给报告的准备度解释（T20）；nil = 只换感觉摘要，解释等下一次补齐。
    public init(store: VitalsStore, labels: ForecastLabelRecorder?, calendar: Calendar, insights: InsightsService? = nil) {
        self.init(store: store, labels: labels, calendar: calendar, insightsProvider: { insights })
    }

    /// 同上，数据产品服务每次打卡时现取（组合根：服务随档案重建，本服务不随它重建）。
    /// - `contextProvider`: reads what the person had just been doing (research EV-2); nil = check-ins carry no context.
    public init(
        store: VitalsStore, labels: ForecastLabelRecorder?, calendar: Calendar,
        insightsProvider: @escaping @Sendable () -> InsightsService?,
        contextProvider: (@Sendable (Date) async -> CheckInContext?)? = nil
    ) {
        self.store = store
        self.labels = labels
        self.calendar = calendar
        self.insightsProvider = insightsProvider
        self.contextProvider = contextProvider
    }

    /// The device's time zone changed (30 October 2026, composition root `adoptCalendar`): check-ins recorded from now on take
    /// their slot and zone offset from `calendar`. Stored check-ins keep the offset they recorded (their local day follows it).
    public func adopt(calendar: Calendar) {
        self.calendar = calendar
    }

    /// The check-in's context, read for at most `contextReadLimit` (type comment); nil without a provider or past the limit.
    private func readContext(at time: Date) async -> CheckInContext? {
        guard let contextProvider else { return nil }
        let read: CheckInContext?? = await withTimeout(seconds: Self.contextReadLimit) { await contextProvider(time) }
        guard let read else {
            logger.notice("Check-in context: the read ran past its limit; the check-in is stored without it")
            return nil
        }
        return read
    }

    // MARK: - 写

    /// - `entry`: the surface answered on. `exposure`: what that surface's picture showed when the check-in opened (the entry point
    ///   takes it from the picture it drew, never recomputed here); nil = not known.
    @discardableResult
    public func record(feel: Int, energy: Int?, entry: CheckInEntry, exposure: CheckInExposure?, at: Date) async throws -> FeelCheckIn {
        guard FeelCheckInRules.isValid(feel: feel, energy: energy) else { throw FeelCheckInError.outOfRange }
        let offset = TimeInterval(calendar.timeZone.secondsFromGMT(for: at))
        let context = await readContext(at: at)
        let checkIn = FeelCheckIn(
            id: "feel.\(Int(at.timeIntervalSince1970.rounded(.down)))", recordedAt: at, timezoneOffset: offset,
            slot: FeelCheckInRules.slot(recordedAt: at, timezoneOffset: offset), feel: feel, energy: energy, entry: entry,
            feelQuestion: InsightsConstants.CheckIn.feelQuestion, energyQuestion: InsightsConstants.CheckIn.energyQuestion,
            exposure: exposure, context: context
        )
        let cycleID = try await store.latestCycle(before: at.addingTimeInterval(1))?.cycleID.rawValue ?? ""
        try await store.appendEvent(cycleID: cycleID, kind: FeelCheckIn.eventKind, detail: try CanonicalJSON.encode(checkIn), at: at)
        await labels?.record(checkInFeel: checkIn.feel, energy: checkIn.energy, referenceTime: at, at: at, checkInID: checkIn.id)
        do {
            let cycles = try await updateReport(for: checkIn, at: at)
            if let insights = insightsProvider() {
                for cycleID in cycles { await insights.refreshExplanation(cycleID: cycleID, at: at) }
            }
        } catch {
            logger.error("打卡后更新当天报告的感觉失败（结算后的补齐会带上）：\(String(describing: error), privacy: .public)")
        }
        return checkIn
    }

    // MARK: - 读

    /// 当地日 `day`（打卡自己的时区）里最后一条打卡；给了 `slot` 只看那个时段。没有或读不到为 nil。
    public func latest(for day: LocalDay, slot: CheckInSlot? = nil) async -> FeelCheckIn? {
        do {
            return try await Self.checkIns(store: store).last { FeelCheckInRules.localDay(of: $0) == day && (slot == nil || $0.slot == slot) }
        } catch {
            logger.error("读打卡失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 到 `through`（含）为止的滚动一致率（类型注释）；不够或读不到为 nil。
    public func stats(through: Date) async -> FeelAgreementStats? {
        do {
            return try await Self.stats(store: store, through: through)
        } catch {
            logger.error("算一致率时读库失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// `stats(through:)` 的本体（`FeelAgreementJob` 也用它）：不够为 nil，读库失败照抛。
    static func stats(store: VitalsStore, through: Date) async throws -> FeelAgreementStats? {
        let reports = try await DailyReportLog.latestReports(store: store)
        let tiers = Dictionary(reports.map { ($0.effectiveWakeDay, $0.displayTier) }, uniquingKeysWith: { _, later in later })
        let mornings = FeelCheckInRules.effective(try await checkIns(store: store).filter { $0.recordedAt <= through })
            .filter { $0.slot == .morning }
        let outcomes = mornings.map { checkIn -> FeelAgreement in
            guard let tier = tiers[FeelCheckInRules.localDay(of: checkIn)] else { return .noData }
            return FeelAgreementClassifier.classify(feel: checkIn.feel, displayTier: tier)
        }
        return FeelAgreementStats.compute(outcomes)
    }

    /// 库里全部打卡，按事件记录时刻升序；解不开的跳过。
    static func checkIns(store: VitalsStore) async throws -> [FeelCheckIn] {
        try await store.events(kind: FeelCheckIn.eventKind).compactMap { try? CanonicalJSON.decode(FeelCheckIn.self, from: $0.detail) }
    }

    // MARK: - 私有

    /// 醒来那天是这次打卡当地日的报告补上感觉摘要。那天可能有几个周期（跨时区的短周期），各自补。返回这些周期（按周期号升序）。
    private func updateReport(for checkIn: FeelCheckIn, at: Date) async throws -> [CycleID] {
        let wakeDay = FeelCheckInRules.localDay(of: checkIn)
        let lookback = at.addingTimeInterval(-3 * 86_400)
        let recent = try await store.events(kind: DailyReport.eventKind, from: lookback, to: .distantFuture)
        let cycles = Set(DailyReportLog.reports(in: recent).filter { $0.effectiveWakeDay == wakeDay }.map(\.cycleID))
        guard !cycles.isEmpty else { return [] }
        let all = try await Self.checkIns(store: store)
        let sorted = cycles.sorted(by: { $0.rawValue < $1.rawValue })
        for cycleID in sorted {
            try await DailyReportLog.update(cycleID: cycleID, at: at, store: store) { latest in
                let summary = FeelCheckInRules.summary(
                    checkIns: FeelCheckInRules.checkIns(for: latest, in: all), displayTier: latest.displayTier
                )
                return latest.enriched(
                    bodyAge: latest.bodyAge, action: latest.action, feel: summary, dataNotes: latest.dataNotes,
                    actionVersion: latest.versions.action
                )
            }
        }
        return sorted
    }
}
