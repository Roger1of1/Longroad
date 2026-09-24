import Foundation

/// 随判定一并给出的偏离量（审计用，写进决定事件；阶段 4b 计划「偏离量的来源」表）。
/// 每一项在它自己的输入与样本门槛满足时给出，与对应的源是否成立无关；取不到为 nil。
public struct TriggerQuantities: Sendable, Equatable, Codable {
    /// 今天的 Y = stepsYears(昨日步数) + sleepYears(昨夜 TST)（表口径，R-A1）。
    public var behaviorTableYears: Double?
    /// 微生命最近 7 个计数日的均值（[t − 13, t]，≥ 5 个）。
    public var microlifeMean7: Double?
    /// 微生命 [t − 59, t] 全部计数日的中位数（≥ 28 个）。
    public var microlifeMedian60: Double?
    /// 昨夜入睡相对 60 日环形中位的带符号差（分钟，晚为正，(−720, 720]）。
    public var onsetDeviationMinutes: Double?
    /// `sleepNeeded − totalSleepTime`（分钟）；TRAVEL 夜照给（只是不成立）。
    public var sleepDebtMinutes: Double?
    /// 当夜 d_t(ln rMSSD)。
    public var lnRMSSDDeviation: Double?
    /// 前一白天 strain 的个人 P90（[t − 59, t]，≥ 14 个）。
    public var strainP90: Double?
    /// 典型步数：[t − 27, t] 非 TRAVEL 日的昨日步数中位（≥ 14 个）；N 的缺口基准（R-A7）。
    public var typicalSteps: Double?

    public init(
        behaviorTableYears: Double? = nil,
        microlifeMean7: Double? = nil,
        microlifeMedian60: Double? = nil,
        onsetDeviationMinutes: Double? = nil,
        sleepDebtMinutes: Double? = nil,
        lnRMSSDDeviation: Double? = nil,
        strainP90: Double? = nil,
        typicalSteps: Double? = nil
    ) {
        self.behaviorTableYears = behaviorTableYears
        self.microlifeMean7 = microlifeMean7
        self.microlifeMedian60 = microlifeMedian60
        self.onsetDeviationMinutes = onsetDeviationMinutes
        self.sleepDebtMinutes = sleepDebtMinutes
        self.lnRMSSDDeviation = lnRMSSDDeviation
        self.strainP90 = strainP90
        self.typicalSteps = typicalSteps
    }
}
