import Foundation
import HealthKitSource
import VitalsCore

/// `DaytimeActivityReading` 的生产实现（阶段 7 Task 7）：Apple 锻炼经 `HealthKitSource.appleWorkouts`（只收 Apple Watch 来源、带元数据），
/// 窗内总和经 `HealthKitSource.total`（与日聚合同一查询与来源白名单）。
extension HealthKitSummaryAdapter: DaytimeActivityReading {

    public func appleWorkouts(from: Date, to: Date) async throws -> [WorkoutRecord] {
        try await source.appleWorkouts(from: from, to: to)
    }

    public func countedTotal(_ quantity: CountedActivityQuantity, from: Date, to: Date) async throws -> Double? {
        switch quantity {
        case .steps: try await source.total(.stepCount, from: from, to: to)
        case .pushes: try await source.total(.pushCount, from: from, to: to)
        }
    }
}
