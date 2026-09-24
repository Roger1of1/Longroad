import Foundation
import SceneEngine
import SceneRendering

/// 快照 → 组件时间线（阶段 3 计划 Task 14 核心规则「entries(from: now, until: 次日 04:00) → policy .atEnd」）。纯函数。
///
/// 展开本身只调 `SceneTimelineBuilder.entries(snapshot:from:until:)`——与 app 屏同一条代码路径（收口闸第 2 条「确定性跨进程」），
/// 这里只在它外面加组件才有的四件事：
/// 1. **有效期**：快照到 `horizon(after: generatedAt)`（之后第一个当地 04:00）为止；过了就只给过期占位（规格 10.6「绝不用旧值冒充今日值」）。
/// 2. **年龄行**：widget 进程自己写的「显示到何时」标志（`AgeLineFlag`）与快照里的 `ageLineUntil` 取较晚者，
///    展开器因此在「现在」与「3 秒后」各放一条（规格 10.2「放两个 timeline 条目」）。设置里隐藏了年龄行时两者都忽略。
/// 3. **会话按钮**：每条带「此刻会话在不在」；兜底时刻若不在展开的时刻里，补一条让按钮按时换回「开始」。
/// 4. **末条锚点**（Task 8 留的坑）：展开器会去掉与前一条画面相同的条目——阶段 3 字幕为空，20:00 晚间条目几乎总被去掉，
///    末条于是停在「现在」，`.atEnd` 会让 WidgetKit 立刻再要时间线、白白循环。所以组件侧总在有效期终点自补一条过期占位作锚点：
///    `.atEnd` 恰在 04:00 触发，那时 app 若还没写新快照，组件显示的正是它该显示的线稿。条目封顶（48）时不补锚点，
///    末条就是展开到的最后时刻，`.atEnd` 在那之后续上。
public enum SceneWidgetPlanner {

    /// 快照的有效期终点：`date` 之后第一个当地 `WidgetCoreConstants.horizonHour` 点整（严格之后）。
    public static func horizon(after date: Date, calendar: Calendar) -> Date {
        calendar.nextDate(
            after: date,
            matching: DateComponents(hour: WidgetCoreConstants.horizonHour, minute: 0, second: 0),
            matchingPolicy: .nextTime
        ) ?? date.addingTimeInterval(86_400)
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
        guard now < horizon else {
            return staleTimeline(focus: focus, now: now)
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
            let entry = SceneWidgetEntry(
                date: time,
                parameters: parameters,
                showsAgeLine: inAgeLineWindow && !parameters.ageLine.isEmpty,
                focusActive: focus?.isActive(at: time) ?? false,
                focusTimer: SceneFocusTimer.current(in: effective, at: time),
                placeholder: nil
            )
            if let last = entries.last, sameContent(last, entry) { continue }
            entries.append(entry)
        }

        if !capped {
            entries.append(.placeholder(.stale, at: horizon, focusActive: focus?.isActive(at: horizon) ?? false))
        }
        return SceneWidgetTimeline(entries: entries, policy: .atEnd)
    }

    /// 库里还没有场景快照（还没结算过）、却有进行中的会话：线稿态参数（与占位同一张），姿态取会话此刻的姿态（读段坐着读书、
    /// 走动段走、运动跑），按钮给「结束」、不能点小人（没有年龄行）。条目放在现在与之后每个段起点，兜底时刻换回「打开 DualVitals」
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
        return SceneSnapshot(
            base: snapshot.base,
            generatedAt: snapshot.generatedAt,
            weatherTimeline: snapshot.weatherTimeline,
            postureTimeline: snapshot.postureTimeline,
            eveningEntryAt: snapshot.eveningEntryAt,
            ageLineUntil: until,
            eveningSubtitle: snapshot.eveningSubtitle
        )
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
            sceneVersion: base.sceneVersion
        )
    }

    /// 设置里隐藏了年龄行：不显示到任何时刻，文案清空（条目不再允许点小人）。
    private static func withoutAgeLine(_ snapshot: SceneSnapshot) -> SceneSnapshot {
        let base = snapshot.base
        return SceneSnapshot(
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
                sceneVersion: base.sceneVersion
            ),
            generatedAt: snapshot.generatedAt,
            weatherTimeline: snapshot.weatherTimeline,
            postureTimeline: snapshot.postureTimeline,
            eveningEntryAt: snapshot.eveningEntryAt,
            ageLineUntil: nil,
            eveningSubtitle: snapshot.eveningSubtitle
        )
    }

    /// 除时刻外全部相同（WidgetKit 重画同一张画没有意义，与展开器的去重同一口径，外加按钮与计时两项）。
    private static func sameContent(_ lhs: SceneWidgetEntry, _ rhs: SceneWidgetEntry) -> Bool {
        lhs.parameters == rhs.parameters
            && lhs.showsAgeLine == rhs.showsAgeLine
            && lhs.focusActive == rhs.focusActive
            && lhs.focusTimer == rhs.focusTimer
            && lhs.placeholder == rhs.placeholder
    }
}
