import Foundation
import Insights
import VitalsCore

/// 「我的感觉」（2026-10-08 接上入口）：一键感觉打卡（裁定 R-P7-40，`FeelCheckInService`）与一键「身体不适」（裁定 R-P7-25，
/// `UserStateTagService`）。两个服务的后端早就写好、组合根一直没建——这一页是它们的第一个入口（场景屏底部「我的感觉」）。
/// 锁定时不提供入口（与底部其它入口一同隐藏）。
@MainActor
public protocol CheckInPort: AnyObject {
    /// 记一次「现在感觉怎样」（1–5，精力可选 1–5）。没记下照抛（入口要让本人知道）。`exposure`: what Home's picture showed when the
    /// check-in opened (`SceneScreenModel.checkInExposure(at:)`), stored with the check-in (LP6 protocol section 3); nil = not known.
    func recordFeelCheckIn(feel: Int, energy: Int?, exposure: CheckInExposure?) async throws
    /// 今天（此刻的当地日）最后一条打卡；没有或读不到为 nil。
    func latestCheckInToday() async -> FeelCheckIn?
    /// 本人标的、此刻还在进行的那段「身体不适」（没填结束日、还没过 14 天的上限）；没有为 nil。
    func activeUnwellTag() async -> UserStateTag?
    /// The mark as it stands now, for the pages behind Home (`UnwellMark`): on, over since yesterday or today, or off. The person's own marks
    /// only, never a sick day in an imported journal.
    func unwellMark() async -> UnwellMark
    /// 从今天起标「身体不适」（进行中）。没记下照抛。
    func beginUnwell() async throws
    /// "I feel better": the mark ends on the day before, since a night counts by the day it begins on; set and taken back on the same day, it
    /// is removed (`UnwellMark.lastDay(of:betterOn:calendar:)`). 没记下照抛。
    func endUnwell(id: String) async throws
    /// 删掉这段（标错了）。没记下照抛。
    func removeUnwell(id: String) async throws
}
