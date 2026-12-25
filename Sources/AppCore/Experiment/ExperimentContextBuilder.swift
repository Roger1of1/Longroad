import Experiment
import FocusSession
import Foundation
import ModelEngine
import VitalsCore

/// 会话开始时组装 `ExperimentContext`（阶段 4 Task 8；规格 9.2）：纯函数，读设置、今晨引擎输出与生命周期给的因子模式。
///
/// - 开关：`preferences.experimentEnabled`。
/// - 急性候选：会话所属的引擎行（会话开始所在的真实周期或占位行，收口 M1、R4-C-3）最新引擎输出的 `acuteIsYellow`（规格 9.2「急性层 R2
///   未激活」）；没有输出（含占位行：那一夜没戴 WHOOP，无信息）按未激活。
/// - 用户覆盖：`preferences.rhythmOverrides[tier]`（nil 档按 Steady，与 `Rhythm.standard(for:)` 同规则）。
/// - 表节奏：个人默认 `PersonalRhythm.personalDefault(tier:modes:)`（阶段 4 Task 10：规格表 + 已定案因子换成赢家，不含用户覆盖）——
///   跳过随机化的会话（急性候选日、实验关闭）整场用它，回表的因子取它的表值；没有定案的因子时就是 `Rhythm.standard(for: tier)`。
/// - 当日标签：同一份输出的 `labels`（只作审计，合格判定在分析时用最新标签）；没有输出为空。
/// - 时区偏移：app 日历的时区在会话开始时刻的 UTC 偏移（写进单元，分析按它归日、归周）；nil = 不记。
/// - 走动段的一键自评提示：`preferences.selfRatingEnabled`（阶段 7 Task 8；关掉时提示决定的 π 记 0，裁定 R-P7-B2）。
/// - `firstReadingMinutes`: what the focus button said when it was pressed; nil where the session was begun without it.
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
        isRestDay: Bool?,
        timezoneOffset: TimeInterval? = nil,
        firstReadingMinutes: Int? = nil
    ) -> ExperimentContext {
        ExperimentContext(
            enabled: preferences.experimentEnabled,
            seed: seed,
            kind: kind,
            statusTier: tier,
            acuteCandidateActive: latestOutput?.acuteIsYellow ?? false,
            userOverride: preferences.rhythmOverrides[tier],
            explicitRhythm: explicitRhythm,
            tableRhythm: PersonalRhythm.personalDefault(tier: tier, modes: factorModes),
            factorModes: factorModes,
            cycleID: cycleID,
            dayLabels: latestOutput?.labels ?? [],
            isRestDay: isRestDay,
            timezoneOffset: timezoneOffset,
            segmentPromptsEnabled: preferences.selfRatingEnabled,
            firstReadingMinutes: firstReadingMinutes
        )
    }
}
