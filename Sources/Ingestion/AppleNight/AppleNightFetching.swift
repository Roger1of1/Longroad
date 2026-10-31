import Foundation
import HealthKitSource
import VitalsCore

/// 读 Apple Watch 的夜（阶段 7 车道 I Task 32）。名字避开回放实验室的读数类型 `AppleNightReading`（两个模块同时导入时会歧义）。生产实现是 `HealthKitSource.appleNights`（调用前组合根已刷新来源缓存）；测试用替身。
public protocol AppleNightFetching: Sendable {
    /// `[from, to)` 内入睡、且在 `now` 之前已经醒来的 Apple 夜，按入睡时刻升序。读不到（未授权、锁屏）照抛。
    func appleNights(from: Date, to: Date, now: Date) async throws -> [AppleNightRecord]
    /// The same nights with what the read covered (29 October 2026; `HealthKitSource.appleNightRead`): the reader deletes
    /// the stored nights the coverage shows gone from Apple Health (`AppleNightlyReader`).
    func appleNightRead(from: Date, to: Date, now: Date) async throws -> AppleNightRead
}

public extension AppleNightFetching {
    /// A double that only lists nights vouches for no absence: nothing is deleted.
    func appleNightRead(from: Date, to: Date, now: Date) async throws -> AppleNightRead {
        AppleNightRead(nights: try await appleNights(from: from, to: to, now: now), coverage: nil)
    }
}

extension HealthKitSource: AppleNightFetching {}
