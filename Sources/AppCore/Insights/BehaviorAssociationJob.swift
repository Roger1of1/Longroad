import Foundation
import os

/// 行为关联的周任务（阶段 7 Task 25，裁定 R-P7-31）：`WeeklyJobRunner` 在每个 ISO 周（周一起）第一次结算成功后调它，算**上一周**的行为关联
///（`InsightsService.assembleBehaviorAssociations`，窗截至上一周的周日）并落 `behaviorAssociations` 事件；注册在周报之前，周报第五句的
/// 「试一试」读同一周这一份。关联不推送，只在详情层（`InsightsService.behaviorAssociations(weekIndex:)`）。
///
/// 与周报的周任务一样经 `insights` 取此刻这一代的服务；还没有 → 抛错，运行器不记本周、下次补跑。幂等：同一周重跑，内容相同就不再落事件。
public struct BehaviorAssociationJob: WeeklyJob {
    public static let jobID = "behaviorAssociations"

    public var id: String { Self.jobID }
    public var everyWeeks: Int { 1 }

    private let insights: @Sendable () async -> InsightsService?
    private let calendar: Calendar
    private static let logger = Logger(subsystem: "com.longroad.app", category: "insights")

    /// - `insights`：此刻这一代的数据产品服务。
    /// - `calendar`：与运行器同一个日历（周一换周）；组合根传 app 的日历。
    public init(insights: @escaping @Sendable () async -> InsightsService?, calendar: Calendar) {
        self.insights = insights
        self.calendar = calendar
    }

    public func run(weekIndex: Int) async throws {
        guard let service = await insights() else { throw WeeklyDigestJob.ServiceUnavailable() }
        let run = try await service.assembleBehaviorAssociations(weekIndex: weekIndex - 1, calendar: calendar)
        Self.logger.info("行为关联第 \(run.weekIndex, privacy: .public) 周：可评估 \(run.evaluatedPairs, privacy: .public) 对，报出 \(run.associations.count, privacy: .public) 条")
    }
}
