import Foundation
import VitalsCore

/// The person's own mark "not feeling well" as it stands now, for the pages (`DayCall`, `YouPage`). Pure.
///
/// The look the pages stand under is this morning's and comes from the night before it, and a night is counted by the day it begins on
/// (`UserStateTag.covers`): a mark set today shows in the look tomorrow, and is still in it on the morning the person says they feel better.
/// So the pages ask for the mark itself. A sick day in an imported journal is none of these: it reaches them through the look alone.
public enum UnwellMark: Sendable, Hashable {
    /// Set, and not taken back.
    case on
    /// The person said they feel better: its last day is yesterday (`lastDay(of:betterOn:calendar:)`), or today where an earlier build
    /// ended it.
    case over
    /// Never set, taken back, over for longer, or run out by itself after its fourteen days.
    case off

    /// `tags`: the person's marks, in any order.
    public static func make(_ tags: [UserStateTag], at now: Date, calendar: Calendar) -> UnwellMark {
        if current(tags, at: now, calendar: calendar) != nil { return .on }
        let yesterday: Date = dayBefore(now, calendar)
        return own(tags).contains { tag in tag.lastDay.map { day in day >= yesterday } ?? false } ? .over : .off
    }

    /// The mark that is on.
    public static func current(_ tags: [UserStateTag], at now: Date, calendar: Calendar) -> UserStateTag? {
        let today: Date = calendar.startOfDay(for: now)
        return own(tags).last { tag in tag.lastDay == nil && tag.covers(today, today: today, calendar: calendar) }
    }

    /// The last day of a mark whose person says now that they feel better: the day before, or tonight, which begins today, would still be a
    /// night of somebody unwell, and tomorrow's look with it. Nil for a mark set today: no night of it is left, so it is removed.
    public static func lastDay(of tag: UserStateTag, betterOn now: Date, calendar: Calendar) -> Date? {
        let yesterday: Date = dayBefore(now, calendar)
        // By the calendar's day, not the instant: the mark may have been set in another time zone.
        return calendar.compare(yesterday, to: tag.firstDay, toGranularity: .day) == .orderedAscending ? nil : yesterday
    }

    private static func own(_ tags: [UserStateTag]) -> [UserStateTag] {
        tags.filter { tag in tag.kind == .feelingUnwell && tag.source == .userTag }
    }

    private static func dayBefore(_ now: Date, _ calendar: Calendar) -> Date {
        let today: Date = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: -1, to: today) ?? today
    }
}
