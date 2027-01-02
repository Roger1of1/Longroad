import Foundation
import SceneEngine
import SceneRendering

/// 快照 → 组件时间线（阶段 3 计划 Task 14 核心规则「entries(from: now, until: 次日 04:00) → policy .atEnd」）。纯函数。
///
/// 展开本身只调 `SceneTimelineBuilder.entries(snapshot:from:until:)`——与 app 屏同一条代码路径（收口闸第 2 条「确定性跨进程」），
/// 这里只在它外面加组件才有的五件事：
/// 1. **有效期**：快照到 `horizon(after: generatedAt)`（之后第一个当地 04:00）为止；过了就只给过期占位（规格 10.6「绝不用旧值冒充今日值」）。
/// 2. **年龄行**：widget 进程自己写的「显示到何时」标志（`AgeLineFlag`）与快照里的 `ageLineUntil` 取较晚者，
///    展开器因此在「现在」与「3 秒后」各放一条（规格 10.2「放两个 timeline 条目」）。设置里隐藏了年龄行时两者都忽略。
/// 3. **会话按钮**：每条带「此刻会话在不在」；兜底时刻若不在展开的时刻里，补一条让按钮按时换回「开始」。
/// 4. **末条锚点**：展开器会去掉与前一条画面相同的条目（例如晚间字幕与白天相同时 20:00 那条），末条可能停在「现在」，
///    `.atEnd` 会让 WidgetKit 立刻再要时间线、白白循环。所以组件侧总在有效期终点自补一条过期占位作锚点：
///    `.atEnd` 恰在 04:00 触发，那时 app 若还没写新快照，组件显示的正是它该显示的线稿。条目封顶（48）时不补锚点，
///    末条就是展开到的最后时刻，`.atEnd` 在那之后续上。
/// 5. **The light** (D-UI-17, 9 November 2026): the picture is lit by the local time of each entry's date, so the timeline also
///    has an entry at each local half hour of the twilights whose light differs from the half hour before
///    (`SceneDaylight.moments`, about 7 in the evening and 6 in the morning, none by day or by night). They are in the same
///    timeline, so the widget asks for no more timelines than before; they come last for the cap (only as many as leave room
///    under `maxEntries` with the anchor), and two neighbouring entries are the same content only when their light is the same.
public enum SceneWidgetPlanner {

    /// 快照的有效期终点：`date` 之后第一个当地 `WidgetCoreConstants.horizonHour` 点整（严格之后）。
    /// LP4: the rule lives in SceneEngine (`SceneHorizon.after`, the same code) so the spirit reading's scene day and the widget's
    /// snapshot validity end at the same instant.
    public static func horizon(after date: Date, calendar: Calendar) -> Date {
        SceneHorizon.after(date, calendar: calendar)
    }

    /// 有快照时的时间线。
    /// - `ageLineFlagUntil`：widget 进程的年龄行标志（`AgeLineFlag.until(in:)`）；已过去的忽略。
    /// - `hidesAgeLine`：设置里隐藏了年龄行（`AgeLinePreference`）。为真时标志与快照里的 `ageLineUntil` 都忽略，年龄行文案也从
    ///   条目参数里拿掉（`allowsAgeLineTap` 因此为假，小人上不叠点击区）——文案不进渲染，画面不变。
    public static func timeline(
        snapshot: SceneSnapshot,
        focus: SceneWidgetFocus?,
        ageLineFlagUntil: Date?,
        hidesAgeLine: Bool = false,
        now: Date,
        calendar: Calendar
    ) -> SceneWidgetTimeline {
        let horizon = horizon(after: snapshot.generatedAt, calendar: calendar)
        let person: SceneWidgetPersonDay = person(of: snapshot, calendar: calendar)
        guard now < horizon else {
            // (He sleeps on in the picture that waits for the day, and gets up in it if none comes.)
            let stale: SceneWidgetTimeline = staleTimeline(focus: focus, now: now)
            return SceneWidgetTimeline(entries: stale.entries, policy: stale.policy, person: person)
        }

        let effective = hidesAgeLine
            ? withoutAgeLine(snapshot)
            : withAgeLine(snapshot, until: mergedAgeLineUntil(snapshot.ageLineUntil, flag: ageLineFlagUntil, now: now))
        let expanded = SceneTimelineBuilder.entries(snapshot: effective, from: now, until: horizon)
        let capped = expanded.count >= SceneConstants.Scene.Timeline.maxEntries
        let expandedByDate = Dictionary(expanded.map { ($0.date, $0) }, uniquingKeysWith: { first, _ in first })

        var times = expanded.map(\.date).filter { $0 < horizon }
        if !capped, let timeout = focus?.timeoutDate, timeout > now, timeout < horizon, expandedByDate[timeout] == nil {
            times.append(timeout)
            times.sort()
        }
        if !capped {
            times = withLightMoments(times, now: now, horizon: horizon, calendar: calendar)
        }

        var entries: [SceneWidgetEntry] = []
        entries.reserveCapacity(times.count + 1)
        for time in times {
            let parameters: SceneParameters
            let inAgeLineWindow: Bool
            if let expandedEntry = expandedByDate[time] {
                parameters = expandedEntry.parameters
                inAgeLineWindow = expandedEntry.showsAgeLine
            } else {
                parameters = SceneTimelineBuilder.parameters(at: time, snapshot: effective)
                inAgeLineWindow = effective.ageLineUntil.map { time < $0 } ?? false
            }
            let timer: SceneFocusTimer? = SceneFocusTimer.current(in: effective, at: time)
            let entry = SceneWidgetEntry(
                date: time,
                parameters: parameters,
                showsAgeLine: inAgeLineWindow && !parameters.ageLine.isEmpty,
                focusActive: focus?.isActive(at: time) ?? false,
                focusTimer: timer,
                session: focus?.session(at: time, timer: timer),
                placeholder: nil
            )
            if let last = entries.last, sameContent(last, entry, calendar: calendar) { continue }
            entries.append(entry)
        }

        if !capped {
            entries.append(.placeholder(.stale, at: horizon, focusActive: focus?.isActive(at: horizon) ?? false))
        }
        // D-UI-25: the morning in which what is said over the Home Screen widget is last night, while it lasts.
        let morningEnds: Date? = snapshot.figureAgeSetAt.map { WidgetFacts.morningEnds(setAt: $0, calendar: calendar) }
        return SceneWidgetTimeline(entries: entries, policy: .atEnd, morningEnds: morningEnds.flatMap { $0 > now ? $0 : nil }, person: person)
    }

    /// What the snapshot knows of the person's own day; of one that has expired too, for the night after its day.
    static func person(of snapshot: SceneSnapshot, calendar: Calendar) -> SceneWidgetPersonDay {
        SceneWidgetPersonDay(
            bedtime: bedtime(of: snapshot, calendar: calendar), settledAt: snapshot.figureAgeSetAt,
            wokeAt: snapshot.lastNightUntil?.addingTimeInterval(-WidgetCoreConstants.lastNightLasts),
            saidAt: snapshot.currentEnergyInputs?.reports.map(\.observedAt).max(), recoversUntil: snapshot.base.recovering ? snapshot.recoveringUntil : nil,
            drops: snapshot.currentEnergyInputs.map(drops) ?? []
        )
    }

    /// When the energy goes down from one predicted band into a deeper one in which there is little of it (from much to a middling one nobody tires). While
    /// an answer of the owner's counts nothing is predicted, and that one runs out is no drop: nothing has changed then but what is known.
    private static func drops(_ inputs: CurrentEnergyInputs) -> [Date] {
        inputs.predicted.map(\.at).filter { at in
            let before: SpiritReading = inputs.drawnReading(at: at.addingTimeInterval(-1))
            let after: SpiritReading = inputs.drawnReading(at: at)
            guard before.source == .predicted, after.source == .predicted, let one = before.band, let next = after.band else { return false }
            return next.depth > one.depth && next.depth >= SpiritBand.low.depth
        }
    }

    /// The person's usual bedtime on the snapshot's day (26 December 2026, D-UI-31: he sleeps from then on in the Home Screen widget). The snapshot
    /// does not name it, but its posture does: from half an hour before it a person who sits rests (`BasePostureSchedule`, `PostureMapper`).
    /// Where that says nothing, the hour the day's advice asks for; nil: neither, or not at night.
    ///
    /// Two other reasons to rest are no bedtime: a very low morning, which rests all day, and the time after a workout. A snapshot made later than
    /// half an hour before bedtime rests already: bedtime is then no later than half an hour after it was made.
    static func bedtime(of snapshot: SceneSnapshot, calendar: Calendar) -> Date? {
        let base: SceneParameters = snapshot.base
        var resting: Date?
        if base.slopeTier != .recover {
            resting = snapshot.basePostureTimeline?.last { $0.posture == .resting }?.start
            if resting == nil, base.posture == .resting, !base.recovering { resting = snapshot.generatedAt }
        }
        let before: TimeInterval = SceneConstants.Activity.PostureRule.restingBeforeBedtime
        let evening: Date? = resting?.addingTimeInterval(before)
        if let evening, isAtNight(evening, calendar: calendar) { return evening }
        for advice in [snapshot.eveningAdvice, base.advice] {
            guard case .bedtime(let minuteOfDay)? = advice else { continue }
            let hours: Int = WidgetCoreConstants.horizonHour
            let day: Date = calendar.startOfDay(for: snapshot.generatedAt.addingTimeInterval(-Double(hours) * 3_600))
            let isPastMidnight: Bool = minuteOfDay < hours * 60
            guard let date = calendar.date(byAdding: .day, value: isPastMidnight ? 1 : 0, to: day),
                  let asked = calendar.date(bySettingHour: minuteOfDay / 60, minute: minuteOfDay % 60, second: 0, of: date),
                  isAtNight(asked, calendar: calendar)
            else { continue }
            return asked
        }
        return nil
    }

    /// From seven in the evening until four, when the picture's day ends: a bedtime at another hour is not taken for his night.
    private static func isAtNight(_ date: Date, calendar: Calendar) -> Bool {
        let hour: Int = calendar.component(.hour, from: date)
        return hour >= 19 || hour < WidgetCoreConstants.horizonHour
    }

    /// 库里还没有场景快照（还没结算过）、却有进行中的会话：线稿态参数（与占位同一张），姿态取会话此刻的姿态（读段坐着读书、
    /// 走动段走、运动跑），按钮给「结束」、不能点小人（没有年龄行）。条目放在现在与之后每个段起点，兜底时刻换回「打开 Longroad」
    /// 占位。不自己再要：会话结束（按钮或 app）与第一次结算都会让 app 显式 reload。会话此刻不在进行中 → 与没有会话相同。
    public static func sessionWithoutSceneTimeline(focus: SceneWidgetFocus, now: Date) -> SceneWidgetTimeline {
        guard focus.isActive(at: now) else {
            return SceneWidgetTimeline(entries: [.placeholder(.noScene, at: now)], policy: .never)
        }
        let times = Array(([now] + focus.postureChanges(after: now)).prefix(SceneConstants.Scene.Timeline.maxEntries - 1))
        var entries = times.map { time in
            SceneWidgetEntry(
                date: time,
                parameters: sketch(posture: focus.posture(at: time)),
                showsAgeLine: false,
                focusActive: true,
                focusTimer: nil,
                session: focus.session(at: time, timer: nil),
                placeholder: nil
            )
        }
        entries.append(.placeholder(.noScene, at: focus.timeoutDate))
        return SceneWidgetTimeline(entries: entries, policy: .never)
    }

    /// 快照已过期：一条过期占位，会话进行中且兜底在后时再补一条让按钮按时换回「开始」。不自己再要（等 app）。
    public static func staleTimeline(focus: SceneWidgetFocus?, now: Date) -> SceneWidgetTimeline {
        var entries: [SceneWidgetEntry] = [.placeholder(.stale, at: now, focusActive: focus?.isActive(at: now) ?? false)]
        if let focus, focus.isActive(at: now) {
            entries.append(.placeholder(.stale, at: focus.timeoutDate, focusActive: false))
        }
        return SceneWidgetTimeline(entries: entries, policy: .never)
    }

    // MARK: - 私有

    /// 快照里的与 widget 标志取较晚者；都已过去（≤ now）为 nil。
    static func mergedAgeLineUntil(_ fromSnapshot: Date?, flag: Date?, now: Date) -> Date? {
        [fromSnapshot, flag].compactMap { $0 }.filter { $0 > now }.max()
    }

    private static func withAgeLine(_ snapshot: SceneSnapshot, until: Date?) -> SceneSnapshot {
        guard until != snapshot.ageLineUntil else { return snapshot }
        return snapshot.replacing(base: snapshot.base, ageLineUntil: until)
    }

    /// 占位线稿换一个姿态（其余逐字段不变）。
    private static func sketch(posture: Posture) -> SceneParameters {
        let base = SceneWidgetPlaceholder.parameters
        return SceneParameters(
            slopeTier: base.slopeTier,
            position: base.position,
            projectedPosition: base.projectedPosition,
            weather: base.weather,
            body: base.body,
            spirit: base.spirit,
            posture: posture,
            keyframePhase: base.keyframePhase,
            sketch: base.sketch,
            figureOpacity: base.figureOpacity,
            subtitle: base.subtitle,
            ageLine: base.ageLine,
            sceneVersion: base.sceneVersion,
            spiritReading: base.spiritReading
        )
    }

    /// 设置里隐藏了年龄行：不显示到任何时刻，文案清空（条目不再允许点小人）。
    private static func withoutAgeLine(_ snapshot: SceneSnapshot) -> SceneSnapshot {
        let base = snapshot.base
        return snapshot.replacing(
            base: SceneParameters(
                slopeTier: base.slopeTier,
                position: base.position,
                projectedPosition: base.projectedPosition,
                weather: base.weather,
                body: base.body,
                spirit: base.spirit,
                posture: base.posture,
                keyframePhase: base.keyframePhase,
                sketch: base.sketch,
                figureOpacity: base.figureOpacity,
                subtitle: base.subtitle,
                ageLine: "",
                sceneVersion: base.sceneVersion,
                // LP4 Step C: the reading stays, so the expansion keeps changing the spirit on time (`SceneTimelineBuilder`).
                spiritReading: base.spiritReading,
                // The daily age's phase 2 (SceneEngine 3.12.0): the day's age stays, so the widget draws the day's body.
                figureAge: base.figureAge,
                figureAgeCause: base.figureAgeCause,
                // SceneEngine 3.16.0: who he was last, while today's age is not known, so that he stays who he is.
                lastFigureAge: base.lastFigureAge,
                // SceneEngine 3.13.0: the snapshot's recovering state stays, as the expansion turns it off (`recoveringUntil`).
                recovering: base.recovering,
                // SceneEngine 3.15.0: what the day's sentence asks for, beside the sentence, and the day's numbers.
                advice: base.advice,
                readout: base.readout
            ),
            ageLineUntil: nil
        )
    }

    /// 除时刻外全部相同（WidgetKit 重画同一张画没有意义，与展开器的去重同一口径，外加按钮与计时两项）, and drawn in the same
    /// light (D-UI-17: every daytime moment has the same light, so by day this is the rule as before). `alone` asks the same
    /// of the pictures it changed.
    static func sameContent(_ lhs: SceneWidgetEntry, _ rhs: SceneWidgetEntry, calendar: Calendar) -> Bool {
        lhs.parameters == rhs.parameters
            && lhs.showsAgeLine == rhs.showsAgeLine
            && lhs.focusActive == rhs.focusActive
            && lhs.focusTimer == rhs.focusTimer
            && lhs.placeholder == rhs.placeholder
            && SceneDaylight(at: lhs.date, calendar: calendar) == SceneDaylight(at: rhs.date, calendar: calendar)
    }

    /// `times` (ascending, before the anchor) with the light's moments in `(now, horizon)` that are not there already
    /// (`SceneDaylight.moments`), the earliest first, as many as keep the timeline within `maxEntries` with its anchor.
    static func withLightMoments(_ times: [Date], now: Date, horizon: Date, calendar: Calendar) -> [Date] {
        let room: Int = SceneConstants.Scene.Timeline.maxEntries - 1 - times.count
        guard room > 0 else { return times }
        let taken: Set<Date> = Set(times)
        let moments: [Date] = SceneDaylight.moments(after: now, before: horizon, calendar: calendar).filter { !taken.contains($0) }
        guard !moments.isEmpty else { return times }
        return (times + moments.prefix(room)).sorted()
    }
}
