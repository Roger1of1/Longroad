import Foundation
import ModelEngine
import VitalsCore

/// `MetricSeriesBuilder` 的中立输入（计划 Task 23）：AppCore 从库里取齐（`InsightsService.series`），这里只放已有的记录与引擎输出，
/// 不另测、不填补。
///
/// - **夜**（WHOOP 的指标）：按行下标连续（周期之间的空洞是占位行，没有输出），日 = 夜锚点日（与 `DailyReport.day` 同一口径）。
///   行的标签 = 该周期最后一条 `engineRun` 的有效标签并上引擎此刻的事后改标——个人带（SWC 带、滞后典型范围）按引擎同一个公开函数重算，
///   要与引擎用的有效标签一致。要比请求的窗早 `leadInDays` 天起（窗口往回要读的最远处：皮温 60 日趋势 + 滞后窗 + SWC 建立窗）。
///   Precisely (Insights 1.4.0, engines review E1): the labels the engine's later days read for the night,
///   `DailyEngineOutput.persistentLabels(relabel:)` (`Ingestion.InsightsNightRows`), which leave out the provisional EXOGENOUS of
///   an R1 night unless the next night confirmed it. Readers that mirror one of the engine's steps on the night's own day add
///   that label from `output.acute` where the step does: the SWC band (`BandCalculator.swc28`) and the 7-night line
///   (`MetricSeriesBuilder`).
/// - **白天**（Apple 的指标）：日 = 起床所在日（Apple 日聚合窗的起点所在的当地日）。
/// - **稀疏样本**（VO2 max、一分钟心率恢复）与**周值**（SRI、身体年龄）各一张表。
/// - 标注的来源：换设备日、假日、报告修订日、身体不适 / 生殖状态区间、实验定案日。
public struct SeriesInputs: Sendable, Equatable {

    /// 一夜。
    public struct Night: Sendable, Equatable {
        public let day: LocalDay
        public let row: FeatureRow
        public let output: DailyEngineOutput?
        /// WHOOP 的睡眠需求，小时；没有为 nil。
        public let sleepNeedHours: Double?
        /// 入睡的当地钟面分钟 [0, 1440)；没有主睡眠为 nil。
        public let bedtimeMinute: Double?

        public init(day: LocalDay, row: FeatureRow, output: DailyEngineOutput?, sleepNeedHours: Double?, bedtimeMinute: Double?) {
            self.day = day
            self.row = row
            self.output = output
            self.sleepNeedHours = sleepNeedHours
            self.bedtimeMinute = bedtimeMinute
        }
    }

    /// Apple 的一个白天（起床日）。
    public struct AppleDay: Sendable, Equatable {
        public let day: LocalDay
        public let steps: Double?
        /// 步数 + 非步数锻炼的步当量（T7 的 `ActivityEquivalents`；nil = 没有——生产的 `SeriesInputsAssembler` 目前恒给 nil）。
        public let activityEquivalents: Double?
        public let walkingSpeed: Double?
        public let walkingHeartRate: Double?
        /// 白天零步心率（T4 的日聚合）。
        public let zeroStepHeartRate: Double?
        /// 这天的步行平均心率要标高温（锻炼气温 ≥ 30 °C，T18 的规则）。
        public let isHot: Bool

        public init(
            day: LocalDay, steps: Double?, activityEquivalents: Double?, walkingSpeed: Double?, walkingHeartRate: Double?,
            zeroStepHeartRate: Double?, isHot: Bool = false
        ) {
            self.day = day
            self.steps = steps
            self.activityEquivalents = activityEquivalents
            self.walkingSpeed = walkingSpeed
            self.walkingHeartRate = walkingHeartRate
            self.zeroStepHeartRate = zeroStepHeartRate
            self.isHot = isHot
        }
    }

    /// 稀疏的一个样本（同一天多个取均值由调用方做）；`excluded` 非 nil = 只标不画（VO2 高温剔除，R-P7-34）。
    public struct Sample: Sendable, Equatable {
        public let day: LocalDay
        public let value: Double
        public let excluded: OutlierReason?

        public init(day: LocalDay, value: Double, excluded: OutlierReason? = nil) {
            self.day = day
            self.value = value
            self.excluded = excluded
        }
    }

    /// 一个周值（放在它那一周的最后一天）；`interval` = 它自己的区间（身体年龄的 Δ 区间）。
    public struct Weekly: Sendable, Equatable {
        public let day: LocalDay
        public let value: Double
        public let interval: ClosedRange<Double>?

        public init(day: LocalDay, value: Double, interval: ClosedRange<Double>? = nil) {
            self.day = day
            self.value = value
            self.interval = interval
        }
    }

    /// 一个窗至少要比请求的起点早多少天的夜（`nights` 的前导）：皮温趋势 59 + 滞后窗 21 + 余量，SWC 带建立窗 28 也在其内。
    public static let leadInDays = EngineParameters.Baseline.skinTempDetrendWindowDays + EngineParameters.Baseline.lagStartDays + 40

    public let nights: [Night]
    public let appleDays: [AppleDay]
    public let vo2Samples: [Sample]
    public let heartRateRecoverySamples: [Sample]
    public let sleepRegularity: [Weekly]
    public let bodyAge: [Weekly]
    /// The first day of `bodyAge` when weeks with a number from an older formula come before it in the window and are left out; nil when
    /// there are none, as for anyone who has only had the formula in force.
    public let bodyAgeFormulaStart: LocalDay?
    /// 滞后典型范围的档案选项（女性皮温刻度下限等，`BaselineOptions.forProfile`）。
    public let baselineOptions: BaselineOptions
    /// 单条 VO2 max 估计的 SD（不确定度 ± 它；生产给年龄引擎的常数 `AgeInputsBuilder.vo2MaxSampleSD`）。
    public let vo2SampleSD: Double
    /// WHOOP 更换登记、Apple 来源设备变化所在的日（设备代次与「同一设备才比较」）。
    public let whoopDeviceChanges: [LocalDay]
    public let appleDeviceChanges: [LocalDay]
    public let holidays: Set<LocalDay>
    /// 报告带修订的日（`DailyReport.revision`，引擎升版与修正）。
    public let revisionDays: Set<LocalDay>
    /// 「身体不适」标签的区间（T15 的 `UserStateTag`；生产目前不给，恒空）。
    public let userTagged: [ClosedRange<LocalDay>]
    /// 周期建模暂停的区间（生殖状态门控，R-P7-G1 推迟；只标「暂停」、不写原因细节）。
    public let reproductivePauses: [ClosedRange<LocalDay>]
    /// 实验因子定案的日。
    public let experimentLocks: [LocalDay]
    /// HealthKit 的数据在不在（库里一条 Apple 日聚合都没有 / 读不到 → Apple 的指标整段没有值）。
    public let appleDataAvailable: Bool
    /// 夜间数据的来源设备（阶段 7 车道 I T35）：只戴 Apple Watch 时夜间指标的来源记 Apple Watch、换设备看 Apple 的换表日。缺省 WHOOP。
    public let nightSource: NightSource

    public init(
        nights: [Night], appleDays: [AppleDay] = [], vo2Samples: [Sample] = [], heartRateRecoverySamples: [Sample] = [],
        sleepRegularity: [Weekly] = [], bodyAge: [Weekly] = [], bodyAgeFormulaStart: LocalDay? = nil,
        baselineOptions: BaselineOptions = .standard, vo2SampleSD: Double,
        whoopDeviceChanges: [LocalDay] = [], appleDeviceChanges: [LocalDay] = [], holidays: Set<LocalDay> = [],
        revisionDays: Set<LocalDay> = [], userTagged: [ClosedRange<LocalDay>] = [], reproductivePauses: [ClosedRange<LocalDay>] = [],
        experimentLocks: [LocalDay] = [], appleDataAvailable: Bool = true, nightSource: NightSource = .whoop
    ) {
        self.nights = nights
        self.appleDays = appleDays
        self.vo2Samples = vo2Samples
        self.heartRateRecoverySamples = heartRateRecoverySamples
        self.sleepRegularity = sleepRegularity
        self.bodyAge = bodyAge
        self.bodyAgeFormulaStart = bodyAgeFormulaStart
        self.baselineOptions = baselineOptions
        self.vo2SampleSD = vo2SampleSD
        self.whoopDeviceChanges = whoopDeviceChanges
        self.appleDeviceChanges = appleDeviceChanges
        self.holidays = holidays
        self.revisionDays = revisionDays
        self.userTagged = userTagged
        self.reproductivePauses = reproductivePauses
        self.experimentLocks = experimentLocks
        self.appleDataAvailable = appleDataAvailable
        self.nightSource = nightSource
    }
}
