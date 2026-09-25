import Foundation

/// 规格 6.3 HR 表一行的结构化表示（`AgeParameters.Metric` 的伴生类型）：剂量形状（每单位 HR 与其 95% CI、单位大小，或专用曲线）、
/// 基础权重、三集合保留比、输入截断区间。
///
/// 参照点不在这里：VO2 max 参照来自 HUNT 常模（按年龄性别）、睡眠 RHR 按性别并可被覆盖、SRI 是队列中位，
/// 由 `BaselineAgeCalculator.reference(for:profile:)` 统一给出。
///
/// 剂量形状（阶段 7 Task 6，AgeEngine 3.4.0）：四项仍是「ln HR 对指标线性」（`Dose.logLinear`）；SRI 改为 Windred 2024 五分位的
/// 分段对数线性、两端平坦（`Dose.sleepRegularityCurve`，求值在 `SleepRegularityDose`，裁定 R-P7-8）——它没有「每单位 HR」，
/// 所以线性的三项放在 `LogLinear` 里、SRI 行取不到，不会被误当成线性斜率用。
public struct MetricHazardSpec: Sendable, Equatable {

    /// ln HR 对指标线性时的三项。
    public struct LogLinear: Sendable, Equatable {
        /// 每 +1 个 `unitSize` 的风险比（规格 6.3「每单位 HR」）。
        public let hazardRatioPerUnit: Double
        /// 上述 HR 的 95% CI（Task 4 区间传播用）。
        public let hazardRatioCI: ClosedRange<Double>
        /// HR 单位对应多少个指标单位：RHR 10 bpm、步速 0.1 m/s、SBP 20 mmHg；
        /// VO2 max 为 1 MET（deviation 先经 `metPerMLKgMin` 换成 MET 再乘）。
        public let unitSize: Double
    }

    /// 剂量形状。
    public enum Dose: Sendable, Equatable {
        /// ln HR 对指标线性（VO2 max、睡眠 RHR、步速、SBP）。
        case logLinear(LogLinear)
        /// SRI：Windred 2024 五分位中位为节点的分段对数线性、Q1 中位以下与 Q5 中位以上平坦（`SleepRegularityDose`）。
        case sleepRegularityCurve
    }

    public let dose: Dose
    /// 与年龄无关的基础权重 w（步速与 SBP 的年龄修正在 `BaselineAgeCalculator.weight(for:profile:)`）。
    public let baseWeight: Double
    /// 保留比 r 的三集合。
    public let retention: RetentionTriple
    /// 输入值的允许区间；超出即截断（规格 6.3 各行「截断」）。SRI 行是展示护栏（剂量曲线本身两端平坦）。
    public let clampRange: ClosedRange<Double>

    /// 线性剂量的三项；SRI 行为 nil。
    public var logLinear: LogLinear? {
        if case .logLinear(let linear) = dose { return linear }
        return nil
    }

    /// 线性剂量的一行。
    public init(
        hazardRatioPerUnit: Double,
        hazardRatioCI: ClosedRange<Double>,
        unitSize: Double,
        baseWeight: Double,
        retention: RetentionTriple,
        clampRange: ClosedRange<Double>
    ) {
        precondition(hazardRatioPerUnit > 0 && hazardRatioPerUnit.isFinite, "HR 必须是正有限数")
        precondition(hazardRatioCI.contains(hazardRatioPerUnit), "HR 点估计必须落在 CI 内")
        precondition(unitSize > 0, "单位大小必须为正")
        self.init(
            dose: .logLinear(LogLinear(hazardRatioPerUnit: hazardRatioPerUnit, hazardRatioCI: hazardRatioCI, unitSize: unitSize)),
            baseWeight: baseWeight, retention: retention, clampRange: clampRange
        )
    }

    /// 任一剂量形状的一行（SRI 用 `.sleepRegularityCurve`）。
    public init(dose: Dose, baseWeight: Double, retention: RetentionTriple, clampRange: ClosedRange<Double>) {
        precondition(baseWeight >= 0 && baseWeight <= 1, "权重必须在 [0, 1]")
        self.dose = dose
        self.baseWeight = baseWeight
        self.retention = retention
        self.clampRange = clampRange
    }
}
