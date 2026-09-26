import Foundation

/// 一段生殖健康状态区间（阶段 7 Task 12，计划第 4.7 节；类型原定由 Task 4 建，随 R-P7-G1 推迟到本任务只建值类型）。
///
/// 来源是 HealthKit 的 `contraceptive`、`pregnancy`、`lactation` 三类（健康 app 的「周期跟踪 → 因素」手动记录；阶段 7 Task 34 接上，
/// 裁定 R-P7-I4，撤回 R-P7-G1 的推迟）：`HealthKitSource.reproductiveStatus(from:to:)`，只对女性档案申请、请求过才读（`App/ReproductiveStatusWiring`）。
/// 引擎把「读不到」与「读到了、没有区间」分开（`ModelEngine.ReproductiveStatusCoverage`），读不到时按 Q2「不同意」分支只按周期规律性门控（裁定 R-P7-M3）。
///
/// 隐私（计划 Task 4 规则原文）：只在本机、每次运行实时读、不落库、不进导出与诊断；引擎快照里的周期模型会带上它（引擎状态行不导出）。
/// 日期是区间端点的时刻（HealthKit 样本的 `startDate` / `endDate`），`end == nil` 表示进行中。
public struct ReproductiveStatusInterval: Sendable, Equatable, Hashable, Codable {
    public enum Kind: String, Sendable, Codable, CaseIterable {
        case contraceptionOral
        case contraceptionPatch
        case contraceptionRing
        case contraceptionImplant
        case contraceptionInjection
        case contraceptionIntrauterine
        case contraceptionUnspecified
        case pregnancy
        case lactation
    }

    public let kind: Kind
    public let start: Date
    /// nil = 进行中（开区间）。
    public let end: Date?

    public init(kind: Kind, start: Date, end: Date?) {
        self.kind = kind
        self.start = start
        self.end = end
    }

    /// 时刻 `date` 落在区间里：start ≤ date，且没有结束或 date < end（半开区间）。
    public func contains(_ date: Date) -> Bool {
        date >= start && end.map { date < $0 } ?? true
    }
}
