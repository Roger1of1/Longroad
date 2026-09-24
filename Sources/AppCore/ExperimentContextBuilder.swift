import Experiment
import FocusSession
import Foundation
import ModelEngine
import VitalsCore

/// 会话开始时组装 `ExperimentContext`（阶段 4 Task 8；规格 9.2）：纯函数，读设置、今晨引擎输出与生命周期给的因子模式。
///
/// - 开关：`preferences.experimentEnabled`。
/// - 急性候选：今晨引擎输出的 `acuteIsYellow`（规格 9.2「急性层 R2 未激活」）；没有输出按未激活。
/// - 用户覆盖：`preferences.rhythmOverrides[tier]`（nil 档按 Steady，与 `Rhythm.standard(for:)` 同规则）；表节奏 `Rhythm.standard(for: tier)`。
/// - 当日标签：今晨引擎输出的 `labels`（只作审计，合格判定在分析时用最新标签）；没有输出为空。
public enum ExperimentContextBuilder {
    public static func context(
        kind: FocusKind,
        tier: StatusTier?,
        explicitRhythm: Rhythm?,
        preferences: AppPreferences,
        latestOutput: DailyEngineOutput?,
        cycleID: String,
        seed: UInt64,
        factorModes: [ExperimentFactor: FactorMode],
        isRestDay: Bool?
    ) -> ExperimentContext {
        ExperimentContext(
            enabled: preferences.experimentEnabled,
            seed: seed,
            kind: kind,
            statusTier: tier,
            acuteCandidateActive: latestOutput?.acuteIsYellow ?? false,
            userOverride: preferences.rhythmOverrides[tier],
            explicitRhythm: explicitRhythm,
            tableRhythm: Rhythm.standard(for: tier),
            factorModes: factorModes,
            cycleID: cycleID,
            dayLabels: latestOutput?.labels ?? [],
            isRestDay: isRestDay
        )
    }
}
