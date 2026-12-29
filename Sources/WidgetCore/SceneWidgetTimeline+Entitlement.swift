import Foundation

extension SceneWidgetTimeline {

    /// 锁定时的整条时间线（阶段 5 B 线 R-P5-B6）：一条锁定条目，不自己再要（主 app 放行时显式 reload）。
    public static func locked(at date: Date) -> SceneWidgetTimeline {
        SceneWidgetTimeline(entries: [.locked(at: date)], policy: .never)
    }

    /// 按权益截断：试用在这条时间线的跨度之内结束（有条目在结束时刻或之后，或约定的再要时刻在它之后）→ 结束之前的条目保留、结束那一刻
    /// 换成锁定条目、不自己再要。试用结束在跨度之外时原样：时间线到头再要一次时加载器会重新判定。A timeline that asks for no next one (a
    /// picture that has expired waits for the app) has no end of its own: it always gets the locked entry at the trial's end (28 December
    /// 2026, D-UI-34), or it would go on saying "Open Longroad" there.
    public func capped(by access: EntitlementAccess?) -> SceneWidgetTimeline {
        guard case .trial(let endsAt) = access else { return self }
        let endsWithin: Bool
        switch policy {
        case .after(let date): endsWithin = date >= endsAt
        case .never: endsWithin = true
        case .atEnd: endsWithin = false
        }
        guard endsWithin || entries.contains(where: { $0.date >= endsAt }) else { return self }
        return SceneWidgetTimeline(
            entries: entries.filter { $0.date < endsAt } + [.locked(at: endsAt)], policy: .never, freshPicture: freshPicture,
            morningEnds: morningEnds, bedtime: bedtime, settledAt: settledAt
        )
    }
}
