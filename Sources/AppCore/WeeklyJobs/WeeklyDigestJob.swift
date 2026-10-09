import Foundation
import os

/// 周报 v2 的周任务（阶段 7 Task 24，裁定 R-P7-30）：`WeeklyJobRunner` 在每个 ISO 周（周一起）第一次结算成功后调它，组装**上一周**的周报
///（`InsightsService.assembleWeeklyDigest`）——上一周的周日 20:00 就是那条周报推送的时刻，周报与推送同一个周序号，推送此刻已确认送达
///（触发中枢先跑检测器通知、后跑周任务）；注册在实验周分析之后，上一周的实验结论也已算好。周报不推送（推送仍是规格 7.4 那一条），
/// 只在详情层读（`InsightsService.weeklyDigest(weekIndex:)`）。
///
/// 数据产品的服务随档案整代重建，本作业只建一次（运行器在组合根里建一次），所以经 `insights` 取此刻这一代的服务；还没有（档案不全、
/// 引擎没建）→ 抛错，运行器不记本周、下次结算补跑。幂等：同一周重跑，内容相同就不再落事件。
public struct WeeklyDigestJob: WeeklyJob {
    public static let jobID = "weeklyDigest"

    public var id: String { Self.jobID }
    public var everyWeeks: Int { 1 }

    private let insights: @Sendable () async -> InsightsService?
    private let calendar: Calendar
    private static let logger = Logger(subsystem: "com.longroad.app", category: "insights")

    /// 此刻还没有数据产品的服务。
    public struct ServiceUnavailable: Error, Equatable {
        public init() {}
    }

    /// - `insights`：此刻这一代的数据产品服务。
    /// - `calendar`：与运行器同一个日历（周一换周）；组合根传 app 的日历。
    public init(insights: @escaping @Sendable () async -> InsightsService?, calendar: Calendar) {
        self.insights = insights
        self.calendar = calendar
    }

    public func run(weekIndex: Int) async throws {
        guard let service = await insights() else { throw ServiceUnavailable() }
        let digest = try await service.assembleWeeklyDigest(weekIndex: weekIndex - 1, calendar: calendar)
        Self.logger.info("周报第 \(digest.weekIndex, privacy: .public) 周：\(digest.sentences.count, privacy: .public) 句")
    }
}
