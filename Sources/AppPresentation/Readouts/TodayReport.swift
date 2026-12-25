import Foundation
import Insights

/// 「今天的报告」（Field Notebook 首页四条读数与详情页的共同底，D-UI-10；调研地图 map-ports-coverage 第 3 节）。纯函数。
///
/// 报告按**夜锚点日**存（`DailyReport.day` = 周期开始 − 12 h 那天），今早醒来的那一份挂在昨天；首页说的「今天」是**醒来的那天**：
/// `wakeDay`（主睡眠结束的当地日），旧报告没有它时退回 `day + 1`（与打卡挂报告同一口径，风险名单审查第 8 条）。
/// 同一醒来日有几份（同周期的修正已由端口去重，不同周期的极少见）取生成最晚的那份。
///
/// 过了午夜、还没睡的那几个小时里，醒来日是今天的报告还不存在：这时**只在画面还是当前的**（坡面不是虚线：结算新鲜、睡眠记录在）时给
/// 昨天醒来的那份——画面此刻画的就是它（场景服务的新鲜度规则）。醒来之后新周期一进库画面变虚线，昨天的那份就不再给（不拿昨晚之前的
/// 睡眠冒充昨晚的，规格 10.6「绝不用旧值冒充今日值」），直到新的报告落下。都没有 → nil，读数照「还没有」画。
///
/// `Readouts/` 的文件只 import 纯包（例外 E10）：云端另搭探测包编译、跑它们的测试。
public enum TodayReport {

    /// 向端口要报告的日子范围（夜锚点日）：醒来日是今天或昨天的报告，夜锚点日落在前天到今天（正午之后才睡的夜班锚点日即醒来日）。
    public static func lookup(today: LocalDay) -> ClosedRange<LocalDay> {
        today.adding(days: -2)...today
    }

    /// 一份报告的醒来日：`wakeDay`，没有时 `day + 1`。
    public static func wakeDay(of report: DailyReport) -> LocalDay {
        report.wakeDay ?? report.day.adding(days: 1)
    }

    /// 醒来日是 `today` 的报告；没有时，`pictureIsCurrent`（画面的坡面不是虚线）才给醒来日是昨天的。各取 `generatedAt` 最晚的
    ///（同刻取夜锚点日晚的）；都没有为 nil。
    public static func pick(_ reports: [DailyReport], today: LocalDay, pictureIsCurrent: Bool) -> DailyReport? {
        if let report = latest(reports, wakingOn: today) { return report }
        return pictureIsCurrent ? latest(reports, wakingOn: today.adding(days: -1)) : nil
    }

    /// `report` as long as its night is last night: until `until`, the moment the drawn snapshot carries (`SceneSnapshot.lastNightUntil`;
    /// `AppCore.LastNight`, the one rule). What says something of the night itself reads this one: on a morning after a night without the
    /// watch, or before its data is in, the picture is still current and `pick` still hands over the report before it. The slope, how far
    /// it stands from the usual, and body age are read over many nights and keep the picked report. nil `until`: a picture that does not
    /// know the moment (an older snapshot, the example's day), and nothing is taken away.
    public static func ofLastNight(_ report: DailyReport?, until: Date?, at now: Date) -> DailyReport? {
        guard let until, now > until else { return report }
        return nil
    }

    /// 「Last night」那一夜的夜锚点日（坡度详情页 28 夜的图止于它）：今天醒来的那份锚点日是今天（正午之后才睡的夜班）时为今天，否则为昨天
    ///（今天醒来的还没有时 `pick` 给的昨天醒来的那份，锚点日也不晚于昨天）。
    public static func lastNightAnchor(_ reports: [DailyReport], today: LocalDay) -> LocalDay {
        latest(reports, wakingOn: today)?.day == today ? today : today.adding(days: -1)
    }

    static func latest(_ reports: [DailyReport], wakingOn day: LocalDay) -> DailyReport? {
        reports.filter { wakeDay(of: $0) == day }.max { lhs, rhs in
            (lhs.generatedAt, lhs.day) < (rhs.generatedAt, rhs.day)
        }
    }
}
