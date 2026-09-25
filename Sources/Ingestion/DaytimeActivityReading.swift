import Foundation
import VitalsCore

/// 身体年龄要的锻炼与「锻炼窗内已计的量」（阶段 7 Task 7，裁定 R-P7-33、R-P7-34）：`AgeService` 的日更（非步数当量）与周更（VO2 max 高温剔除）读它。
///
/// 与 `HealthSummarising` 分开：那个协议在结算编排器的文件里（车道 E 的地盘），测试替身遍地都是；这个是 `AgeService` 的可选依赖，缺省没有
///（= 没有锻炼可读：当量 0、不剔除，与 AgeEngine 3.4.0 的输入相同）。生产实现是 `HealthKitSummaryAdapter`。
/// 约定同 `HealthSummarising`：读不到（锁屏、来源缓存未就绪）照抛，「没有」给空数组或 nil；调用方决定读不到时怎么降级。
public protocol DaytimeActivityReading: Sendable {
    /// 与 `[from, to)` 重叠的 Apple Watch 锻炼（带活动类别、METs、气温元数据）。WHOOP 的锻炼没有这些元数据，不在这里（它们不折当量、
    /// 也没有气温可剔除）。
    func appleWorkouts(from: Date, to: Date) async throws -> [WorkoutRecord]

    /// `[from, to)` 内的步数（或推动次数）总和；没有来源或没有样本为 nil。
    func countedTotal(_ quantity: CountedActivityQuantity, from: Date, to: Date) async throws -> Double?
}

/// 锻炼窗内要扣掉的那个量：一般用户是步数，轮椅使用者是推动次数（他们的底数就是推动）。
public enum CountedActivityQuantity: String, Sendable, Codable {
    case steps
    case pushes
}
