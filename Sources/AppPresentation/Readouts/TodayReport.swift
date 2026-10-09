import Foundation
import Insights

/// 「今天的报告」（Field Notebook 首页四条读数与详情页的共同底，D-UI-10；调研地图 map-ports-coverage 第 3 节）。纯函数。
///
/// 报告按**夜锚点日**存（`DailyReport.day` = 周期开始 − 12 h 那天），今早醒来的那一份挂在昨天；首页说的「今天」是**醒来的那天**：
/// `wakeDay`（主睡眠结束的当地日），旧报告没有它时退回 `day + 1`（与打卡挂报告同一口径，风险名单审查第 8 条）。
/// 同一醒来日有几份（同周期的修正已由端口去重，不同周期的极少见）取生成最晚的那份。
///
/// 过了午夜、还没睡的那几个小时里，醒来日是今天的报告还不存在：这时给**昨天醒来的那份**——画面此刻也还画它（结算新鲜，场景服务的
/// 新鲜度规则）。是不是该说「还没有」由画面裁定（坡面虚线、天空空白，见 `SlopeReadout.wait`），不在这里猜钟点；醒来之后新周期一进库，
/// 画面变虚线，读数随之变成「还没有」，直到新的报告落下。两天都没有 → nil，读数照「还没有」画。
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

    /// 醒来日是 `today` 的报告，没有时醒来日是昨天的；各取 `generatedAt` 最晚的（同刻取夜锚点日晚的）；都没有为 nil。
    public static func pick(_ reports: [DailyReport], today: LocalDay) -> DailyReport? {
        latest(reports, wakingOn: today) ?? latest(reports, wakingOn: today.adding(days: -1))
    }

    static func latest(_ reports: [DailyReport], wakingOn day: LocalDay) -> DailyReport? {
        reports.filter { wakeDay(of: $0) == day }.max { lhs, rhs in
            (lhs.generatedAt, lhs.day) < (rhs.generatedAt, rhs.day)
        }
    }
}
