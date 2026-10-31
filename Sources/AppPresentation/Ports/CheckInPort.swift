import Foundation
import Insights
import VitalsCore

/// 「我的感觉」（2026-10-08 接上入口）：一键感觉打卡（裁定 R-P7-40，`FeelCheckInService`）与一键「身体不适」（裁定 R-P7-25，
/// `UserStateTagService`）。两个服务的后端早就写好、组合根一直没建——这一页是它们的第一个入口（场景屏底部「我的感觉」）。
/// 锁定时不提供入口（与底部其它入口一同隐藏）。
@MainActor
public protocol CheckInPort: AnyObject {
    /// 打卡记时段与时区偏移用的时区（`recordFeelCheckIn`、`latestCheckInToday` 同一口径）。弹层 Save 旁的时段小字也用它，不用系统此刻的
    /// `TimeZone.current`——进程活着时换了时区（飞过去、app 挂在后台），两边才不会一个说下午、一个记成上午。
    var timeZone: TimeZone { get }
    /// 记一次「现在感觉怎样」（1–5，精力可选 1–5）。没记下照抛（入口要让本人知道）。`exposure`: what Home's picture showed when the
    /// check-in opened (`SceneScreenModel.checkInExposure(at:)`), stored with the check-in (LP6 protocol section 3); nil = not known.
    func recordFeelCheckIn(feel: Int, energy: Int?, exposure: CheckInExposure?) async throws
    /// 今天（此刻的当地日）最后一条打卡；没有或读不到为 nil。
    func latestCheckInToday() async -> FeelCheckIn?
    /// 本人标的、此刻还在进行的那段「身体不适」（没填结束日、还没过 14 天的上限）；没有为 nil。
    func activeUnwellTag() async -> UserStateTag?
    /// 从今天起标「身体不适」（进行中）。没记下照抛。
    func beginUnwell() async throws
    /// 「好些了」：把这段结束在今天。没记下照抛。
    func endUnwell(id: String) async throws
    /// 删掉这段（标错了）。没记下照抛。
    func removeUnwell(id: String) async throws
}
