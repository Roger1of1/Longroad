import Foundation
import VitalsCore

/// 时间线展开（规格 10.6「刷新」：结算时放入当天所有天气转换时刻与 20:00 晚间条目；会话开始时放入整段会话的读 / 走交替条目；
/// 年龄行的 3 秒收回条目——这些不消耗 reload 预算）。纯值展开，widget 进程可调用。
///
/// 条目时刻 = {from} ∪ 天气转换 ∪ 姿态区间端点 ∪ eveningEntryAt ∪ ageLineUntil，裁到 [from, until]，升序；
/// 每条的参数由 `base` 替换 weather / posture / position（+Δu）得到，`showsAgeLine` 只在 [from, ageLineUntil) 内为真。
/// 3.3.0（阶段 4b Task 16）：≥ `eveningEntryAt` 的条目字幕行用 `eveningSubtitle ?? base.subtitle`（"" 即清空）；
/// `eveningSubtitle` 为 nil（旧快照）时与 3.2.0 逐位相同。
/// 3.9.0: the snapshot's `basePostureTimeline` gives the posture where no session interval applies (change points: the latest
/// interval started), and its starts are entry times; without it (nil) the expansion is bitwise as 3.8.0.
/// 3.11.0 (LP4 Step C): a snapshot whose base carries a spirit reading (composed under `.currentEnergy`) and its current-energy inputs
/// draws the reading at each entry's time (`CurrentEnergyInputs.drawnReading(at:)`: an answer's end, a predicted change, the scene
/// day's end), and those instants are entry times (`CurrentEnergyInputs.changeTimes`), so the spirit changes on time with the app
/// asleep. A base without a reading (`.morningTier`, older snapshots) keeps its spirit for the whole expansion, bitwise as 3.10.0.
/// 3.13.0: a recovering base (`SceneParameters.recovering`) stays recovering until the snapshot's `recoveringUntil`, which is an
/// entry time; a base that is not recovering, or a snapshot without the instant, expands as 3.12.0.
/// 相邻两条参数与标志都相同的后一条去掉（WidgetKit 重画同一张画没有意义），总数封顶 `SceneConstants.Scene.Timeline.maxEntries`。
public enum SceneTimelineBuilder {

    public static func entries(snapshot: SceneSnapshot, from: Date, until: Date) -> [SceneTimelineEntry] {
        guard until >= from else { return [] }
        let times = candidateTimes(snapshot: snapshot, from: from, until: until)
        let intervals = sortedIntervals(snapshot)   // 一次展开只排一次序，逐时刻复用
        let baseIntervals = sortedBaseIntervals(snapshot)
        var entries: [SceneTimelineEntry] = []
        entries.reserveCapacity(times.count)
        for time in times {
            let entry = SceneTimelineEntry(
                date: time,
                parameters: parameters(at: time, snapshot: snapshot, sortedIntervals: intervals, sortedBaseIntervals: baseIntervals),
                showsAgeLine: showsAgeLine(at: time, from: from, until: snapshot.ageLineUntil)
            )
            if let last = entries.last, last.parameters == entry.parameters, last.showsAgeLine == entry.showsAgeLine {
                continue
            }
            entries.append(entry)
            if entries.count >= SceneConstants.Scene.Timeline.maxEntries { break }
        }
        return entries
    }

    /// 时刻 `t` 的画面：基参数替换天气、姿态、位置（会话走动段的 Δu 累积）与 20:00 起的字幕行。
    public static func parameters(at time: Date, snapshot: SceneSnapshot) -> SceneParameters {
        parameters(
            at: time, snapshot: snapshot, sortedIntervals: sortedIntervals(snapshot), sortedBaseIntervals: sortedBaseIntervals(snapshot)
        )
    }

    /// `intervals` 与 `baseIntervals` 必须已按起点升序（`sortedIntervals(_:)`、`sortedBaseIntervals(_:)`）。
    static func parameters(
        at time: Date, snapshot: SceneSnapshot, sortedIntervals intervals: [PostureInterval],
        sortedBaseIntervals baseIntervals: [PostureInterval] = []
    ) -> SceneParameters {
        let base = snapshot.base
        let position = position(at: time, base: base, intervals: intervals, origin: snapshot.generatedAt)
        let reading = spiritReading(at: time, snapshot: snapshot)
        return base.replacing(
            weather: weather(at: time, base: base, transitions: snapshot.weatherTimeline),
            posture: posture(at: time, base: base, intervals: intervals, baseIntervals: baseIntervals),
            position: position,
            projectedPosition: SceneComposer.visibleProjection(base.projectedPosition, position: position),
            subtitle: subtitle(at: time, snapshot: snapshot),
            advice: advice(at: time, snapshot: snapshot),
            spirit: reading?.spirit ?? base.spirit,
            spiritReading: reading ?? base.spiritReading,
            recovering: recovering(at: time, snapshot: snapshot)
        )
    }

    /// 3.13.0: the base's `recovering` before the snapshot's `recoveringUntil` (all the way when it has none), false from it.
    static func recovering(at time: Date, snapshot: SceneSnapshot) -> Bool {
        guard snapshot.base.recovering else { return false }
        return snapshot.recoveringUntil.map { time < $0 } ?? true
    }

    /// 3.11.0: the drawn spirit reading at `time` when the snapshot follows current energy (its base carries a reading and the
    /// snapshot its inputs); nil otherwise (the base's spirit holds).
    static func spiritReading(at time: Date, snapshot: SceneSnapshot) -> SpiritReading? {
        guard snapshot.base.spiritReading != nil, let inputs = snapshot.currentEnergyInputs else { return nil }
        return inputs.drawnReading(at: time)
    }

    /// 字幕行：`eveningEntryAt` 起（含）用 `eveningSubtitle`，它为 nil 或还没到 20:00 时沿用基参数的。The subtitle of
    /// `parameters(at:snapshot:)`, without building the rest (Home's chrome reads it for every frame of its text).
    public static func subtitle(at time: Date, snapshot: SceneSnapshot) -> String {
        guard let evening = snapshot.eveningEntryAt, time >= evening, let text = snapshot.eveningSubtitle else {
            return snapshot.base.subtitle
        }
        return text
    }

    /// 3.15.0: what the line of `subtitle(at:snapshot:)` asks for, by the same rule, so the words and the advice are always one
    /// line's: the evening's where the evening's words stand, else the base's.
    static func advice(at time: Date, snapshot: SceneSnapshot) -> DayAdvice? {
        guard let evening = snapshot.eveningEntryAt, time >= evening, snapshot.eveningSubtitle != nil else {
            return snapshot.base.advice
        }
        return snapshot.eveningAdvice
    }

    static func sortedIntervals(_ snapshot: SceneSnapshot) -> [PostureInterval] {
        snapshot.postureTimeline.sorted { $0.start < $1.start }
    }

    static func sortedBaseIntervals(_ snapshot: SceneSnapshot) -> [PostureInterval] {
        (snapshot.basePostureTimeline ?? []).sorted { $0.start < $1.start }
    }

    // MARK: - 各字段的替换规则

    /// 天空空白（睡眠记录缺失 / 无天气）时时刻表不生效；否则取最后一个 `at ≤ t` 的转换，都在 t 之后则沿用基参数。
    /// 与「过滤 at ≤ t 再按 at 取最大、并列取先出现的」同一结果，只是不分配中间数组。
    static func weather(at time: Date, base: SceneParameters, transitions: [WeatherTransition]) -> Weather? {
        guard !base.sketch.contains(.emptySky) else { return base.weather }
        var latest: WeatherTransition?
        for transition in transitions where transition.at <= time {
            if let current = latest, !(current.at < transition.at) { continue }
            latest = transition
        }
        return latest?.weather ?? base.weather
    }

    /// 落在某个姿态区间（左闭右开）→ 该区间的姿态；已过最后一个区间的终点（会话到了兜底时刻、app 还没醒来落库）→ 站着，
    /// 与 Live Activity 收尾画面一致（`FocusConstants.Posture.standing`「结束后站着」）；其余（区间之前、没有区间）→ the latest base
    /// posture interval started by `time` (3.9.0; the intervals are contiguous and the last one holds past its end), else 基参数.
    static func posture(
        at time: Date, base: SceneParameters, intervals: [PostureInterval], baseIntervals: [PostureInterval] = []
    ) -> Posture {
        if let interval = intervals.first(where: { $0.start <= time && time < $0.end }) {
            return interval.posture
        }
        if let lastEnd = intervals.lazy.map(\.end).max(), time >= lastEnd {
            return .standing
        }
        if let interval = baseIntervals.last(where: { $0.start <= time }) {
            return interval.posture
        }
        return base.posture
    }

    /// u(t) = base.u + 各走动段落在 [origin, t] 内那部分的 Δu 份额，钳 [0, 1]；`origin` = 快照生成时刻。
    ///
    /// base.u 由生成时刻的实测步数算出，已含那之前实际走过的步数；会话中途写的快照（位置刷新、点小人、运动结束）若再从区间起点累积，
    /// 已走完的段会被加第二遍、进行中段的已过部分也会重复，小人前跳。所以只累积 origin 之后的部分。
    /// 快照在区间开始之前生成（会话开始时写的快照）走原公式：已结束段整段 Δu、进行中段 Δu × 已过比例——与不设原点逐位相同。
    /// Ruling: no accumulation while the figure is sketched (`figureSketch`). Δu is the rhythm table's expected steps, not measured
    /// ones, so a placeholder figure must not move on expectation. Since SceneEngine 3.10.0 (9 November 2026) the composer sketches
    /// the figure only when the picture has none of today's data, where it sits at u = 0; body-age calibration and low watch wear no
    /// longer set the flag, so a calibrating user's figure walks during a walking segment (closes ui-scene-elements.md open item 8 and
    /// LP5 audit gap G6). Snapshots written before 3.10.0 keep the old flags and expand as they did.
    static func position(at time: Date, base: SceneParameters, intervals: [PostureInterval], origin: Date) -> Double {
        guard !base.sketch.contains(.figureSketch) else { return base.position }
        var position = base.position
        for interval in intervals where interval.positionDelta.isFinite {
            let length = interval.end.timeIntervalSince(interval.start)
            if origin <= interval.start {
                if interval.end <= time {
                    position += interval.positionDelta
                } else if interval.start <= time {
                    guard length > 0 else { continue }
                    position += interval.positionDelta * (time.timeIntervalSince(interval.start) / length)
                }
            } else {
                let upper = min(interval.end, time)
                guard length > 0, upper > origin else { continue }
                position += interval.positionDelta * (upper.timeIntervalSince(origin) / length)
            }
        }
        return PositionMapper.clampUnit(position)
    }

    static func showsAgeLine(at time: Date, from: Date, until: Date?) -> Bool {
        guard let until else { return false }
        return time >= from && time < until
    }

    /// 候选时刻去重、裁窗、升序。
    static func candidateTimes(snapshot: SceneSnapshot, from: Date, until: Date) -> [Date] {
        var times: Set<Date> = [from]
        for transition in snapshot.weatherTimeline {
            times.insert(transition.at)
        }
        for interval in snapshot.postureTimeline {
            times.insert(interval.start)
            times.insert(interval.end)
        }
        for interval in snapshot.basePostureTimeline ?? [] {
            times.insert(interval.start)
        }
        if let evening = snapshot.eveningEntryAt {
            times.insert(evening)
        }
        if let ageLineUntil = snapshot.ageLineUntil {
            times.insert(ageLineUntil)
        }
        if snapshot.base.spiritReading != nil, let inputs = snapshot.currentEnergyInputs {
            times.formUnion(inputs.changeTimes(from: from, until: until))
        }
        if snapshot.base.recovering, let end = snapshot.recoveringUntil {
            times.insert(end)
        }
        return times.filter { $0 >= from && $0 <= until }.sorted()
    }
}

extension SceneParameters {

    /// These parameters in another posture and nothing else changed (`walkingByDay(focusActive:)`; what he does in the Home Screen widget).
    public func replacing(posture: Posture) -> SceneParameters {
        replacing(
            weather: weather, posture: posture, position: position, projectedPosition: projectedPosition, subtitle: subtitle,
            advice: advice, spirit: spirit, spiritReading: spiritReading, recovering: recovering
        )
    }

    /// These parameters with him, and the mark ahead of him, at another place on the road and nothing else changed
    /// (`SceneTimelineComparison`, `withoutProjectedPosition`).
    func replacing(position: Double, projectedPosition: Double?) -> SceneParameters {
        replacing(
            weather: weather, posture: posture, position: position, projectedPosition: projectedPosition, subtitle: subtitle,
            advice: advice, spirit: spirit, spiritReading: spiritReading, recovering: recovering
        )
    }

    /// 时间线展开用：只换天气、姿态、位置、投影与字幕行 (with the advice the line carries, 3.15.0), the spirit and its reading (3.11.0, a
    /// snapshot that follows current energy) and whether the body is recovering (3.13.0). 其余字段原样 (`figureAge` with its cause
    /// included: the age is set once each morning and nothing in the day's expansion moves it)。
    func replacing(
        weather: Weather?, posture: Posture, position: Double, projectedPosition: Double?, subtitle: String, advice: DayAdvice?,
        spirit: Spirit, spiritReading: SpiritReading?, recovering: Bool
    ) -> SceneParameters {
        SceneParameters(
            slopeTier: slopeTier,
            position: position,
            projectedPosition: projectedPosition,
            weather: weather,
            body: body,
            spirit: spirit,
            posture: posture,
            keyframePhase: keyframePhase,
            sketch: sketch,
            figureOpacity: figureOpacity,
            subtitle: subtitle,
            ageLine: ageLine,
            sceneVersion: sceneVersion,
            spiritReading: spiritReading,
            figureAge: figureAge,
            figureAgeCause: figureAgeCause,
            lastFigureAge: lastFigureAge,
            recovering: recovering,
            advice: advice,
            readout: readout
        )
    }
}
