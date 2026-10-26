import Foundation
import VitalsCore

extension ReportCopy {
    // MARK: - 周报 v2（Task 24，裁定 R-P7-30）：写清多少、持续多久；门槛以下说「变化不够判断」；只说走高 / 走低，不说变好变差（语气平和，
    // 用户需求第十条）；数字只来自占位符。

    // MARK: 指标与单位

    /// 指标在句子里的说法（与通知的特征名同一套叫法：心率变异性说全称，VO2 max 说 cardio fitness / 最大摄氧量）。
    public static func metricName(_ metric: MetricID) -> LocalizedCopy {
        switch metric {
        case .hrv: LocalizedCopy(en: "overnight heart rate variability", zhHans: "夜间心率变异性")
        case .sleepingHeartRate: LocalizedCopy(en: "sleeping heart rate", zhHans: "睡眠静息心率")
        case .respiratoryRate: LocalizedCopy(en: "overnight respiratory rate", zhHans: "夜间呼吸率")
        case .skinTemperature: LocalizedCopy(en: "skin temperature", zhHans: "皮温")
        case .bloodOxygen: LocalizedCopy(en: "blood oxygen", zhHans: "血氧")
        case .sleepDuration: LocalizedCopy(en: "sleep time", zhHans: "睡眠时长")
        case .sleepRegularity: LocalizedCopy(en: "sleep regularity", zhHans: "作息规律性")
        case .bedtime: LocalizedCopy(en: "bedtime", zhHans: "入睡时间")
        case .steps: LocalizedCopy(en: "daily steps", zhHans: "每日步数")
        case .activityEquivalents: LocalizedCopy(en: "daily activity", zhHans: "每日活动量")
        case .cardioFitness: LocalizedCopy(en: "cardio fitness", zhHans: "最大摄氧量")
        case .walkingSpeed: LocalizedCopy(en: "walking speed", zhHans: "步速")
        case .walkingHeartRate: LocalizedCopy(en: "walking heart rate", zhHans: "步行心率")
        case .heartRateRecovery: LocalizedCopy(en: "heart rate recovery", zhHans: "心率恢复")
        case .daytimeRestingHeartRate: LocalizedCopy(en: "daytime resting heart rate", zhHans: "白天静息心率")
        case .bodyAge: LocalizedCopy(en: "body age", zhHans: "身体年龄")
        }
    }

    /// 一个幅度在句子里的写法（`{value}` 是数；小时说成分钟：「多睡 35 分钟」比「0.6 小时」好读）。单位制换算（英制）是 UI 的事，
    /// 这里只给 SI 与常用单位（裁定 R-P7-39）。
    public static func amount(_ unit: MetricUnit) -> LocalizedCopy {
        switch unit {
        case .milliseconds: LocalizedCopy(en: "{value} ms", zhHans: "{value} 毫秒")
        case .beatsPerMinute: LocalizedCopy(en: "{value} bpm", zhHans: "{value} 次/分")
        case .breathsPerMinute: LocalizedCopy(en: "{value} breaths/min", zhHans: "{value} 次/分")
        case .degreesCelsiusDelta: LocalizedCopy(en: "{value} °C", zhHans: "{value} °C")
        case .percent: LocalizedCopy(en: "{value}%", zhHans: "{value}%")
        case .hours, .minuteOfDay: LocalizedCopy(en: "{value} min", zhHans: "{value} 分钟")
        case .sriPoints: LocalizedCopy(en: "{value} points", zhHans: "{value} 分")
        case .steps, .stepEquivalents: LocalizedCopy(en: "{value} steps", zhHans: "{value} 步")
        case .mlPerKgPerMin: LocalizedCopy(en: "{value} mL/kg/min", zhHans: "{value} mL/kg/min")
        case .metersPerSecond: LocalizedCopy(en: "{value} m/s", zhHans: "{value} 米/秒")
        case .years: LocalizedCopy(en: "{value} yr", zhHans: "{value} 岁")
        case .checkInPoints: LocalizedCopy(en: "{value} points", zhHans: "{value} 分")
        }
    }

    // MARK: 第一句：本周对前四周

    public static let digestWeekHigher = LocalizedCopy(
        en: "This week your {metric} averaged {amount} higher than over the previous four weeks",
        zhHans: "本周{metric}比前四周平均高 {amount}"
    )
    public static let digestWeekLower = LocalizedCopy(
        en: "This week your {metric} averaged {amount} lower than over the previous four weeks",
        zhHans: "本周{metric}比前四周平均低 {amount}"
    )
    public static let digestWeekHigherRunning = LocalizedCopy(
        en: "This week your {metric} averaged {amount} higher than over the previous four weeks, for {weeks} weeks running",
        zhHans: "本周{metric}比前四周平均高 {amount}，已连续 {weeks} 周"
    )
    public static let digestWeekLowerRunning = LocalizedCopy(
        en: "This week your {metric} averaged {amount} lower than over the previous four weeks, for {weeks} weeks running",
        zhHans: "本周{metric}比前四周平均低 {amount}，已连续 {weeks} 周"
    )
    public static let digestWeekNotEnoughChange = LocalizedCopy(
        en: "Compared with the previous four weeks, there's not enough change this week to call",
        zhHans: "这周和前四周比，变化不够判断"
    )
    public static let digestWeekInsufficient = LocalizedCopy(
        en: "Not enough data yet to compare this week with the previous four",
        zhHans: "数据还不够，这周还不能和前四周比"
    )

    // MARK: 第二句：有意义的趋势

    public static let digestTrendHigher = LocalizedCopy(
        en: "Over the past {weeks} weeks your {metric} has trended higher, by about {amount}",
        zhHans: "近 {weeks} 周{metric}走高，约 {amount}"
    )
    public static let digestTrendLower = LocalizedCopy(
        en: "Over the past {weeks} weeks your {metric} has trended lower, by about {amount}",
        zhHans: "近 {weeks} 周{metric}走低，约 {amount}"
    )
    /// 只看方向的指标（手表的最大摄氧量，Lambe 2025；样式契约 `directionOnly`）：不写幅度。
    public static let digestTrendHigherDirectionOnly = LocalizedCopy(
        en: "Over the past {weeks} weeks your {metric} has trended higher",
        zhHans: "近 {weeks} 周{metric}走高"
    )
    public static let digestTrendLowerDirectionOnly = LocalizedCopy(
        en: "Over the past {weeks} weeks your {metric} has trended lower",
        zhHans: "近 {weeks} 周{metric}走低"
    )
    /// 行为层的作息波动（睡眠中点的周内 SD）：规律性更低 = 波动变大。
    public static let digestTimingMoreVariable = LocalizedCopy(
        en: "Over the past {weeks} weeks your sleep timing has varied more, by about {amount}",
        zhHans: "近 {weeks} 周作息时间的波动变大，约 {amount}"
    )
    public static let digestTimingLessVariable = LocalizedCopy(
        en: "Over the past {weeks} weeks your sleep timing has varied less, by about {amount}",
        zhHans: "近 {weeks} 周作息时间的波动变小，约 {amount}"
    )

    // MARK: 第三句：规律性

    public static let digestRegularityHigher = LocalizedCopy(
        en: "Your sleep was more regular than usual this week, by {amount}",
        zhHans: "这周作息比平常更规律，高 {amount}"
    )
    public static let digestRegularityLower = LocalizedCopy(
        en: "Your sleep was less regular than usual this week, by {amount}",
        zhHans: "这周作息没有平常规律，低 {amount}"
    )
    public static let digestRegularitySame = LocalizedCopy(
        en: "Your sleep regularity this week was about the same as usual",
        zhHans: "这周作息的规律程度和平常差不多"
    )
    /// Device-neutral (public release scope: Apple Watch users read it too; the Chinese never named a device).
    public static let digestRegularityUnavailable = LocalizedCopy(
        en: "Too few nights were recorded this week to work out sleep regularity",
        zhHans: "这周戴得不够，算不出作息规律性"
    )

    // MARK: 第四句：实验（与方法页同一套说法）

    public static func experimentFactor(_ key: String) -> LocalizedCopy {
        switch key {
        case "walkLength": LocalizedCopy(en: "the walk break length", zhHans: "走动段的长短")
        case "readingInterval": LocalizedCopy(en: "the reading block length", zhHans: "读段的长短")
        default: LocalizedCopy(en: "one of your rhythm settings", zhHans: "一项节奏设置")
        }
    }

    public static let digestExperimentHelps = LocalizedCopy(
        en: "Your experiment on {factor} looks like it helps so far ({units} reading blocks)",
        zhHans: "关于{factor}的实验：看起来有帮助（已有 {units} 个读段）"
    )
    public static let digestExperimentProbablyNoDifference = LocalizedCopy(
        en: "Your experiment on {factor} shows probably no difference ({units} reading blocks)",
        zhHans: "关于{factor}的实验：大概没差别（已有 {units} 个读段）"
    )
    /// 四态里的「可能反效果」（规格 9.3、R-P7-E26：`noDifferenceOrHarm` 读作「可能反效果」；「大概没差别」另是一态）。与方法页
    ///（`ExperimentCopy`）同一说法——旧三态的「看不出差别或可能反效果」在四态之后会与「大概没差别」混淆（阶段 6 收口跟进）。
    public static let digestExperimentPossiblyWorse = LocalizedCopy(
        en: "Your experiment on {factor} may be having the opposite effect ({units} reading blocks)",
        zhHans: "关于{factor}的实验：可能反效果（已有 {units} 个读段）"
    )
    public static let digestExperimentObserving = LocalizedCopy(
        en: "Your experiment on {factor} is still watching ({units} reading blocks so far)",
        zhHans: "关于{factor}的实验：还在观察（已有 {units} 个读段）"
    )
    public static let digestExperimentObservingNeeded = LocalizedCopy(
        en: "Your experiment on {factor} is still watching: {units} reading blocks so far, roughly {needed} needed to tell",
        zhHans: "关于{factor}的实验：还在观察，已有 {units} 个读段，大约要 {needed} 个才看得出"
    )

    // MARK: 第五句：一条建议

    public static let digestSuggestionAction = LocalizedCopy(en: "One thing for this week: {action}", zhHans: "这周的一件事：{action}")
    public static let digestSuggestionActionElsewhere = LocalizedCopy(
        en: "This week's one thing is in your Sunday note",
        zhHans: "这周的一件事在周日的通知里"
    )
    public static let digestSuggestionTryAssociation = LocalizedCopy(
        en: "If you're curious about {behavior}, you could check it with a short self-experiment",
        zhHans: "如果好奇{behavior}，可以用一个短的自我实验看看"
    )
    public static let digestSuggestionKeepGoing = LocalizedCopy(
        en: "Nothing needs changing this week. Keep going as you are",
        zhHans: "这周不用改什么，照这样保持"
    )

    // MARK: 目录

    /// Task 24 加进目录的周报条目。
    public static let digestCatalog: [CopyEntry] = MetricID.allCases.map { CopyEntry("digest.metric." + $0.rawValue, metricName($0)) }
        + MetricUnit.allCases.map { CopyEntry("digest.amount." + $0.rawValue, amount($0)) }
        + ["walkLength", "readingInterval", "other"].map { CopyEntry("digest.factor." + $0, experimentFactor($0)) }
        + [
            CopyEntry("digest.week.higher", digestWeekHigher),
            CopyEntry("digest.week.lower", digestWeekLower),
            CopyEntry("digest.week.higherRunning", digestWeekHigherRunning),
            CopyEntry("digest.week.lowerRunning", digestWeekLowerRunning),
            CopyEntry("digest.week.notEnoughChange", digestWeekNotEnoughChange),
            CopyEntry("digest.week.insufficient", digestWeekInsufficient),
            CopyEntry("digest.trend.higher", digestTrendHigher),
            CopyEntry("digest.trend.lower", digestTrendLower),
            CopyEntry("digest.trend.higherDirectionOnly", digestTrendHigherDirectionOnly),
            CopyEntry("digest.trend.lowerDirectionOnly", digestTrendLowerDirectionOnly),
            CopyEntry("digest.trend.timingMoreVariable", digestTimingMoreVariable),
            CopyEntry("digest.trend.timingLessVariable", digestTimingLessVariable),
            CopyEntry("digest.regularity.higher", digestRegularityHigher),
            CopyEntry("digest.regularity.lower", digestRegularityLower),
            CopyEntry("digest.regularity.same", digestRegularitySame),
            CopyEntry("digest.regularity.unavailable", digestRegularityUnavailable),
            CopyEntry("digest.experiment.helps", digestExperimentHelps),
            CopyEntry("digest.experiment.probablyNoDifference", digestExperimentProbablyNoDifference),
            CopyEntry("digest.experiment.possiblyWorse", digestExperimentPossiblyWorse),
            CopyEntry("digest.experiment.observing", digestExperimentObserving),
            CopyEntry("digest.experiment.observingNeeded", digestExperimentObservingNeeded),
            CopyEntry("digest.suggestion.action", digestSuggestionAction),
            CopyEntry("digest.suggestion.actionElsewhere", digestSuggestionActionElsewhere),
            CopyEntry("digest.suggestion.tryAssociation", digestSuggestionTryAssociation),
            CopyEntry("digest.suggestion.keepGoing", digestSuggestionKeepGoing),
        ]
}
