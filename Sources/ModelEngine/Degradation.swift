import Foundation

/// 静默降级记录（阶段 1 承接清单结构性隐患 1；Task 17 写成 `"degraded"` 事件）。
/// `key` 是机器可过滤的稳定字符串，`reason` 是给事件日志的人读说明。键的命名（Task 16 / 17 按此过滤）：
/// - `<FeatureKey.rawValue>.missing`：**打分夜**里夜间五键（`EngineParameters.Runner.missingDegradationKeys`）之一当夜没有
///   可用观测（含 EXOGENOUS / TRANSIENT_IMMUNE 置 nil）。白天字段、vo2Max、睡眠结构特征的缺失是数据，不记。
/// - `night.unscored`：本行未打分或是缺失周期的占位行，一条代替逐键 `.missing`。
/// - `<FeatureKey.rawValue>.layoutMismatch`：快照里该特征的状态缺失或维度与 `FeatureModelSpecs.spec` 不符，本日跳过、状态不动。
/// - `<FeatureKey.rawValue>.nonFinite`：`DLMStep` 或更新后状态出现非有限值，状态回退到步前、本日无输出（R-2-2）。
/// - `<FeatureKey.rawValue>.notPositiveDefinite`：一步有限但更新后的协方差不正定，同样回退到步前、本日无输出（规格 12，ModelEngine 2.9.0）。
/// - `<FeatureKey.rawValue>.restored`：连续 3 天一步被拒（上两条），状态回退到至少一周前的一份健康状态、中间的天按缺失推进
///   （规格 12「回退到上一周快照」，2.9.0；`FeatureStateGuard`）。
/// - `<FeatureKey.rawValue>.reinitialized`：同上但没有至少一周前的健康状态，DLM 重新初始化为先验，此后 56 天「校准中」
///   （`DailyEngineOutput.recalibratingFeatures`，长期层不评估它；规格 12，2.9.0）。
/// - `<FeatureKey.rawValue>.longTermTrend.<layoutMismatch | nonFinite | notPositiveDefinite | restored | reinitialized>`：同上五条，
///   但对象是长期层专用趋势滤波器（裁定 R-F2，ModelEngine 2.11.0，`LongTermTrendFilter`）；只影响长期层，日常输出不受牵连。
/// - `regressors.missing`：协变量的历史统计量未建立（冷启动前约 14 夜，R-5-2），HRV/RHR 当夜不入滤波（R-6-1）。2.11.0 以前
///   「已建立但 z(strain_{t−1}) / z(TST_t) / bedtimeShift_t 任一缺失」也记这条且同样不入滤波（缺陷 9）。
/// - `regressors.marginalized`（阶段 7 Task 14，裁定 R-P7-23）：统计量已建立、当夜缺了至少一列，缺列按经验均值与方差做高斯边缘化，
///   HRV/RHR 照常入滤波（一步预测方差加大）。只说协变量的状态：占位行与未打分夜照记，那几夜本来就没有观测入滤波。
/// - `baseline.insufficient`：滞后稳健基线不可用（t−21 < 0 或有效夜 <10）。
/// - `engine.dayIndexGap`：`advance` 的 t ≠ lastDayIndex + 1（调用方违约，照常处理）。
/// - `engine.reset.detectors` / `engine.reset.coldStart`：连续缺失触发的重置（规格 5.7），只在跨过阈值的那一天记一次
///   （15 天、61 天）；此后重置每天照做（幂等）但不再记。
/// - `engine.hardwareChange`：本行是用户登记的 WHOOP 硬件更换后的第一行（`FeatureRow.hardwareChanged`，阶段 4 Task 4），
///   当天第 0 步已放宽五个 WHOOP 生理特征的水平过程噪声、重置急性检测器与 SWC 带（规格 5.7）。每个更换行记一次。
/// - `menstrual.anchorStale`（阶段 7 Task 12，锚定相位规则、女性且档案有经期记录）：最近一次经期开始距当夜超过 60 天，相位未知
///   （不打 LUTEAL、回归 Fourier 不贡献）——多半是停了登记。
/// - `menstrual.gatedByStatus`（同上）：当夜落在生殖健康门控里（激素避孕、不规律的宫内节育器、妊娠、哺乳、产后，R-P7-18），不建周期；
///   reason **不写**门控种类（事件表随导出走，R-P7-I4）。读不到区间（`ReproductiveStatusCoverage.unavailable`）时这条不会出现。
/// - `cusum.secondaryGateUnassessable`：确认层确认成立，但当夜与前 2 夜呼吸率、皮温都没有基线 z（无基线或缺观测），
///   次要通道门无从打开、当夜不报红（ModelEngine 2.2.0；门被「证据不足」挡下只进 `DailyEngineOutput.cusumGateWithheld`，不记降级）。
public struct Degradation: Sendable, Equatable, Codable {
    public let key: String
    public let reason: String

    public init(key: String, reason: String) {
        self.key = key
        self.reason = reason
    }
}

extension Degradation {
    static func missing(_ key: FeatureKey) -> Degradation {
        Degradation(key: "\(key.rawValue).missing", reason: "特征 \(key.rawValue) 当夜无可用观测，DLM 按缺失推进")
    }

    static func layoutMismatch(_ key: FeatureKey) -> Degradation {
        Degradation(key: "\(key.rawValue).layoutMismatch", reason: "快照里 \(key.rawValue) 的状态缺失或维度与规格不符，本日跳过")
    }

    static func nonFinite(_ key: FeatureKey) -> Degradation {
        Degradation(key: "\(key.rawValue).nonFinite", reason: "特征 \(key.rawValue) 的滤波结果含非有限值，状态回退到步前（R-2-2）")
    }

    static func notPositiveDefinite(_ key: FeatureKey) -> Degradation {
        Degradation(
            key: "\(key.rawValue).notPositiveDefinite",
            reason: "特征 \(key.rawValue) 的滤波结果协方差非正定，状态回退到步前（规格 12，与 R-2-2 同一处理）"
        )
    }

    static func restoredFromCheckpoint(_ key: FeatureKey, checkpointDay: Int, skippedDays: Int) -> Degradation {
        Degradation(
            key: "\(key.rawValue).restored",
            reason: "特征 \(key.rawValue) 连续 \(EngineParameters.StateGuard.corruptionStreakDays) 天滤波被拒（模型状态损坏），"
                + "回退到第 \(checkpointDay) 天的状态，其后 \(skippedDays) 天按缺失推进（规格 12）"
        )
    }

    static func reinitialized(_ key: FeatureKey) -> Degradation {
        Degradation(
            key: "\(key.rawValue).reinitialized",
            reason: "特征 \(key.rawValue) 连续 \(EngineParameters.StateGuard.corruptionStreakDays) 天滤波被拒（模型状态损坏）且没有一周前的状态，"
                + "重新初始化为先验，校准中 \(EngineParameters.StateGuard.recalibrationDays) 天、期间长期层不评估它（规格 12）"
        )
    }

    /// 长期层专用趋势滤波器（R-F2）的同名降级：键多一段 `longTermTrend`，与主滤波器的区分开。
    static func longTermTrend(_ base: Degradation, key: FeatureKey) -> Degradation {
        let prefix = "\(key.rawValue)."
        let suffix = base.key.hasPrefix(prefix) ? String(base.key.dropFirst(prefix.count)) : base.key
        return Degradation(key: prefix + "longTermTrend." + suffix, reason: "长期层专用趋势滤波器：" + base.reason)
    }

    static let unscoredNight = Degradation(
        key: "night.unscored", reason: "本行未打分或是缺失周期占位行：清晨四字段不入模，各特征按缺失推进"
    )

    static let regressorsMissing = Degradation(
        key: "regressors.missing", reason: "协变量的历史统计量未建立（冷启动），HRV 与 RHR 当夜不入滤波（规格 5.6 只累积）"
    )

    /// 公开：`lr-inspect` 第 3 节按它的 key 数「因协变量缺失而被边缘化的夜」（阶段 7 Task 14）。
    public static let regressorsMarginalized = Degradation(
        key: "regressors.marginalized",
        reason: "z(strain_{t−1}) / z(TST_t) / bedtimeShift_t 当夜有缺列，按该列的经验均值与方差边缘化，HRV 与 RHR 照常入滤波（观测方差加大）"
    )

    static let baselineInsufficient = Degradation(
        key: "baseline.insufficient", reason: "滞后稳健基线不可用：历史不足 21 天或 t−21…t−7 窗内有效夜 <10"
    )

    static func dayIndexGap(expected: Int, actual: Int) -> Degradation {
        Degradation(key: "engine.dayIndexGap", reason: "advance 期望 t = \(expected)，实际 t = \(actual)；照常处理")
    }

    static let secondaryGateUnassessable = Degradation(
        key: "cusum.secondaryGateUnassessable",
        reason: "确认层连续两夜越阈，但当夜与前 2 夜呼吸率、皮温都没有基线 z（无基线或缺观测），次要通道门无从打开，不报红；统计量照常累积"
    )

    /// 公开：`EngineService` 在语义性全量重放里为补登的换设备日期补落这条降级事件时按它的 key 认（阶段 4 收口遗留项）。
    public static let hardwareChange = Degradation(
        key: "engine.hardwareChange",
        reason: "WHOOP 硬件更换（设置里登记的日期）：五个 WHOOP 生理特征水平过程噪声 ×10 持续 14 天，急性检测器与 SWC 带重置，"
            + "滞后基线与 SWC 带只取本夜及之后的夜（规格 5.7）"
    )

    static let menstrualAnchorStale = Degradation(
        key: "menstrual.anchorStale",
        reason: "最近一次经期开始距当夜超过 \(EngineParameters.Menstrual.staleAnchorDays) 天：周期相位未知，不打 LUTEAL、周期项不贡献（R-P7-17）"
    )

    /// `menstrual.gatedByStatus` 的 key。它来自生殖健康区间，诊断报告不数它（阶段 7 Task 34，裁定 R-P7-I4：不进诊断）。
    public static let menstrualGatedByStatusKey = "menstrual.gatedByStatus"

    /// 门控种类不写进 reason：降级落事件表，事件表随导出走（R-P7-I4：生殖健康不进导出）；种类在本机的周期模型里（`CycleModel.phase`）。
    static let menstrualGatedByStatus = Degradation(
        key: menstrualGatedByStatusKey,
        reason: "生殖健康门控：当夜不建月经周期，不打 LUTEAL、周期项不贡献、不扣相位偏移（R-P7-18）"
    )

    static func reset(_ kind: ResetKind, consecutiveMissingDays: Int) -> Degradation {
        Degradation(
            key: "engine.reset.\(kind.rawValue)",
            reason: "主通道连续缺失 \(consecutiveMissingDays) 天，触发 \(kind.rawValue) 重置（规格 5.7）"
        )
    }
}
