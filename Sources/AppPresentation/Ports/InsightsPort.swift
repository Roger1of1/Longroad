import AppCore
import Foundation
import Insights
import VitalsCore

/// 数据产品的读口（阶段 7 T19–T25 的详情层与导出，`InsightsService`）。详情层的视图按 owner 的安排随 UI 讨论再做（阶段 6 Q2(b)）；
/// 读口先接进组合根（2026-10-08），视图只需要读它。没有档案（引擎没建）时各读口为 nil / 空。
@MainActor
public protocol InsightsPort: AnyObject {
    /// 一个周期此刻有效的报告（同周期多份取最新）；没有为 nil。
    func report(for cycleID: CycleID) async -> DailyReport?
    /// 一段日子里每个周期此刻有效的报告，按日子升序。
    func reports(days: ClosedRange<LocalDay>) async -> [DailyReport]
    /// 一个指标在一段日子里的序列（与 12 个月图同一口径）；没有为 nil。
    func series(_ metric: MetricID, days: ClosedRange<LocalDay>) async -> MetricSeries?
    /// 某一周（`WeekIndex`）的结构化周报（周报 v2）；还没组装为 nil。
    func weeklyDigest(weekIndex: Int) async -> WeeklyDigest?
    /// 某一周的行为关联（「关联，未证实」）；还没算为 nil。
    func behaviorAssociations(weekIndex: Int) async -> BehaviorAssociationRun?
    /// 感觉打卡最新一份一致率报告（裁定 R-P7-40：≥ 60 条后每 4 周一份）；没有为 nil。
    func feelAgreement() async -> FeelAgreementReport?
    /// 给医生 / 教练 / 自己的导出结构（只在内存里，预览用）；读库失败为 nil。
    func wellnessExport(audience: ExportAudience, days: ClosedRange<LocalDay>) async -> WellnessExport?
    /// 加密的导出文件写到临时目录，返回它的位置（交给系统分享面板）。只在本人点导出时调；空口令、读库失败照抛。
    func exportWellness(audience: ExportAudience, days: ClosedRange<LocalDay>, passphrase: String) async throws -> URL
}
