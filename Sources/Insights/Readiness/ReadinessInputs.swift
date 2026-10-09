import Foundation
import VitalsCore

/// 准备度解释的输入（计划 Task 20，裁定 R-P7-29）：测到的信号各带个人范围、记下的事、情境标签，以及之前可评估日的显示档。
/// `ReadinessInputsBuilder` 从夜序列（与图表同一份 `SeriesInputs.Night`）算测到的部分；记下的与标签由 AppCore 从打卡、journal 与引擎标签取。
/// nil（`ReportInputs.readiness`）= T19 的行为：带位置、带、贡献因素、档位变化都不给，`driver` 为 `.noClearDriver`。
public struct ReadinessInputs: Sendable, Equatable {

    /// 一个测到的信号：值与个人范围同一单位；`restWhenHigh` = 值高于范围往休息推（睡眠 RHR、呼吸率、皮温、入睡晚、负荷高），
    /// false = 值低往休息推（7 日 HRV、睡得比需要少）。偏离 = (值 − 中心) / 半宽，半宽为 0 的不参与。
    public struct Measured: Sendable, Equatable {
        public let signal: ContributorSignal
        public let value: Double
        public let range: ClosedRange<Double>
        public let unit: MetricUnit?
        public let restWhenHigh: Bool
        /// 给人看的值与范围（`unit` 的单位）；nil = 与 `value` / `range` 相同。7 日 HRV 在 ln 空间排（偏离与带位置同一口径），显示成毫秒。
        public let displayValue: Double?
        public let displayRange: ClosedRange<Double>?
        /// 7 日 HRV 读的是只有 SDNN 的表的 SDNN 时为 `.sdnn`（车道 I T38 第二部分，详情层据此标成 SDNN）；其余 nil。
        public let hrvMeasure: HRVMeasure?

        public init(
            signal: ContributorSignal, value: Double, range: ClosedRange<Double>, unit: MetricUnit?, restWhenHigh: Bool,
            displayValue: Double? = nil, displayRange: ClosedRange<Double>? = nil, hrvMeasure: HRVMeasure? = nil
        ) {
            self.signal = signal
            self.value = value
            self.range = range
            self.unit = unit
            self.restWhenHigh = restWhenHigh
            self.displayValue = displayValue
            self.displayRange = displayRange
            self.hrvMeasure = hrvMeasure
        }

        /// (值 − 中心) / 半宽；半宽 ≤ 0 或不是有限数为 nil。
        public var deviation: Double? {
            let half = (range.upperBound - range.lowerBound) / 2
            guard half > 0, half.isFinite, value.isFinite else { return nil }
            return (value - (range.lowerBound + range.upperBound) / 2) / half
        }

        /// 偏离的方向：往休息还是往出发。偏离为 0 或算不出为 nil。
        public var direction: Direction? {
            guard let deviation, deviation != 0 else { return nil }
            return (deviation > 0) == restWhenHigh ? .towardRest : .towardGo
        }
    }

    /// 当夜的 SWC 带（ln rMSSD，`BandCalculator.swc28` 当夜那一个）；带位置与 `ReadinessSummary.band` 用它。
    public let hrvBand: ClosedRange<Double>?
    /// 测到的信号（顺序不影响结果：排序按偏离，并列按 `ContributorSignal` 声明顺序）。
    public let measured: [Measured]
    /// 记下的（打卡偏差、身体不适、journal 的饮酒 / 晚间咖啡因）与情境标签（出行、高原、夏令时）。只放**真的记下或标上**的：
    /// 饮酒只在导入过 journal 且当夜答「是」时出现，没导入就永不出现（R-P7-29：不推测）。
    public let logged: [ContributorSignal]
    /// 之前可评估日（有显示档）的显示档，按日升序，不含今天；档位变化与持续日数从它算。
    public let previousDisplayTiers: [StatusTier]

    public init(
        hrvBand: ClosedRange<Double>?, measured: [Measured], logged: [ContributorSignal], previousDisplayTiers: [StatusTier]
    ) {
        self.hrvBand = hrvBand
        self.measured = measured
        self.logged = logged
        self.previousDisplayTiers = previousDisplayTiers
    }
}
