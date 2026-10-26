import Foundation
import SceneEngine

/// 天气读数（首页第二条与天气详情页；调研地图 map-ports-coverage 第 4.2、5.2 节，D-UI-10 第 6 条）。纯函数：只读快照里的当日时刻表。
///
/// - **此刻的天气**与画面同一规则（`SceneTimelineBuilder.parameters(at:snapshot:)`）；天空空白（没有睡眠记录、没有预报）→「还没有」，
///   页边画 `pending` 而不是太阳。
/// - **标题**（D-UI-10 第 6 条）：「Clear / Cloudy / Rain until <时刻>」——下一次**换天气**的时刻；之后不再换（时刻表到习惯入睡就停，
///   之后天空不变）→「<天气> for the rest of the day」。
/// - **值**：离下一次换天气还有多久；没有下一次为 nil。
/// - **接下来两段**（详情页「Then cloudy 2:10 PM」「Rain again 7:50 PM」）与**色条**（今天剩下的时段，按天气分段，裁到 [此刻, 终点]）：
///   终点 = 预报的右端（`ScenePort.todayDetail().forecastEnd`，习惯入睡），没有时按 `stripHours`（首页色条 8 小时）。
/// - 不出置信、不做「6 点后不那么准」（D-UI-10 第 5 条）。记分卡的结论句由模型按 `ForecastScorecardCopy` 渲染（第 10 条），不在这里。
public struct WeatherReadout: Sendable, Equatable {

    /// 一段天气：[start, end)；end 为 nil = 到今天结束都不再换。
    public struct Span: Sendable, Equatable {
        public let weather: Weather
        public let start: Date
        public let end: Date?

        public init(weather: Weather, start: Date, end: Date?) {
            self.weather = weather
            self.start = start
            self.end = end
        }
    }

    /// 标题的两种说法（D-UI-10 第 6 条）。
    public enum Title: Sendable, Equatable {
        /// 「<天气> until <时刻>」。
        case until(Weather, Date)
        /// 「<天气> for the rest of the day」。
        case restOfDay(Weather)
    }

    public enum State: Sendable, Equatable {
        case forecast(WeatherReadout)
        /// 天空空白：没有预报（还没有睡眠记录，或首跑）。
        case waiting
    }

    /// 首页色条缺省的时长（小时；样稿 8 小时）。
    public static let defaultStripHours: Double = 8

    /// 此刻的天气。
    public let current: Weather
    public let title: Title
    /// 离下一次换天气还有多久（秒）；不再换为 nil。
    public let remaining: TimeInterval?
    /// 此刻之后的两次换天气（详情页的两行事实）。
    public let next: [Span]
    /// 色条：从此刻到终点的分段。
    public let strip: [Span]
    /// 色条的右端。
    public let stripEnd: Date
    /// 预报算出的时刻（快照写入时刻；时刻表每次刷新重算）。
    public let forecastAt: Date

    public init(current: Weather, title: Title, remaining: TimeInterval?, next: [Span], strip: [Span], stripEnd: Date, forecastAt: Date) {
        self.current = current
        self.title = title
        self.remaining = remaining
        self.next = next
        self.strip = strip
        self.stripEnd = stripEnd
        self.forecastAt = forecastAt
    }

    /// `snapshot` = 画面此刻画的那张（锁定时调用方传 nil）；`forecastEnd` = 预报的右端；没有时色条到 `now + stripHours`，
    /// 有时取两者里早的（首页色条）——详情页「Rest of today」传 `stripHours: .infinity` 让色条到预报右端。
    public static func make(
        snapshot: SceneSnapshot?, at now: Date, forecastEnd: Date? = nil, stripHours: Double = defaultStripHours
    ) -> State {
        guard let snapshot, !snapshot.base.sketch.contains(.emptySky),
              let current = SceneTimelineBuilder.parameters(at: now, snapshot: snapshot).weather else {
            return .waiting
        }
        let changes = changes(after: now, from: current, timeline: snapshot.weatherTimeline)
        let spans = spans(current: current, from: now, changes: changes)
        let title: Title = changes.first.map { .until(current, $0.at) } ?? .restOfDay(current)
        let horizon = stripHours.isFinite ? now.addingTimeInterval(max(0, stripHours) * 3_600) : nil
        let stripEnd = [horizon, forecastEnd.flatMap { $0 > now ? $0 : nil }].compactMap { $0 }.min()
            ?? now.addingTimeInterval(defaultStripHours * 3_600)
        return .forecast(WeatherReadout(
            current: current,
            title: title,
            remaining: changes.first.map { $0.at.timeIntervalSince(now) },
            next: Array(spans.dropFirst().prefix(2)),
            strip: clip(spans, to: now...stripEnd),
            stripEnd: stripEnd,
            forecastAt: snapshot.generatedAt
        ))
    }

    /// 此刻之后真正换了天气的转换点（按时刻升序；同一时刻并列取时刻表里先出现的那条，与画面 `SceneTimelineBuilder` 的取法一致；
    /// 与前一段天气相同的转换不算）。
    static func changes(after now: Date, from current: Weather, timeline: [WeatherTransition]) -> [WeatherTransition] {
        let later = timeline.enumerated()
            .filter { $0.element.at > now }
            .sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }
            .map(\.element)
        var result: [WeatherTransition] = []
        var last = current
        var previousAt: Date?
        for transition in later where transition.at != previousAt {
            previousAt = transition.at
            if transition.weather != last {
                result.append(transition)
                last = transition.weather
            }
        }
        return result
    }

    /// 此刻起的分段：当前天气到第一次转换，之后每次转换一段，最后一段不封口。
    static func spans(current: Weather, from now: Date, changes: [WeatherTransition]) -> [Span] {
        var spans: [Span] = []
        var start = now
        var weather = current
        for change in changes {
            spans.append(Span(weather: weather, start: start, end: change.at))
            start = change.at
            weather = change.weather
        }
        spans.append(Span(weather: weather, start: start, end: nil))
        return spans
    }

    /// 分段裁到窗口里（全在窗外的去掉，不封口的段封到窗口右端）。
    static func clip(_ spans: [Span], to window: ClosedRange<Date>) -> [Span] {
        spans.compactMap { span in
            let start = max(span.start, window.lowerBound)
            let end = min(span.end ?? window.upperBound, window.upperBound)
            return start < end ? Span(weather: span.weather, start: start, end: end) : nil
        }
    }
}
