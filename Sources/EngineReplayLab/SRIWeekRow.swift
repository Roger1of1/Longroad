import Foundation

/// 一次周更（周一清晨）的 SRI：真值（全部计划睡眠，含没戴的夜，全覆盖）与观测（生产口径的记录）。与 `AgeInputsBuilder` 同一周界：
/// 最近一窗以昨天（周日）为末日、逐窗前推 7 天共 5 窗，4 周平滑取最近 4 个非 nil 周值（`SleepRegularityIndex.smoothed`）。
public struct SRIWeekRow: Sendable, Equatable {
    /// 真值与观测用的 SRI 变体（年数也按它的剂量）。
    public let variant: SRIVariant
    /// 最近一窗末日（周日）的当地日序号。
    public let weekEndingDayNumber: Int
    /// 最近一窗（8 日）的周值。
    public let truthWeekly: Double?
    public let observedWeekly: Double?
    /// 与最近一窗相交的 9 夜（首日前一夜到末日当夜）里没戴 WHOOP 的夜数。
    public let unwornNightsInWeek: Int
    /// 4 周平滑值（5 窗里 ≥ 4 个非 nil 才有；截断 [60, 95]）。
    public let truthSmoothed: Double?
    public let observedSmoothed: Double?
    /// 与 5 窗（36 日）相交的 37 夜里没戴的夜数。
    public let unwornNightsInSmoothingWindow: Int

    public init(
        variant: SRIVariant = .production,
        weekEndingDayNumber: Int, truthWeekly: Double?, observedWeekly: Double?, unwornNightsInWeek: Int,
        truthSmoothed: Double?, observedSmoothed: Double?, unwornNightsInSmoothingWindow: Int
    ) {
        self.variant = variant
        self.weekEndingDayNumber = weekEndingDayNumber
        self.truthWeekly = truthWeekly
        self.observedWeekly = observedWeekly
        self.unwornNightsInWeek = unwornNightsInWeek
        self.truthSmoothed = truthSmoothed
        self.observedSmoothed = observedSmoothed
        self.unwornNightsInSmoothingWindow = unwornNightsInSmoothingWindow
    }

    /// 与 5 窗相交的夜数（36 日窗 + 首日前一夜）。
    public static let smoothingWindowNights = 37

    /// 周值偏差（观测 − 真值）；任一为 nil 时 nil。
    public var weeklyBias: Double? {
        guard let observedWeekly, let truthWeekly else { return nil }
        return observedWeekly - truthWeekly
    }

    /// 平滑值偏差（观测 − 真值）。
    public var smoothedBias: Double? {
        guard let observedSmoothed, let truthSmoothed else { return nil }
        return observedSmoothed - truthSmoothed
    }

    /// 身体年龄 SRI 项的年数偏差（观测 − 真值，收缩之前；按本行变体的剂量，`SRIVariant.itemYears`）。
    public var yearsBias: Double? {
        guard let observedSmoothed, let truthSmoothed else { return nil }
        return variant.itemYears(smoothed: observedSmoothed) - variant.itemYears(smoothed: truthSmoothed)
    }

    /// 观测侧的 SRI 项年数（收缩之前）；平滑值为 nil 时 nil。
    public var observedItemYears: Double? {
        observedSmoothed.map(variant.itemYears(smoothed:))
    }

    /// 平滑窗的漏戴率。
    public var smoothingWindowUnwornRate: Double {
        Double(unwornNightsInSmoothingWindow) / Double(Self.smoothingWindowNights)
    }
}
