import ActionEngine
import Foundation
import ModelEngine
import VitalsCore

/// 检测器通知的**占位**文案（规格 7.4 四要素；阶段 4 Task 12 规则 C）。定稿在 UI 阶段；这里只保证四要素都落进文字，且不出现
/// 禁用词（`ForbiddenList` 三张表：规格 7.4 / 8.5 的疾病、风险、死亡、应该、必须与统计术语，FDA 一般健康口径的病症名与诊疗动词）。
///
/// 两种语言（阶段 5 copy-en）：通知在主 app 调度时渲染（`NotificationCoordinator` 收组合根给的语言），记录里只存结构化的
/// `NotificationFacts`。急性通知按健康框架写（裁定 R-P5-A7，规格 7.4 同步）：标题说「身体出现了负荷信号」，列常见的日常原因
///（规格 7.1「文案：按 Apple 做法列出良性原因」），最后是四要素的「一件事」——今天放轻松（急性日动作集合只剩 D / E，规格 8.1）。
/// 不下任何判断、不提任何病症。数字只有「连续 N 晚」「N 周」（规格 7.4「有多确定」，裁定 R-P5-A9）。
public enum NotificationCopy {

    public static func render(_ facts: NotificationFacts, language: CopyLanguage) -> (title: String, body: String) {
        switch facts.layer {
        case .acute: acute(facts, language: language)
        case .longTerm, .behavior: weekly(facts, language: language)
        }
    }

    /// 「建议测血压」（规格 6.3：Apple Watch 给过血压提示时触发一次）的标题与正文。不点病名、不下判断（健康框架）。
    public static func bloodPressurePrompt(language: CopyLanguage) -> (title: String, body: String) {
        (BloodPressure.title.text(language), BloodPressure.body.text(language))
    }

    /// R3 改写过的急性通知（`NotificationRevision`）点开时的标题与正文：`label` 是改标（目前只有 TRANSIENT_IMMUNE），按 `labelName` 说原因。
    public static func renderRevision(label: String, language: CopyLanguage) -> (title: String, body: String) {
        (Acute.revisedTitle.text(language), Acute.revisedBody.text(language, ["cause": labelName(label).text(language)]))
    }

    /// 全部句子与名字（目录测试逐条核对两种语言齐全、占位符配对、禁用词、数字只来自占位符）；含「有用 / 无关」两个通知动作的标题。
    public static var catalog: [CopyEntry] {
        var entries: [CopyEntry] = [
            CopyEntry("notification.acute.title", Acute.title),
            CopyEntry("notification.acute.change", Acute.change),
            CopyEntry("notification.acute.labelCause", Acute.labelCause),
            CopyEntry("notification.acute.covariateCause", Acute.covariateCause),
            CopyEntry("notification.acute.commonCause", Acute.commonCause),
            CopyEntry("notification.acute.everydayReasons", Acute.everydayReasons),
            CopyEntry("notification.acute.oneThing", Acute.oneThing),
            CopyEntry("notification.acute.revisedTitle", Acute.revisedTitle),
            CopyEntry("notification.acute.revisedBody", Acute.revisedBody),
            CopyEntry("notification.weekly.actionTitle", Weekly.actionTitle),
            CopyEntry("notification.weekly.fallbackAction", Weekly.fallbackAction),
            CopyEntry("notification.weekly.title", Weekly.title),
            CopyEntry("notification.weekly.worse", Weekly.worse),
            CopyEntry("notification.weekly.better", Weekly.better),
            CopyEntry("notification.weekly.lower", Weekly.lower),
            CopyEntry("notification.weekly.higher", Weekly.higher),
            CopyEntry("notification.weekly.hrvEveryday", Weekly.hrvEveryday),
            CopyEntry("notification.weekly.covariate", Weekly.covariate),
            CopyEntry("notification.weekly.oneThing", Weekly.oneThing),
            CopyEntry("notification.bloodPressure.title", BloodPressure.title),
            CopyEntry("notification.bloodPressure.body", BloodPressure.body),
            CopyEntry("notification.feedback.useful", AppCoreConstants.Notification.usefulActionTitle),
            CopyEntry("notification.feedback.irrelevant", AppCoreConstants.Notification.irrelevantActionTitle),
        ]
        entries += ContextLabel.allCases.map { CopyEntry("notification.label.\($0.rawValue)", labelName($0.rawValue)) }
        entries.append(CopyEntry("notification.label.unknown", labelName("")))
        entries += FeatureKey.allCases.map { CopyEntry("notification.feature.\($0.rawValue)", featureName($0.rawValue)) }
        entries.append(CopyEntry("notification.feature.unknown", featureName("")))
        return entries
    }

    // MARK: - 句子

    enum Acute {
        static let title = LocalizedCopy(en: "Your body is showing signs of strain", zhHans: "身体出现了负荷信号")
        static let change = LocalizedCopy(
            en: "Your sleeping resting heart rate has been above your usual range for {nights} nights in a row.",
            zhHans: "睡眠静息心率连续 {nights} 晚高于你平常的范围。"
        )
        static let labelCause = LocalizedCopy(
            en: "Most likely reason: {cause}. Other common everyday reasons: {everyday}.",
            zhHans: "最可能的原因：{cause}。其它常见的日常原因：{everyday}。"
        )
        static let covariateCause = LocalizedCopy(
            en: "It may be linked to your {feature}. Common everyday reasons: {everyday}.",
            zhHans: "可能与{feature}有关。常见的日常原因：{everyday}。"
        )
        static let commonCause = LocalizedCopy(en: "Common everyday reasons: {everyday}.", zhHans: "常见的日常原因：{everyday}。")
        /// 规格 7.1「文案：按 Apple 做法列出良性原因」。
        static let everydayReasons = LocalizedCopy(
            en: "alcohol, travel, hard training, a recent vaccine, your menstrual cycle, a warm bedroom",
            zhHans: "饮酒、旅行、大强度训练、疫苗、月经周期、卧室过热"
        )
        /// 四要素之四「一件事」（规格 7.4）：急性日只留 D / E（规格 8.1），字幕行不写（R-A4），这里说一次。
        static let oneThing = LocalizedCopy(en: "Take it easy today and rest well.", zhHans: "今天放轻松，好好休息。")
        /// R3 改写（规格 7.1：推送后第 3–4 夜全部通道回到带内，该簇改标 TRANSIENT_IMMUNE，通知历史改写为「短暂扰动，已恢复」）：
        /// 点开已改写的急性通知时落点卡片的标题与正文（不另推送，`renderRevision`）。占位：定稿随 UI。
        static let revisedTitle = LocalizedCopy(en: "Update: a brief disturbance, now settled", zhHans: "更新：短暂扰动，已恢复")
        static let revisedBody = LocalizedCopy(
            en: "Your sleeping resting heart rate came back into your usual range within a few nights, which looks like {cause}. "
                + "The earlier alert no longer applies.",
            zhHans: "睡眠静息心率几晚之内就回到了你平常的范围，看起来是{cause}。之前的提醒不再适用。"
        )
    }

    /// 「建议测血压」（规格 6.3）。占位：定稿随 UI。
    enum BloodPressure {
        static let title = LocalizedCopy(en: "Consider checking your blood pressure", zhHans: "可以量一次血压")
        static let body = LocalizedCopy(
            en: "Your Apple Watch gave a blood pressure notification. When you have a moment, take a reading with a blood pressure cuff.",
            zhHans: "你的 Apple Watch 给过一次血压提示。方便的时候，用血压计量一次。"
        )
    }

    enum Weekly {
        static let actionTitle = LocalizedCopy(en: "One thing this week", zhHans: "本周的一件事")
        static let fallbackAction = LocalizedCopy(en: "Keep this week as usual.", zhHans: "这周照旧就好。")
        static let title = LocalizedCopy(en: "This week's change", zhHans: "本周变化")
        static let worse = LocalizedCopy(
            en: "Your {feature} has trended worse over the past {weeks} weeks, by more than a meaningful amount.",
            zhHans: "{feature} {weeks} 周累计变差，幅度超过了有意义的门槛。"
        )
        static let better = LocalizedCopy(
            en: "Your {feature} has trended better over the past {weeks} weeks, by more than a meaningful amount.",
            zhHans: "{feature} {weeks} 周累计变好，幅度超过了有意义的门槛。"
        )
        /// 走低 / 走高（裁定 R-F2，夜间 ln rMSSD）：HRV 的高低本身不是好坏，周报只陈述方向、不说「变差」，更温和；
        /// 「有意义的门槛」与别的特征同一句式（规格 7.4）。用哪句由 `directionalFeatures` 决定。
        static let lower = LocalizedCopy(
            en: "Your {feature} has trended lower over the past {weeks} weeks, by more than a meaningful amount.",
            zhHans: "{feature} {weeks} 周累计走低，幅度超过了有意义的门槛。"
        )
        static let higher = LocalizedCopy(
            en: "Your {feature} has trended higher over the past {weeks} weeks, by more than a meaningful amount.",
            zhHans: "{feature} {weeks} 周累计走高，幅度超过了有意义的门槛。"
        )
        /// 夜间 HRV 走低、同窗没有可指名的步数 / TST 发现时，四要素之三给常见的日常因素（规格 7.4「协变量或常见外因」；
        /// 与急性通知列常见日常原因同一做法，不下判断）。R-F2 同步进规格 7.4。
        static let hrvEveryday = LocalizedCopy(
            en: "It often moves with sleep, stress, alcohol and training load.",
            zhHans: "它常随睡眠、压力、饮酒和训练量起伏。"
        )
        static let covariate = LocalizedCopy(
            en: "Your {feature} also declined over the same period, which may be related.",
            zhHans: "同期{feature}也在下降，可能有关。"
        )
        static let oneThing = LocalizedCopy(en: "One thing this week: {action}", zhHans: "这周的一件事：{action}")
    }

    // MARK: - 私有

    private static func acute(_ facts: NotificationFacts, language: CopyLanguage) -> (title: String, body: String) {
        let nights = facts.consecutiveNights ?? EngineParameters.CUSUM.redConfirmationNights
        let everyday = Acute.everydayReasons.text(language)
        var sentences = [Acute.change.text(language, ["nights": String(nights)])]
        switch facts.cause {
        case .label(let label):
            sentences.append(Acute.labelCause.text(language, ["cause": labelName(label).text(language), "everyday": everyday]))
        case .covariate(let key):
            sentences.append(Acute.covariateCause.text(language, ["feature": featureName(key).text(language), "everyday": everyday]))
        case .commonExternal, nil:
            sentences.append(Acute.commonCause.text(language, ["everyday": everyday]))
        }
        sentences.append(Acute.oneThing.text(language))
        return (Acute.title.text(language), sentences.joined(separator: separator(language)))
    }

    private static func weekly(_ facts: NotificationFacts, language: CopyLanguage) -> (title: String, body: String) {
        let action = facts.weeklyActionText(language)
        guard let key = facts.featureKey else {
            return (Weekly.actionTitle.text(language), action ?? Weekly.fallbackAction.text(language))
        }
        let weeks = facts.windowWeeks ?? AppCoreConstants.Weekly.windowWeeks
        let feature = FeatureKey(rawValue: key)
        let directional = feature.map(directionalFeatures.contains) ?? false
        let worsening = facts.worsening != false
        // 走低 / 走高按真实方向（阶段 7 Task 18）：高为好的特征（HRV、心率恢复）变差是走低，低为好的（步行心率）变差是走高。
        let higherIsBetter = feature.flatMap(EngineParameters.LongTerm.higherIsBetter) ?? true
        let change = switch (directional, worsening) {
        case (true, _): worsening == higherIsBetter ? Weekly.lower : Weekly.higher
        case (false, true): Weekly.worse
        case (false, false): Weekly.better
        }
        var sentences = [change.text(language, ["feature": featureName(key).text(language), "weeks": String(weeks)])]
        if case .covariate(let covariate) = facts.cause {
            sentences.append(Weekly.covariate.text(language, ["feature": featureName(covariate).text(language)]))
        } else if feature == .lnRMSSD, worsening, facts.layer == .longTerm {
            sentences.append(Weekly.hrvEveryday.text(language))
        }
        if let action {
            sentences.append(Weekly.oneThing.text(language, ["action": action]))
        }
        return (Weekly.title.text(language), sentences.joined(separator: separator(language)))
    }

    /// 周报用「走低 / 走高」而不是「变差 / 变好」的特征（裁定 R-F2）：夜间心率变异性；阶段 7 Task 18 加两个心肺通道（计划「与 HRV 同一处理」）。
    /// 夜间 HRV 走低时没有指名的协变量就补一句常见日常因素（只对 HRV）。
    static let directionalFeatures: Set<FeatureKey> = [.lnRMSSD, .walkingHeartRate, .heartRateRecovery]

    /// 句间：英文一个空格，中文句号已在句内、不加空格。
    private static func separator(_ language: CopyLanguage) -> String {
        language == .en ? " " : ""
    }

    static func labelName(_ rawValue: String) -> LocalizedCopy {
        switch ContextLabel(rawValue: rawValue) {
        case .training: LocalizedCopy(en: "hard training in the past day or two", zhHans: "前一两天的大强度训练")
        case .late: LocalizedCopy(en: "a later bedtime than usual last night", zhHans: "昨晚比平常晚睡")
        case .weekend: LocalizedCopy(en: "a weekend schedule", zhHans: "周末作息")
        case .travel: LocalizedCopy(en: "travel and jet lag", zhHans: "旅行与时差")
        case .luteal: LocalizedCopy(en: "the luteal phase of your cycle", zhHans: "月经周期的黄体期")
        case .exogenous: LocalizedCopy(en: "a one-night outside factor, such as alcohol", zhHans: "单夜外因（如饮酒）")
        case .transientImmune: LocalizedCopy(en: "a short-lived immune response, such as after a vaccine", zhHans: "短暂的免疫反应（如疫苗）")
        case .altitude: LocalizedCopy(en: "being at high altitude", zhHans: "在高原")
        case .clockShift: LocalizedCopy(en: "a clock change, such as daylight saving time", zhHans: "时钟拨动（如夏令时）")
        case .feelingUnwell: LocalizedCopy(en: "feeling unwell, as you marked", zhHans: "你标了身体不适")
        case nil: LocalizedCopy(en: "a change in routine", zhHans: "作息变化")
        }
    }

    /// 特征的说法。英文不写「VO2 max」（带数字）：用 Apple 健康的叫法 cardio fitness。
    static func featureName(_ rawValue: String) -> LocalizedCopy {
        switch FeatureKey(rawValue: rawValue) {
        case .lnRMSSD: LocalizedCopy(en: "overnight heart rate variability", zhHans: "夜间心率变异性")
        case .sleepRHR: LocalizedCopy(en: "sleeping resting heart rate", zhHans: "睡眠静息心率")
        case .respiratoryRate: LocalizedCopy(en: "overnight respiratory rate", zhHans: "夜间呼吸率")
        case .skinTemp: LocalizedCopy(en: "skin temperature", zhHans: "皮温")
        case .spo2: LocalizedCopy(en: "blood oxygen", zhHans: "血氧")
        case .vo2Max: LocalizedCopy(en: "cardio fitness", zhHans: "最大摄氧量")
        case .walkingSpeed: LocalizedCopy(en: "walking speed", zhHans: "步速")
        case .steps: LocalizedCopy(en: "step count", zhHans: "步数")
        case .standHours: LocalizedCopy(en: "stand hours", zhHans: "站立时长")
        case .sleepOnsetShift: LocalizedCopy(en: "sleep schedule regularity", zhHans: "作息的规律程度")
        case .totalSleepTime: LocalizedCopy(en: "sleep duration", zhHans: "睡眠时长")
        case .walkingHeartRate: LocalizedCopy(en: "walking heart rate", zhHans: "步行心率")
        case .heartRateRecovery: LocalizedCopy(en: "heart rate recovery", zhHans: "心率恢复")
        case nil: LocalizedCopy(en: "this measure", zhHans: "这项指标")
        }
    }
}
