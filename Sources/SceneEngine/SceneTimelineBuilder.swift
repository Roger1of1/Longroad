import Foundation

/// 时间线展开（规格 10.6「刷新」：结算时放入当天所有天气转换时刻与 20:00 晚间条目；会话开始时放入整段会话的读 / 走交替条目；
/// 年龄行的 3 秒收回条目——这些不消耗 reload 预算）。纯值展开，widget 进程可调用。
///
/// 条目时刻 = {from} ∪ 天气转换 ∪ 姿态区间端点 ∪ eveningEntryAt ∪ ageLineUntil，裁到 [from, until]，升序；
/// 每条的参数由 `base` 替换 weather / posture / position（+Δu）得到，`showsAgeLine` 只在 [from, ageLineUntil) 内为真。
/// 相邻两条参数与标志都相同的后一条去掉（WidgetKit 重画同一张画没有意义），总数封顶 `SceneConstants.Scene.Timeline.maxEntries`。
public enum SceneTimelineBuilder {

    public static func entries(snapshot: SceneSnapshot, from: Date, until: Date) -> [SceneTimelineEntry] {
        guard until >= from else { return [] }
        let times = candidateTimes(snapshot: snapshot, from: from, until: until)
        var entries: [SceneTimelineEntry] = []
        entries.reserveCapacity(times.count)
        for time in times {
            let entry = SceneTimelineEntry(
                date: time,
                parameters: parameters(at: time, snapshot: snapshot),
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

    /// 时刻 `t` 的画面：基参数替换天气、姿态、位置（会话走动段的 Δu 累积）。
    public static func parameters(at time: Date, snapshot: SceneSnapshot) -> SceneParameters {
        let base = snapshot.base
        let intervals = snapshot.postureTimeline.sorted { $0.start < $1.start }
        let position = position(at: time, base: base, intervals: intervals)
        return base.replacing(
            weather: weather(at: time, base: base, transitions: snapshot.weatherTimeline),
            posture: intervals.first { $0.start <= time && time < $0.end }?.posture ?? base.posture,
            position: position,
            projectedPosition: SceneComposer.visibleProjection(base.projectedPosition, position: position)
        )
    }

    // MARK: - 各字段的替换规则

    /// 天空空白（睡眠记录缺失 / 无天气）时时刻表不生效；否则取最后一个 `at ≤ t` 的转换，都在 t 之后则沿用基参数。
    static func weather(at time: Date, base: SceneParameters, transitions: [WeatherTransition]) -> Weather? {
        guard !base.sketch.contains(.emptySky) else { return base.weather }
        let applicable = transitions.filter { $0.at <= time }
        guard let latest = applicable.max(by: { $0.at < $1.at }) else { return base.weather }
        return latest.weather
    }

    /// u(t) = base.u + Σ已结束段 Δu + 进行中段 Δu × 已过比例，钳 [0, 1]。
    /// 裁定：小人线稿（`figureSketch`，位置停在起点）时不累积——Δu 是节奏表的预期步数，不是测到的，不能让线稿小人凭预期前移。
    static func position(at time: Date, base: SceneParameters, intervals: [PostureInterval]) -> Double {
        guard !base.sketch.contains(.figureSketch) else { return base.position }
        var position = base.position
        for interval in intervals where interval.positionDelta.isFinite {
            if interval.end <= time {
                position += interval.positionDelta
            } else if interval.start <= time {
                let length = interval.end.timeIntervalSince(interval.start)
                guard length > 0 else { continue }
                position += interval.positionDelta * (time.timeIntervalSince(interval.start) / length)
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
        if let evening = snapshot.eveningEntryAt {
            times.insert(evening)
        }
        if let ageLineUntil = snapshot.ageLineUntil {
            times.insert(ageLineUntil)
        }
        return times.filter { $0 >= from && $0 <= until }.sorted()
    }
}

extension SceneParameters {

    /// 时间线展开用：只换天气、姿态、位置与投影，其余字段原样。
    func replacing(weather: Weather?, posture: Posture, position: Double, projectedPosition: Double?) -> SceneParameters {
        SceneParameters(
            slopeTier: slopeTier,
            slopeDegrees: slopeDegrees,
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
            sceneVersion: sceneVersion
        )
    }
}
