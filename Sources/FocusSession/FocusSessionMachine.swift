import Foundation
import VitalsCore

/// 读书专注「岩台加走动」与运动专注的状态机（规格 10.5）：纯函数，时刻全部由调用方传入，不用 `Date()`。
///
/// 两层 API：
/// - 原语（简报契约）：`start` / `phase(of:at:)` / `end` / `transitionTimes` / `completedSegments` / `walkPositionDelta` /
///   `isEligibleReadingSegment`。
/// - 归约（顶层硬约束）：`reduce(_:event:)`——`(state, event) → (state, effects)`，effects 是值（该发的通知、该记的事件、
///   该更新的 Live Activity 内容），由 Task 12 的服务执行；同一输入逐位相同的输出。
public enum FocusSessionMachine {

    // MARK: - 预排

    /// 开始一段会话：段表按每对节奏一次算到兜底时刻（`plannedSegments(kind:start:rhythms:)`）。
    /// `rhythms` 必须非空（违反是调用方编程错误）；`rhythm` 记 `rhythms[0]`（记录列的节奏，首对完整时 == `pairRhythms[0]`），
    /// `experimentArm` 记 `experimentTag`。只给一个节奏、标签 nil 时与 3.1.0 的 `start(kind:at:statusTier:rhythm:id:)` 逐位相同。
    public static func start(
        kind: FocusKind, at start: Date, statusTier: StatusTier?, rhythms: [Rhythm], id: UUID, experimentTag: String?
    ) -> FocusSessionState {
        precondition(!rhythms.isEmpty, "开始会话至少要一个节奏")
        return FocusSessionState(
            id: id, kind: kind, start: start, rhythm: rhythms[0], statusTier: statusTier,
            plannedSegments: plannedSegments(kind: kind, start: start, rhythms: rhythms),
            experimentArm: experimentTag
        )
    }

    /// 单一节奏、不做实验的开始（3.1.0 的原语，默认表 `Rhythm.standard(for:)` 或设置页覆盖）：
    /// = `start(kind:at:statusTier:rhythms: [rhythm], id:experimentTag: nil)`。
    public static func start(kind: FocusKind, at start: Date, statusTier: StatusTier?, rhythm: Rhythm, id: UUID) -> FocusSessionState {
        self.start(kind: kind, at: start, statusTier: statusTier, rhythms: [rhythm], id: id, experimentTag: nil)
    }

    /// 预排段表（规格 10.5「按节奏表一次算出整段会话」）。
    ///
    /// - 读书：从 `start` 起 读段 → 走动段 交替，直到累计 ≥ 3 h，最后一段截断在兜底时刻；第 k 对（读 + 走）用 `rhythms[k]`，
    ///   超出用最后一个——这是规格 9.2「每个读段开始时随机化」的注入点（各段独立、固定 p，开始时一次抽完等价于逐段抽），
    ///   阶段 3 只传一个。
    /// - 运动：单个 `.exercising` 段到 4 h 兜底。
    ///
    /// `rhythms` 必须非空；违反是调用方编程错误。
    public static func plannedSegments(kind: FocusKind, start: Date, rhythms: [Rhythm]) -> [Segment] {
        precondition(!rhythms.isEmpty, "预排至少要一个节奏")
        let deadline = start.addingTimeInterval(kind.timeout)
        switch kind {
        case .exercise:
            return [Segment(kind: .exercising, start: start, end: deadline)]
        case .reading:
            var segments: [Segment] = []
            var cursor = start
            var pair = 0
            while cursor < deadline {
                let rhythm = rhythms[min(pair, rhythms.count - 1)]
                let readingEnd = min(cursor.addingTimeInterval(rhythm.readingDuration), deadline)
                segments.append(Segment(kind: .reading, start: cursor, end: readingEnd))
                cursor = readingEnd
                guard cursor < deadline else { break }
                let walkingEnd = min(cursor.addingTimeInterval(rhythm.walkingDuration), deadline)
                segments.append(Segment(kind: .walking, start: cursor, end: walkingEnd))
                cursor = walkingEnd
                pair += 1
            }
            return segments
        }
    }

    // MARK: - 相

    /// `now` 时刻的相。已结束且 `now ≥ end` → `.ended(endReason)`；`now ≥ 兜底` → `.ended(.timeout)`（尚未落库也如此）；
    /// 否则落在哪个预排段（左闭右开）。`now < start` 按第一段（会话「即将开始」，不另设相）。
    public static func phase(of state: FocusSessionState, at now: Date) -> FocusPhase {
        if let end = state.end, now >= end {
            return .ended(reason: state.endReason ?? .user)
        }
        if now >= state.timeoutDate {
            return .ended(reason: .timeout)
        }
        guard let index = plannedSegmentIndex(in: state.plannedSegments, at: now) else {
            // 段表为空只可能来自手工构造的状态；按兜底结束处理而不是崩溃。
            return .ended(reason: .timeout)
        }
        let segment = state.plannedSegments[index]
        switch segment.kind {
        case .reading: return .reading(segment: segment, index: index)
        case .walking: return .walking(segment: segment, index: index)
        case .exercising: return .exercising(since: state.start)
        }
    }

    /// `now` 落在段表的哪一段（`phase(of:at:)` 的选段规则；组件读会话行的段表时也用它，与 app 同一口径）。
    /// 预排段连续无缝，`contains` 必中；手工构造的带缝段表退回「最后一个起点 ≤ now 的段」，再不然取第一段；段表为空为 nil。
    /// 不看会话是否已结束、是否过了兜底——那由调用方先判。
    public static func plannedSegmentIndex(in segments: [Segment], at now: Date) -> Int? {
        segments.firstIndex(where: { $0.contains(now) })
            ?? segments.lastIndex(where: { $0.start <= now })
            ?? (segments.isEmpty ? nil : 0)
    }

    // MARK: - 结束

    /// 记录结束。已结束再 end 无副作用。`at` 钳到 `[start, 兜底]`；`at ≥ 兜底` 时原因强制为 `.timeout`
    ///（app 睡着后补记的手动结束，真实的结束时刻与原因是兜底）。
    public static func end(_ state: inout FocusSessionState, at: Date, reason: EndReason) {
        guard !state.isEnded else { return }
        if at >= state.timeoutDate {
            state.end = state.timeoutDate
            state.endReason = .timeout
        } else {
            state.end = max(at, state.start)
            state.endReason = reason
        }
    }

    // MARK: - 通知时刻、已完成段

    /// 走动段起点 = 「起身走走」通知时刻，最多 `notificationCap` 个（按时间序取前 8）。运动会话为空。
    public static func transitionTimes(_ state: FocusSessionState) -> [Date] {
        Array(state.plannedSegments.lazy.filter { $0.kind == .walking }.map(\.start).prefix(FocusConstants.notificationCap))
    }

    /// 截止到 `min(until, end)` 实际发生的段：整段在截止前的照抄，跨截止的截断，截止后的丢弃；零长不出。
    public static func completedSegments(_ state: FocusSessionState, until: Date) -> [Segment] {
        let cutoff = min(until, state.end ?? until)
        var result: [Segment] = []
        for segment in state.plannedSegments {
            guard segment.start < cutoff else { break }
            if segment.end <= cutoff {
                result.append(segment)
            } else {
                result.append(Segment(kind: segment.kind, start: segment.start, end: cutoff))
            }
        }
        return result
    }

    // MARK: - 走动段位移

    /// Δu_walk（规格 10.5）：`walkingMinutes × 80 步/分` 对应的 u 增量 =
    /// (ladder.stepMicrolives(steps₀ + 80 × 分钟) − ladder.stepMicrolives(steps₀)) / (max − min)。阶梯退化（max ≤ min）给 0。
    public static func walkPositionDelta(walkingMinutes: Int, ladder: MicrolifeLadder, stepsAtStart: Double) -> Double {
        let range = ladder.maximum - ladder.minimum
        guard range > 0, range.isFinite else { return 0 }
        let steps0 = stepsAtStart.isFinite ? max(0, stepsAtStart) : 0
        let steps1 = steps0 + FocusConstants.walkStepsPerMinute * Double(max(0, walkingMinutes))
        return (ladder.stepMicrolives(atSteps: steps1) - ladder.stepMicrolives(atSteps: steps0)) / range
    }

    // MARK: - 合格读段（规格 9.2）

    /// 合格读段：读段、实际长度（按会话结束截断）≥ 10 分钟、且**会话**未被 3 小时兜底截断（规格 9.2「会话未被 3 小时兜底截断」；
    /// 裁定 R4-7-1，3.2.0 起为整场口径：兜底收尾多半是忘了结束，段内是否真在读书不可信，前面完整的读段也不合格）。
    /// 会话尚未结束时按「将在兜底截断」判，整场都不合格（结局未定）。
    public static func isEligibleReadingSegment(_ segment: Segment, session: FocusSessionState) -> Bool {
        guard segment.kind == .reading, !endedByTimeout(session) else { return false }
        let cutoff = min(session.end ?? session.timeoutDate, session.timeoutDate)
        let effectiveEnd = min(segment.end, cutoff)
        let minutes = effectiveEnd.timeIntervalSince(segment.start) / 60
        return minutes >= Double(FocusConstants.minimumEligibleReadingMinutes)
    }

    /// 会话是否（将）被兜底收尾：结束原因是 `.timeout`，或结束时刻（未结束按兜底时刻）不早于兜底时刻。
    /// `end(_:at:reason:)` 把兜底之后补记的结束一律改记为 `.timeout`，两个条件在状态机产出的状态上等价；并列写是为了手工构造的状态。
    public static func endedByTimeout(_ session: FocusSessionState) -> Bool {
        session.endReason == .timeout || (session.end ?? session.timeoutDate) >= session.timeoutDate
    }

    // MARK: - 归约：(state, event) → (state, effects)

    /// 事件驱动的归约。`state == nil` 是空闲。所有时刻来自事件；`upcomingWeather` 是 Live Activity 内容要携带的
    /// 未来 3 h 天气转换（会话服务从最新场景快照取，默认空）。规则：
    /// - `.start`：空闲或已结束（`end` 已写）→ 新会话（每对节奏、实验标签见 `start(kind:at:statusTier:rhythms:id:experimentTag:)`）
    ///   + 记事件 + 预约走动通知（读书）+ Live Activity + reload；未结束 → 忽略。
    ///   已过兜底时刻但还没 `end` 的会话也算未结束：先用 `.tick` 按兜底收尾（ended 事件、成本、Live Activity 收尾都在那条路上），
    ///   再开始——直接覆盖会留下 `end == nil` 的孤儿记录，旧会话的事件与成本全丢。
    /// - `.tick`：进行中且到兜底 → 兜底收尾；进行中未到 → 刷新 Live Activity 内容（服务按 `==` 去重）；其余忽略。
    /// - `.userEnd`：进行中 → 以 `.user` 收尾（到兜底则为 `.timeout`）。
    /// - `.exerciseEnded`：运动会话进行中 → 以 `.auto` 收尾；读书会话忽略（读书没有自动收尾）。
    /// - `.costComputed`：已结束 → 填 `cost`、Live Activity 带成本句；未结束忽略。
    /// - `.rate`：已结束且未评 → 填 `selfRating`、记事件、Live Activity 不再等评；已评或未结束忽略（一次点击，首击为准）。
    ///
    /// 收尾 effects 顺序固定：取消通知（读书）→ 记 `ended` 事件 → 算成本 → Live Activity 收尾内容 → 到期撤下 → reload。
    ///
    /// `language`：Live Activity 内容里成本句的语言（阶段 5 copy-en；由组合根在边界上决定，没有缺省值）。
    public static func reduce(
        _ state: FocusSessionState?, event: FocusEvent, upcomingWeather: [UpcomingWeather] = [], language: CopyLanguage
    ) -> FocusTransition {
        switch event {
        case .start(let kind, let at, let statusTier, let rhythms, let id, let experimentTag):
            if let current = state, !current.isEnded {
                return FocusTransition(state: current, effects: [])
            }
            let started = start(kind: kind, at: at, statusTier: statusTier, rhythms: rhythms, id: id, experimentTag: experimentTag)
            var effects: [FocusEffect] = [
                .recordEvent(FocusLogEntry(sessionID: id, at: at, payload: .started(kind))),
            ]
            let notifications = transitionTimes(started)
            if !notifications.isEmpty {
                effects.append(.scheduleWalkNotifications(at: notifications))
            }
            effects.append(.presentLiveActivity(content(started, at: at, upcomingWeather: upcomingWeather, language: language)))
            effects.append(.reloadWidget(.sessionStart))
            return FocusTransition(state: started, effects: effects)

        case .tick(let at):
            guard var current = state, !current.isEnded else {
                return FocusTransition(state: state, effects: [])
            }
            if at >= current.timeoutDate {
                end(&current, at: at, reason: .timeout)
                return FocusTransition(state: current, effects: endEffects(current, upcomingWeather: upcomingWeather, language: language))
            }
            return FocusTransition(state: current, effects: [.presentLiveActivity(content(current, at: at, upcomingWeather: upcomingWeather, language: language))])

        case .userEnd(let at):
            guard var current = state, !current.isEnded else {
                return FocusTransition(state: state, effects: [])
            }
            end(&current, at: at, reason: .user)
            return FocusTransition(state: current, effects: endEffects(current, upcomingWeather: upcomingWeather, language: language))

        case .exerciseEnded(let at):
            guard var current = state, !current.isEnded, current.kind == .exercise else {
                return FocusTransition(state: state, effects: [])
            }
            end(&current, at: at, reason: .auto)
            return FocusTransition(state: current, effects: endEffects(current, upcomingWeather: upcomingWeather, language: language))

        case .costComputed(let cost, let at):
            guard var current = state, current.isEnded else {
                return FocusTransition(state: state, effects: [])
            }
            current.cost = cost
            return FocusTransition(state: current, effects: [.presentLiveActivity(content(current, at: at, upcomingWeather: upcomingWeather, language: language))])

        case .rate(let rating, let at):
            guard var current = state, current.isEnded, current.selfRating == nil else {
                return FocusTransition(state: state, effects: [])
            }
            current.selfRating = rating
            return FocusTransition(state: current, effects: [
                .recordEvent(FocusLogEntry(sessionID: current.id, at: at, payload: .rated(rating))),
                .presentLiveActivity(content(current, at: at, upcomingWeather: upcomingWeather, language: language)),
            ])
        }
    }

    /// 收尾 effects（三条结束路径共用）。前置：`state` 已 `end`。
    private static func endEffects(
        _ state: FocusSessionState, upcomingWeather: [UpcomingWeather], language: CopyLanguage
    ) -> [FocusEffect] {
        guard let end = state.end, let reason = state.endReason else { return [] }
        var effects: [FocusEffect] = []
        if state.kind == .reading {
            effects.append(.cancelWalkNotifications)
        }
        effects.append(.recordEvent(FocusLogEntry(sessionID: state.id, at: end, payload: .ended(reason))))
        effects.append(.computeCost(until: end))
        effects.append(.presentLiveActivity(content(state, at: end, upcomingWeather: upcomingWeather, language: language)))
        effects.append(.dismissLiveActivity(after: end.addingTimeInterval(FocusConstants.endStateRetention)))
        effects.append(.reloadWidget(.sessionEnd))
        return effects
    }

    private static func content(
        _ state: FocusSessionState, at now: Date, upcomingWeather: [UpcomingWeather], language: CopyLanguage
    ) -> LiveActivityContent {
        LiveActivityContentBuilder.content(for: state, at: now, cost: state.cost, upcomingWeather: upcomingWeather, language: language)
    }
}
