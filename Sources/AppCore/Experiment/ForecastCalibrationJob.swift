import Foundation
import Insights
import os
import SceneEngine
import Storage
import VitalsCore

/// 精神预报的标签校准与记分卡（规格 10.3「校准」；阶段 4 计划 Task 11；阶段 7 Task 26，裁定 R-P7-32、R-P7-F5、R-P7-F6）：
/// `WeeklyJobRunner` 每 4 周（`everyWeeks`）在那周第一次结算成功后调它。
///
/// 一次运行（第 w 周）：
/// 1. 截止 = 第 w 周周一 00:00（与实验周分析同一个周起点，`ExperimentAnalysisJob.weekStart`）。
///    Labels = the session-rating events (`forecastLabel`) and check-in label events (`forecastCheckInLabel`) recorded in
///    `[cutoff − 26 weeks, cutoff)`; undecodable ones are skipped and logged. Payloads written before SceneEngine 3.7.0 get their
///    meaning recovered (`ForecastLabelRecovery`: session kind → session rating; check-in kind → energy or feeling from the retained
///    `feelCheckIn` event, otherwise legacy unknown). Per local day and slot only the latest check-in's labels are kept (R-P7-40 /
///    R-P7-F5, `checkInLabels`). Calibration and the scorecard use only the `.energy` labels
///    (`ForecastCalibrator.trainsEnergyForecast`, research handoff LP2); session ratings and feel answers stay in the store,
///    identifiable, but never train or score the energy forecast.
///    校准与记分卡的 `now` 都取截止——结果只取决于库里的数据与周序号，同一库同一周重跑逐位相同，
///    与哪一刻跑无关。截止之后才落的标签（参考时刻在截止之前）留给下一轮。
/// 2. 记分卡（`ForecastScorecard.evaluate`，每条标签按它当时生效的个人参数重算——参数轨迹来自库里全部 `forecastCalibration` 运行记录）：
///    可评分的标签 ≥ 20 条才落一条 `forecastScorecard` 事件；同一截止已经落过就不再落。与校准跑不跑无关。
/// 3. `ForecastCalibrator.step`：距上次 < 4 周或有效标签 < 30 条 → 不改状态（个人参数与规格初值或上次结果相同）。
/// 4. 跑了：先落一条 `forecastCalibration`（detail = 运行记录，挂在最新结算的周期上，记录时刻取注入的 `now`），再存个人参数
///    （`"forecast.calibration"`）。任何一步失败都抛出——运行器不记本周，下次结算补跑。
///
/// 幂等：状态存入后同一周重跑，`lastRunAt` 就是截止，距上次 0 天，不跑；记分卡按截止去重。事件落库后、状态存入前进程被杀，补跑会把同一轮
///（逐位相同的）运行再记一条，参数不会多挪一格（状态没存，补跑从同一个旧状态出发）。
public struct ForecastCalibrationJob: WeeklyJob {
    public static let jobID = "forecastCalibration"

    public var id: String { Self.jobID }
    public var everyWeeks: Int { SceneConstants.Forecast.Calibration.intervalWeeks }

    private let store: VitalsStore
    private let defaults: SharedDefaults
    private let calendar: Calendar
    private let now: @Sendable () -> Date
    private static let logger = Logger(subsystem: "com.longroad.app", category: "forecast")
    private static let secondsPerWeek: TimeInterval = 7 * 86_400

    /// - `calendar`：与运行器同一个日历（周一换周）；组合根传 app 的日历。
    /// - `now`：只用作事件的记录时刻。
    public init(store: VitalsStore, defaults: SharedDefaults, calendar: Calendar, now: @escaping @Sendable () -> Date) {
        self.store = store
        self.defaults = defaults
        self.calendar = calendar
        self.now = now
    }

    public func run(weekIndex: Int) async throws {
        guard let cutoff = ExperimentAnalysisJob.weekStart(weekIndex, calendar: calendar) else {
            throw ExperimentAnalysisJob.WeekStartUnavailable(weekIndex: weekIndex)
        }
        let state = ForecastCalibrationState.load(from: defaults)
        let labels = try await Self.labels(store: store, before: cutoff)
        let cycleID = try await store.latestSettlement()?.cycleID ?? ""

        try await recordScorecard(labels: labels, cutoff: cutoff, cycleID: cycleID)

        let (next, run) = ForecastCalibrator.step(state: state, labels: labels, now: cutoff)
        guard let run else {
            Self.logger.info("Forecast calibration skipped in week \(weekIndex, privacy: .public) (under 4 weeks since the last run or under 30 usable energy labels; \(labels.count, privacy: .public) labels of any outcome in the window)")
            return
        }
        try await store.appendEvent(
            cycleID: cycleID, kind: AppCoreConstants.ForecastCalibration.runEventKind,
            detail: try CanonicalJSON.encode(run), at: now()
        )
        try next.save(to: defaults)
        if run.to != run.from {
            Self.logger.notice("精神预报个人参数移动一步（\(run.labels, privacy: .public) 条标签）")
        }
    }

    // MARK: - 标签

    /// All labels recorded in `[cutoff − 26 weeks, cutoff)`, with their meaning recovered (type comment item 1): session ratings are all
    /// kept; check-in labels keep only the latest check-in of each slot (`checkInLabels`). Sorted by (reference time, rating, outcome).
    /// All outcomes are returned (they stay identifiable); the engine uses only `.energy`.
    static func labels(store: VitalsStore, before cutoff: Date) async throws -> [ForecastLabel] {
        let windowStart = cutoff.addingTimeInterval(-Double(ForecastCalibrator.labelWindowWeeks) * secondsPerWeek)
        let sessions = try await store.events(kind: AppCoreConstants.ForecastCalibration.labelEventKind, from: windowStart, to: cutoff)
            .compactMap { decode($0).map(ForecastLabelRecovery.sessionLabel) }
        let checkInEvents = try await store.events(kind: AppCoreConstants.ForecastCalibration.checkInLabelEventKind, from: windowStart, to: cutoff)
            .compactMap { event in decode(event).map { (label: $0, recordedAt: event.recordedAt) } }
        // Legacy check-in labels (no outcome) are matched with the retained check-ins; read them only when needed.
        let answers: [ForecastLabelRecovery.CheckInAnswers]
        if checkInEvents.contains(where: { $0.label.outcome == .legacyUnknown }) {
            answers = try await checkInAnswers(store: store)
        } else {
            answers = []
        }
        let checkIns: [(label: ForecastLabel, recordedAt: Date)] = checkInEvents.map { entry in
            (label: ForecastLabelRecovery.checkInLabel(entry.label, checkIns: answers), recordedAt: entry.recordedAt)
        }
        return (sessions + checkInLabels(checkIns)).sorted(by: isEarlier)
    }

    /// The answers of every stored check-in (`feelCheckIn` events; undecodable ones skipped), for recovering legacy check-in labels.
    static func checkInAnswers(store: VitalsStore) async throws -> [ForecastLabelRecovery.CheckInAnswers] {
        try await store.events(kind: FeelCheckIn.eventKind).compactMap { event in
            guard let checkIn = try? CanonicalJSON.decode(FeelCheckIn.self, from: event.detail) else { return nil }
            return ForecastLabelRecovery.CheckInAnswers(recordedAt: checkIn.recordedAt, feel: checkIn.feel, energy: checkIn.energy)
        }
    }

    /// 打卡标签的同时段覆盖（R-P7-F5，与 R-P7-40 同一口径）：同一当地日（打卡自己的时区 = 标签输入的 `timezoneOffset`）同一时段
    ///（`FeelCheckInRules.slot`：< 12:00 早、< 18:00 午、其余晚）只留记录时刻最晚的一条（再按参考时刻、评分）。改口的那一下替掉手滑的前一下，
    /// 一个时段不因多点几下而多算几条。结果与输入顺序无关。
    /// Since LP2 one check-in can write two labels (energy and feeling) with the same record and reference time. The rule stays per
    /// check-in: the latest check-in of a slot supplies all of that slot's labels, one per outcome, so a later check-in that skipped
    /// the energy question leaves the slot without an energy label (as in 3.6.0, where it replaced the slot's only label).
    static func checkInLabels(_ checkIns: [(label: ForecastLabel, recordedAt: Date)]) -> [ForecastLabel] {
        let slots: [String] = checkIns.map { slotKey($0.label) }
        // Pass 1: the stamp (record time, reference time) of the latest check-in in each slot.
        var winners: [String: (recordedAt: Date, referenceTime: Date)] = [:]
        for (slot, entry) in zip(slots, checkIns) {
            if let current = winners[slot], !isLaterStamp(entry, than: current) { continue }
            winners[slot] = (recordedAt: entry.recordedAt, referenceTime: entry.label.referenceTime)
        }
        // Pass 2: only that check-in's labels, one per outcome (the rating breaks a remaining tie).
        var latest: [String: (label: ForecastLabel, recordedAt: Date)] = [:]
        for (slot, entry) in zip(slots, checkIns) {
            guard let winner = winners[slot], winner.recordedAt == entry.recordedAt, winner.referenceTime == entry.label.referenceTime else {
                continue
            }
            let key = "\(slot).\(entry.label.outcome.rawValue)"
            if let existing = latest[key], !isLater(entry, than: existing) { continue }
            latest[key] = entry
        }
        return latest.keys.sorted().compactMap { latest[$0]?.label }
    }

    /// The local day and slot of a check-in label: "day.slot".
    private static func slotKey(_ label: ForecastLabel) -> String {
        let offset = label.inputs.timezoneOffset
        let day = LocalDay(date: label.referenceTime, calendar: Calendar.deterministic(offset: offset))
        let slot = FeelCheckInRules.slot(recordedAt: label.referenceTime, timezoneOffset: offset)
        return "\(day.dayNumber).\(slot.rawValue)"
    }

    private static func isLaterStamp(
        _ entry: (label: ForecastLabel, recordedAt: Date), than stamp: (recordedAt: Date, referenceTime: Date)
    ) -> Bool {
        if entry.recordedAt != stamp.recordedAt { return entry.recordedAt > stamp.recordedAt }
        return entry.label.referenceTime > stamp.referenceTime
    }

    private static func isLater(
        _ lhs: (label: ForecastLabel, recordedAt: Date), than rhs: (label: ForecastLabel, recordedAt: Date)
    ) -> Bool {
        if lhs.recordedAt != rhs.recordedAt { return lhs.recordedAt > rhs.recordedAt }
        if lhs.label.referenceTime != rhs.label.referenceTime { return lhs.label.referenceTime > rhs.label.referenceTime }
        return lhs.label.rating > rhs.label.rating
    }

    private static func isEarlier(_ lhs: ForecastLabel, _ rhs: ForecastLabel) -> Bool {
        if lhs.referenceTime != rhs.referenceTime { return lhs.referenceTime < rhs.referenceTime }
        if lhs.rating != rhs.rating { return lhs.rating < rhs.rating }
        return lhs.outcome.rawValue < rhs.outcome.rawValue
    }

    // MARK: - 记分卡

    /// 类型注释第 2 条。参数轨迹 = 库里全部 `forecastCalibration` 运行记录（每 4 周至多一条，读全表）。
    private func recordScorecard(labels: [ForecastLabel], cutoff: Date, cycleID: String) async throws {
        let existing = try await store.events(kind: ForecastScorecard.eventKind)
            .compactMap { try? CanonicalJSON.decode(ForecastScorecard.self, from: $0.detail) }
        guard !existing.contains(where: { $0.evaluatedAt == cutoff }) else { return }
        let runs = try await store.events(kind: AppCoreConstants.ForecastCalibration.runEventKind)
            .compactMap { try? CanonicalJSON.decode(ForecastCalibrationRun.self, from: $0.detail) }
        guard let scorecard = ForecastScorecard.evaluate(labels: labels, runs: runs, now: cutoff) else {
            Self.logger.info("No forecast scorecard (under 20 scorable energy labels; \(labels.count, privacy: .public) labels of any outcome in the window)")
            return
        }
        try await store.appendEvent(cycleID: cycleID, kind: ForecastScorecard.eventKind, detail: try CanonicalJSON.encode(scorecard), at: now())
    }

    /// 库里最新的记分卡（按评分截止；没有或解不开为 nil）。方法页与 `lr-inspect` 读它。
    /// Cards scored before SceneEngine 3.7.0 are skipped (`isEnergyOnly`): they mixed session ratings and `energy ?? feel` values
    /// and no longer match the copy, which says the score is against energy answers. Until the first energy-only card is written,
    /// the app shows the not-enough sentence. Stored events are untouched; lr-inspect still lists every card with its version.
    public static func latestScorecard(store: VitalsStore) async throws -> ForecastScorecard? {
        try await store.events(kind: ForecastScorecard.eventKind)
            .compactMap { try? CanonicalJSON.decode(ForecastScorecard.self, from: $0.detail) }
            .filter { isEnergyOnly($0) }
            .max { $0.evaluatedAt < $1.evaluatedAt }
    }

    /// First SceneEngine version whose scorecard scores only `.energy` labels (research handoff LP2). If LP2 lands under another
    /// version number (for example after LP1's bump), change it here.
    static let energyOnlyScorecardVersion = "3.7.0"

    /// Whether a card was scored on energy answers only. The comparison is numeric, so "3.10.0" is not older than "3.7.0".
    static func isEnergyOnly(_ card: ForecastScorecard) -> Bool {
        card.sceneVersion.compare(energyOnlyScorecardVersion, options: .numeric) != .orderedAscending
    }

    private static func decode(_ event: EventLogSnapshot) -> ForecastLabel? {
        do {
            return try CanonicalJSON.decode(ForecastLabel.self, from: event.detail)
        } catch {
            logger.error("\(event.kind, privacy: .public) 事件解不开，这一轮跳过它：\(String(describing: error), privacy: .public)")
            return nil
        }
    }
}
