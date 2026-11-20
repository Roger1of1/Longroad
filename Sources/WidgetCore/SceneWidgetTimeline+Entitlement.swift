import Foundation

extension SceneWidgetTimeline {

    /// 锁定时的整条时间线（阶段 5 B 线 R-P5-B6）：一条锁定条目，不自己再要（主 app 放行时显式 reload）。
    public static func locked(at date: Date) -> SceneWidgetTimeline {
        SceneWidgetTimeline(entries: [.locked(at: date)], policy: .never)
    }

    /// 按权益截断：a plan that does not renew ends within this timeline's span（有条目在结束时刻或之后，或约定的再要时刻在它之后）→
    /// 结束之前的条目保留、结束那一刻换成锁定条目、不自己再要。Ending outside the span: unchanged; the loader judges again when the
    /// timeline runs out.
    public func capped(by access: EntitlementAccess?) -> SceneWidgetTimeline {
        guard case .until(let endsAt) = access else { return self }
        let endsWithin: Bool
        switch policy {
        case .after(let date): endsWithin = date >= endsAt
        case .atEnd, .never: endsWithin = false
        }
        guard endsWithin || entries.contains(where: { $0.date >= endsAt }) else { return self }
        return SceneWidgetTimeline(
            entries: entries.filter { $0.date < endsAt } + [.locked(at: endsAt)], policy: .never, freshPicture: freshPicture
        )
    }
}
