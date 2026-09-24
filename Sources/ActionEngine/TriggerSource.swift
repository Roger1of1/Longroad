import Foundation

/// 触发源（规格 8.1、8.2 候选条件列、8.3 第一层）。每个源确定性地映射到一条动作（裁定 R-A9：8.3 的映射是可执行定义，
/// 8.1 的触发 2、3 是 A 的两个派生来源，触发 1「第 7 节任一检测器」覆盖其余）。
///
/// `allCases` 的声明顺序是 `TriggerEvaluation.sources` / `notEvaluable` 的排列顺序，也是 Task 14 取「使某动作成立的第一个源」的顺序。
public enum TriggerSource: String, Sendable, Codable, CaseIterable, Hashable {
    /// 急性激活（R-A16：当夜黄，或近 7 天内未被 R3 撤销的红）。只做限制，不映射动作（R-A4：急性日字幕留空）。
    case acute
    /// 步数行为漂移（行为层 `.steps` 发现当天起 7 天，R-A14）→ A。
    case stepsDrift
    /// 触发 2：昨日行为项表岁当量 ≥ θ₂ 且连续 2 个计数日（R-A1）→ A。
    case behaviorAge
    /// 触发 3：微生命 7 日均值 < 60 日中位 − m₃ → A。
    case microlifeDip
    /// 昨夜入睡晚于 60 日环形中位 > 60 分钟（R-A8 只认晚于）→ B。
    case lateOnset
    /// WHOOP `sleep_needed` − 昨夜 TST ≥ 30 分钟，TRAVEL 除外（规格 8.1 禁忌）→ C。
    case sleepDebt
    /// 7 日滚动 ln rMSSD 跌出 SWC 下带 → D。
    case hrvBelowBand
    /// Kiviniemi 日级触发且单夜 d_t(ln rMSSD) ≤ −0.23（R-A5，规格 6.5 单夜 MDC95）→ D。
    case hrvDailyDrop
    /// 前两个白天的 strain 都 ≥ 个人 P90（R-A6，Javaloyes 2019「连续中高强度日 ≤ 2」）→ D。
    case consecutiveHardDays
    /// 长期层 VO2 max / 步速恶化 → W（只在周选择里评估）。
    case aerobicDecline
    /// VO2 max 超 4 周无合格样本 → W（只在周选择里评估）。
    case vo2Stale

    /// 规格 8.3 第一层的确定性映射；`acute` 不映射（只做限制）。
    public var action: ActionID? {
        switch self {
        case .acute: nil
        case .stepsDrift, .behaviorAge, .microlifeDip: .walk
        case .lateOnset: .bedtime
        case .sleepDebt: .extraSleep
        case .hrvBelowBand, .hrvDailyDrop, .consecutiveHardDays: .easyDay
        case .aerobicDecline, .vo2Stale: .weeklyAerobic
        }
    }

    /// 只在周选择里评估的源（W 的两个来源）：不出现在日判定的 `sources` / `notEvaluable` 里。
    var isWeekly: Bool {
        action == .weeklyAerobic
    }
}

/// 让 `[TriggerSource: …]`（Task 15 的 `TriggerCalibrationState.outcomes`、`TriggerCalibrationRun.outcomes`）编码为以 `rawValue`
/// 为键的 JSON 对象（配 `.sortedKeys` 逐字节稳定），而不是顺序随进程哈希种子变的 `[键, 值, 键, 值…]` 数组。
/// `RawValue == String` 的枚举有默认实现，只需声明遵从（与 `FeatureKey`、`ExperimentFactor` 同一做法）。
extension TriggerSource: CodingKeyRepresentable {}
