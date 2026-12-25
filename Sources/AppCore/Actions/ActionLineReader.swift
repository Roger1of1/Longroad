import ActionEngine
import FocusSession
import Foundation
import Storage
import VitalsCore
import os

/// 字幕行上的动作的只读读取器（阶段 4b Task 16 规则 D）：场景服务每次写快照调一次 `lines(at:)`。不决定、不写任何东西。
///
/// 读法：库里最新结算的周期 → 该周期最后一条 `actionDecision`（安全降级后即替代决定）→ A 的投放进度（当地日读书会话里已开始的走动段
/// 分钟，`WalkProgress`）→ `ActionSubtitle.lines`。读不到（库错、解不开）或最新结算的周期还没有决定时两行都是 nil（沿用基准字幕）。
///
/// `fromEvening` 只属于**今天**的 20:00：决定的晚窗在今天 20:00 之前就已结束（最新结算还是昨天的、今天的周期还没结算）时给 ""
///（20:00 清空），不把昨晚的「前躺下」挂到今天的晚间条目上（规格 10.6「绝不用旧值冒充今日值」；晚窗在次日 04:00 结束，
/// 今天的 20:00 条目不在它里面）。此刻那一行照 `ActionSubtitle` 的时窗判（昨晚的晚窗到今晨 04:00 为止）。
public struct ActionLineReader: Sendable {
    /// 最新结算周期的决定只在这么近的记录里找（天）：决定在结算之后立即落，同周期的修正结算也在一天之内。
    // 裁定值，规格未给：两天覆盖「昨天的结算、今天还没结算」的一整天；更早的决定其时窗早已全部过去。
    static let decisionLookbackDays = 2

    private let store: VitalsStore
    private let calendar: Calendar
    /// 字幕行的语言（阶段 5 copy-en；决定只带语言中立的一行，这里按它渲染）。
    private let language: CopyLanguage
    private let logger = Logger(subsystem: "com.longroad.app", category: "action")

    public init(store: VitalsStore, calendar: Calendar, language: CopyLanguage) {
        self.store = store
        self.calendar = calendar
        self.language = language
    }

    /// 此刻的动作行与今天 20:00 起的行（见类型注释）。
    public func lines(at: Date) async -> ActionLines {
        do {
            guard let settlement = try await store.latestSettlement() else { return ActionLines(now: nil, fromEvening: nil) }
            let since = min(at, settlement.settledAt).addingTimeInterval(-TimeInterval(Self.decisionLookbackDays) * 86_400)
            let decisions = try await ActionEventLog.effectiveDecisions(store: store, since: since)
            guard let decision = decisions[settlement.cycleID] else { return ActionLines(now: nil, fromEvening: nil) }
            var walked: Double = 0
            if decision.action == .walk {
                walked = try await walkedMinutes(at: at)
            }
            let lines = ActionSubtitle.lines(decision: decision, at: at, walkedMinutes: walked, language: language)
            let eveningEntry = SceneInputsBuilder.eveningEntry(on: at, calendar: calendar)
            let tonight = decision.evening.map { $0.until > eveningEntry } ?? false
            return ActionLines(
                now: lines.now, fromEvening: tonight ? lines.fromEvening : "", nowAdvice: lines.nowAdvice, eveningAdvice: lines.eveningAdvice
            )
        } catch {
            logger.error("读取字幕行的动作失败，按没有：\(String(describing: error), privacy: .public)")
            return ActionLines(now: nil, fromEvening: nil)
        }
    }

    /// `at` 所在当地日内、读书会话里已开始的走动段分钟（跨午夜开始的会话也算进今天的那一段）。
    private func walkedMinutes(at: Date) async throws -> Double {
        let dayStart = calendar.startOfDay(for: at)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86_400)
        let lookback = calendar.date(byAdding: .day, value: -1, to: dayStart) ?? dayStart.addingTimeInterval(-86_400)
        let sessions = try await store.focusSessions(from: lookback, to: at.addingTimeInterval(1))
            .compactMap(FocusSessionRecordMapper.state)
        return WalkProgress.walkedMinutes(sessions: sessions, day: DateInterval(start: dayStart, end: dayEnd), now: at)
    }
}
