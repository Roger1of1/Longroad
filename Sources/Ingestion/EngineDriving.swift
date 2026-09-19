import Foundation
import ModelEngine
import VitalsCore

/// `EngineRunner` 的可替换外壳：两个方法与 Task 14 落地的 `EngineRunner.replay(rows:profile:seed:)` /
/// `advance(_:rows:at:)` 同签名（R-14-2 之后 `advance` 不再收 `profile`，档案取 `snapshot.profile`）。
///
/// 存在的唯一理由是让 `EngineService` 的测试能注入一个记录调用、不做数值计算的假引擎，
/// 验证「什么时候重放、什么时候推进一天、事件写了哪些天」这些编排规则。生产永远用 `EngineRunnerDriver`。
public protocol EngineDriving: Sendable {
    /// `anchor`：月经锚点（阶段 3 Task 2），进快照；nil 时相位走 dayIndex 占位。
    func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput])
    func advance(_ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int) -> DailyEngineOutput
}

/// 生产外壳：原样转发给 `EngineRunner`，校准预算用生产默认值（`EngineParameters.CUSUM.calibrationSimulations`）。
public struct EngineRunnerDriver: EngineDriving, Equatable {
    public init() {}

    public func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        EngineRunner.replay(rows: rows, profile: profile, seed: seed, anchor: anchor)
    }

    public func advance(_ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int) -> DailyEngineOutput {
        EngineRunner.advance(&snapshot, rows: rows, at: t)
    }
}
