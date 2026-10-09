import Foundation
import ModelEngine
import VitalsCore

/// `EngineRunner` 的可替换外壳：两个方法与 Task 14 落地的 `EngineRunner.replay(rows:profile:seed:)` /
/// `advance(_:rows:at:)` 同签名（R-14-2 之后 `advance` 不再收 `profile`，档案取 `snapshot.profile`）。
///
/// 存在的唯一理由是让 `EngineService` 的测试能注入一个记录调用、不做数值计算的假引擎，
/// 验证「什么时候重放、什么时候推进一天、事件写了哪些天」这些编排规则。生产永远用 `EngineRunnerDriver`。
///
/// 审查第三步 S1 加了三样（都带默认实现，只实现最初两个方法的假引擎不用改）：
/// - 带 `memo` 的 `replay` / `advance`：AR(1) 校准备忘跨运行持久化（`CalibrationMemoStore`）；默认实现丢掉备忘、转发给无备忘版本。
/// - `replay(… capturingAt:)`：全量重放顺路交出指定下标处的快照（检查点，`EngineCheckpointPolicy`）；默认实现不交任何检查点。
/// - `calibrationSimulations`：这个外壳全量重放时写进快照的校准预算；检查点的预算与它不等就不能拿来续跑。
public protocol EngineDriving: Sendable {
    /// `anchor`：月经锚点（阶段 3 Task 2），进快照；nil 时相位走 dayIndex 占位。
    func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput])
    func advance(_ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int) -> DailyEngineOutput

    /// 同 `replay`，校准经 `memo` 记忆化；另外交出 `indices` 里每个 `0 ≤ i < rows.count − 1` 的下标处理完时的快照。
    /// 快照与逐日输出必须与 `replay(rows:profile:seed:anchor:)` 逐位相同。
    func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?,
        memo: inout CalibrationMemo, capturingAt indices: Set<Int>
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput], checkpoints: [Int: EngineSnapshot])

    /// 同 `advance`，校准经 `memo` 记忆化；结果与不带备忘的逐位相同。
    func advance(_ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int, memo: inout CalibrationMemo) -> DailyEngineOutput

    /// 全量重放写进快照的校准预算（`EngineSnapshot.calibrationSimulations`）。
    var calibrationSimulations: Int { get }

    /// 阶段 7 Task 12：同上，另把月经周期模型写进初始快照（`EngineSnapshot.cycleModel`，锚定相位规则的相位来源）。
    /// 默认实现丢掉 `cycle`、转发给上一个——只认旧锚点的假引擎不用改。
    func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?, cycle: CycleModel?,
        memo: inout CalibrationMemo, capturingAt indices: Set<Int>
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput], checkpoints: [Int: EngineSnapshot])

    /// 这个外壳让引擎用的月经处理（阶段 7 Task 12，`MenstrualTuning`）：`EngineService` 按它的相位规则决定 LUTEAL 怎么打、锚点变化怎么比。
    /// 默认 `.production`。
    var menstrual: MenstrualTuning { get }
}

extension EngineDriving {
    public func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?,
        memo: inout CalibrationMemo, capturingAt indices: Set<Int>
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput], checkpoints: [Int: EngineSnapshot]) {
        let result = replay(rows: rows, profile: profile, seed: seed, anchor: anchor)
        return (snapshot: result.snapshot, outputs: result.outputs, checkpoints: [:])
    }

    public func advance(
        _ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int, memo: inout CalibrationMemo
    ) -> DailyEngineOutput {
        advance(&snapshot, rows: rows, at: t)
    }

    public var calibrationSimulations: Int { EngineParameters.CUSUM.calibrationSimulations }

    public func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?, cycle: CycleModel?,
        memo: inout CalibrationMemo, capturingAt indices: Set<Int>
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput], checkpoints: [Int: EngineSnapshot]) {
        replay(rows: rows, profile: profile, seed: seed, anchor: anchor, memo: &memo, capturingAt: indices)
    }

    public var menstrual: MenstrualTuning { .production }
}

/// 生产外壳：原样转发给 `EngineRunner`。校准预算默认取生产值（`EngineParameters.CUSUM.calibrationSimulations`）；
/// 测试可传小预算让真实引擎的长序列跑得动（`advance` 的预算取快照里的，与这里一致）。
public struct EngineRunnerDriver: EngineDriving, Equatable {
    public let calibrationSimulations: Int
    /// 月经处理（阶段 7 Task 12）：生产取 `.production`；测试可传别的值（例如锚定相位规则的续跑 = 全量测试）。
    public let menstrual: MenstrualTuning

    public init(
        calibrationSimulations: Int = EngineParameters.CUSUM.calibrationSimulations, menstrual: MenstrualTuning = .production
    ) {
        self.calibrationSimulations = calibrationSimulations
        self.menstrual = menstrual
    }

    public func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        EngineRunner.replay(
            rows: rows, profile: profile, seed: seed, calibrationSimulations: calibrationSimulations, anchor: anchor,
            menstrual: menstrual
        )
    }

    public func advance(_ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int) -> DailyEngineOutput {
        EngineRunner.advance(&snapshot, rows: rows, at: t, menstrual: menstrual)
    }

    /// 有要记的检查点时把重放断在最早的那个下标 k：`EngineRunner.replay(rows[0...k])` 得到第 k 天的快照（`advance` 只读
    /// `rows[0...t]`，前缀重放与整段重放的前 k+1 天逐位相同），之后逐日 `advance` 到末行，经过要记的下标时拷一份。
    /// 断点之后每天是一次单日推进（运行内缓存 `EngineRunContext` 每天现建），与整段重放逐位相同（`EngineRunner.advance` 的契约）。
    public func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?,
        memo: inout CalibrationMemo, capturingAt indices: Set<Int>
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput], checkpoints: [Int: EngineSnapshot]) {
        replay(rows: rows, profile: profile, seed: seed, anchor: anchor, cycle: nil, memo: &memo, capturingAt: indices)
    }

    public func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?, cycle: CycleModel?,
        memo: inout CalibrationMemo, capturingAt indices: Set<Int>
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput], checkpoints: [Int: EngineSnapshot]) {
        let wanted = indices.filter { $0 >= 0 && $0 < rows.count - 1 }
        guard let first = wanted.min() else {
            let result = EngineRunner.replay(
                rows: rows, profile: profile, seed: seed, calibrationSimulations: calibrationSimulations, anchor: anchor,
                cycle: cycle, memo: &memo, menstrual: menstrual
            )
            return (snapshot: result.snapshot, outputs: result.outputs, checkpoints: [:])
        }
        let head = EngineRunner.replay(
            rows: Array(rows[...first]), profile: profile, seed: seed, calibrationSimulations: calibrationSimulations,
            anchor: anchor, cycle: cycle, memo: &memo, menstrual: menstrual
        )
        var snapshot = head.snapshot
        var outputs = head.outputs
        outputs.reserveCapacity(rows.count)
        var checkpoints = [first: snapshot]
        for t in (first + 1)..<rows.count {
            outputs.append(EngineRunner.advance(&snapshot, rows: rows, at: t, memo: &memo, menstrual: menstrual))
            if wanted.contains(t) { checkpoints[t] = snapshot }
        }
        return (snapshot: snapshot, outputs: outputs, checkpoints: checkpoints)
    }

    public func advance(
        _ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int, memo: inout CalibrationMemo
    ) -> DailyEngineOutput {
        EngineRunner.advance(&snapshot, rows: rows, at: t, memo: &memo, menstrual: menstrual)
    }
}
