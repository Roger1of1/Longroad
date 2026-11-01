import ActionEngine
import Foundation
import ModelEngine
import VitalsCore

/// 检测器通知的**占位**文案（规格 7.4 四要素；阶段 4 Task 12 规则 C）。定稿在 UI 阶段；这里只保证四要素都落进文字，且不出现
/// 禁用词（`ForbiddenList` 三张表：规格 7.4 / 8.5 的疾病、风险、死亡、应该、必须与统计术语，FDA 一般健康口径的病症名与诊疗动词）。
///
/// 两种语言（阶段 5 copy-en）：通知在主 app 调度时渲染（`NotificationCoordinator` 收组合根给的语言），记录里只存结构化的
/// `NotificationFacts`。急性通知按健康框架写（裁定 R-P5-A7，规格 7.4 同步）：标题说「这几晚显示身体负荷偏大」（decision 12, F12），
/// 列常见的日常原因（规格 7.1「文案：按 Apple 做法列出良性原因」），最后是四要素的「一件事」——今天放轻松（急性日动作集合只剩 D / E，
/// 规格 8.1）。不下任何判断、不提任何病症。数字只有「连续 N 晚」「N 周」（规格 7.4「有多确定」，裁定 R-P5-A9）。
///
/// Roger, 1 November 2026, decision 12 (the wellness wording audit): the acute text also names the secondary channel the gate
/// saw (F4), and a cluster's first push, only that one, ends with the health-professional line (F13). There is no blood pressure
/// prompt any more (F1).
public enum NotificationCopy {

    /// The text for these facts as a landing card shows them, and as any push but an acute cluster's first one reads: without
    /// the health-professional line (F13). A push renders its record (`render(_:language:)` with a `NotificationRecord`).
    public static func render(_ facts: NotificationFacts, language: CopyLanguage) -> (title: String, body: String) {
        render(facts, language: language, firstPushOfCluster: false)
    }

    /// A sent notification's text: an acute cluster's first push (`acuteInitial`) ends with the health-professional line (F13);
    /// an escalation (only in records from before decision 12) and the weekly summary do not. The push and the landing card of
    /// a record that no later night has updated (`NotificationLandingResolver`) both read it.
    public static func render(_ record: NotificationRecord, language: CopyLanguage) -> (title: String, body: String) {
        render(record.facts, language: language, firstPushOfCluster: record.kind == .acuteInitial)
    }

    /// R3 改写过的急性通知（`NotificationRevision`）点开时的标题与正文。Since decision 12 (F5) the text names no cause: it lists
    /// what short changes often follow instead of saying what this one was, so `label` (only TRANSIENT_IMMUNE today) no longer
    /// changes the words.
    public static func renderRevision(label: String, language: CopyLanguage) -> (title: String, body: String) {
        (Acute.revisedTitle.text(language), Acute.revisedBody.text(language))
    }

    /// 全部句子与名字（目录测试逐条核对两种语言齐全、占位符配对、禁用词、数字只来自占位符）；含「有用 / 无关」两个通知动作的标题。
    public static var catalog: [CopyEntry] {
        var entries: [CopyEntry] = [
            CopyEntry("notification.acute.title", Acute.title),
            CopyEntry("notification.acute.change", Acute.change),
            CopyEntry("notification.acute.secondaryChannel", Acute.secondaryChannel),
            CopyEntry("notification.acute.labelCause", Acute.labelCause),
            CopyEntry("notification.acute.covariateCause", Acute.covariateCause),
            CopyEntry("notification.acute.commonCause", Acute.commonCause),
            CopyEntry("notification.acute.everydayReasons", Acute.everydayReasons),
            CopyEntry("notification.acute.oneThing", Acute.oneThing),
            CopyEntry("notification.acute.healthProfessional", Acute.healthProfessional),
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
            CopyEntry("notification.feedback.useful", AppCoreConstants.Notification.usefulActionTitle),
            CopyEntry("notification.feedback.irrelevant", AppCoreConstants.Notification.irrelevantActionTitle),
        ]
        entries += ContextLabel.allCases.map { CopyEntry("notification.label.\($0.rawValue)", labelName($0.rawValue)) }
        entries.append(CopyEntry("notification.label.unknown", labelName("")))
        entries += FeatureKey.allCases.map { CopyEntry("notification.feature.\($0.rawValue)", featureName($0.rawValue)) }
        entries.append(CopyEntry("notification.feature.unknown", featureName("")))
        entries += secondaryChannels.compactMap { key in
            channelName(key.rawValue).map { CopyEntry("notification.channel.\(key.rawValue)", $0) }
        }
        return entries
    }

    // MARK: - 句子

    enum Acute {
        /// Decision 12, F12: the audit's alternative, in onboarding's words ("When your nights point to unusual strain"); "signs"
        /// echoed "signs and symptoms". Until 1 November 2026: "Your body is showing signs of strain" / 「身体出现了负荷信号」.
        static let title = LocalizedCopy(en: "Your nights point to extra strain", zhHans: "这几晚显示身体负荷偏大")
        static let change = LocalizedCopy(
            en: "Your sleeping resting heart rate has been above your usual range for {nights} nights in a row.",
            zhHans: "睡眠静息心率连续 {nights} 晚高于你平常的范围。"
        )
        /// Decision 12, F4: the secondary channel the confirmation layer's gate saw (spec 7.1: breathing rate or skin temperature
        /// above the person's range on the night or one of the two before it), after the sleeping heart rate sentence.
        /// `{channel}` is `channelName`.
        static let secondaryChannel = LocalizedCopy(
            en: "Your {channel} was also above your usual range.",
            zhHans: "{channel}也高于你平常的范围。"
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
        /// Decision 12, F11: a short night joins the list (the look-alike that moves several channels at once).
        static let everydayReasons = LocalizedCopy(
            en: "alcohol, a short night, travel, hard training, a recent vaccine, your menstrual cycle, a warm bedroom",
            zhHans: "饮酒、睡得少、旅行、大强度训练、疫苗、月经周期、卧室过热"
        )
        /// 四要素之四「一件事」（规格 7.4）：急性日只留 D / E（规格 8.1），字幕行不写（R-A4），这里说一次。
        static let oneThing = LocalizedCopy(en: "Take it easy today and rest well.", zhHans: "今天放轻松，好好休息。")
        /// Decision 12, F13: the one "a health professional can help" line FDA's wellness guidance allows, without naming a
        /// condition: on a cluster's first push only (and the landing card that repeats it), never on an escalation or a card
        /// update. Last, after the one thing.
        static let healthProfessional = LocalizedCopy(
            en: "If you feel unwell or this continues, a health professional can help.",
            zhHans: "如果你觉得不舒服，或这种情况持续，可以找医生或其他健康专业人员聊聊。"
        )
        /// R3 改写（规格 7.1：推送后第 3–4 夜全部通道回到带内，该簇改标 TRANSIENT_IMMUNE，通知历史改写）：点开已改写的急性通知时
        /// 落点卡片的标题与正文（不另推送，`renderRevision`）。Decision 12, F5: it no longer infers "a short-lived immune
        /// response", a cause the app cannot observe; it lists what such short changes often follow.
        static let revisedTitle = LocalizedCopy(en: "Update: a short change, now settled", zhHans: "更新：短暂的变化，已回稳")
        static let revisedBody = LocalizedCopy(
            en: "Your sleeping resting heart rate came back into your usual range within a few nights. "
                + "Short changes like this often follow a late night, a hard session, drinks or a recent vaccine. "
                + "The earlier alert no longer applies.",
            zhHans: "睡眠静息心率几晚之内就回到了你平常的范围。这样的短暂变化常见于晚睡、大强度训练、饮酒或刚打过疫苗之后。之前的提醒不再适用。"
        )
    }

    enum Weekly {
        static let actionTitle = LocalizedCopy(en: "One thing this week", zhHans: "本周的一件事")
        static let fallbackAction = LocalizedCopy(en: "Keep this week as usual.", zhHans: "这周照旧就好。")
        static let title = LocalizedCopy(en: "This week's change", zhHans: "本周变化")
        static let worse = LocalizedCopy(
            en: "Your {feature} has trended worse over the past {weeks} weeks, by more than a meaningful amount.",
            zhHans: "{feature} {weeks} 周累计变差，变化大于日常的起伏。"
        )
        static let better = LocalizedCopy(
            en: "Your {feature} has trended better over the past {weeks} weeks, by more than a meaningful amount.",
            zhHans: "{feature} {weeks} 周累计变好，变化大于日常的起伏。"
        )
        /// 走低 / 走高（裁定 R-F2，夜间 ln rMSSD）：HRV 的高低本身不是好坏，周报只陈述方向、不说「变差」，更温和；
        /// 与别的特征同一句式（规格 7.4）。用哪句由 `directionalFeatures` 决定。The Chinese ending says 「变化大于日常的起伏」 since
        /// decision 12 (F10): 「门槛」 read as a clinical threshold, and this is the person's own minimal important change.
        static let lower = LocalizedCopy(
            en: "Your {feature} has trended lower over the past {weeks} weeks, by more than a meaningful amount.",
            zhHans: "{feature} {weeks} 周累计走低，变化大于日常的起伏。"
        )
        static let higher = LocalizedCopy(
            en: "Your {feature} has trended higher over the past {weeks} weeks, by more than a meaningful amount.",
            zhHans: "{feature} {weeks} 周累计走高，变化大于日常的起伏。"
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

    private static func render(
        _ facts: NotificationFacts, language: CopyLanguage, firstPushOfCluster: Bool
    ) -> (title: String, body: String) {
        switch facts.layer {
        case .acute: acute(facts, language: language, firstPushOfCluster: firstPushOfCluster)
        case .longTerm, .behavior: weekly(facts, language: language)
        }
    }

    /// Change (sleeping heart rate, then the secondary channel when the record names one, F4), cause, one thing, and on a
    /// cluster's first push the health-professional line (F13).
    private static func acute(
        _ facts: NotificationFacts, language: CopyLanguage, firstPushOfCluster: Bool
    ) -> (title: String, body: String) {
        let nights = facts.consecutiveNights ?? EngineParameters.CUSUM.redConfirmationNights
        let everyday = Acute.everydayReasons.text(language)
        var sentences = [Acute.change.text(language, ["nights": String(nights)])]
        if let channel = facts.secondaryChannel.flatMap(channelName) {
            sentences.append(Acute.secondaryChannel.text(language, ["channel": channel.text(language)]))
        }
        switch facts.cause {
        case .label(let label):
            sentences.append(Acute.labelCause.text(language, ["cause": labelName(label).text(language), "everyday": everyday]))
        case .covariate(let key):
            sentences.append(Acute.covariateCause.text(language, ["feature": featureName(key).text(language), "everyday": everyday]))
        case .commonExternal, nil:
            sentences.append(Acute.commonCause.text(language, ["everyday": everyday]))
        }
        sentences.append(Acute.oneThing.text(language))
        if firstPushOfCluster {
            sentences.append(Acute.healthProfessional.text(language))
        }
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
        // Decision 12, F15: plain words, as the off-signal line says it (`offsignal.reason.lutealPhase`). Latent: LUTEAL is not
        // in `acuteCauseLabels`, so no push names it today.
        case .luteal: LocalizedCopy(en: "the second half of your cycle", zhHans: "周期的后半段")
        case .exogenous: LocalizedCopy(en: "a one-night outside factor, such as alcohol", zhHans: "单夜外因（如饮酒）")
        case .transientImmune: LocalizedCopy(en: "a short-lived immune response, such as after a vaccine", zhHans: "短暂的免疫反应（如疫苗）")
        case .altitude: LocalizedCopy(en: "being at high altitude", zhHans: "在高原")
        case .clockShift: LocalizedCopy(en: "a clock change, such as daylight saving time", zhHans: "时钟拨动（如夏令时）")
        case .feelingUnwell: LocalizedCopy(en: "feeling unwell, as you marked", zhHans: "你标了身体不适")
        case nil: LocalizedCopy(en: "a change in routine", zhHans: "作息变化")
        }
    }

    /// The secondary channels of the confirmation layer's gate (spec 7.1), the only values `NotificationFacts.secondaryChannel`
    /// takes.
    static let secondaryChannels: [FeatureKey] = [.respiratoryRate, .skinTemp]

    /// The channel's name in the secondary-channel sentence (decision 12, F4: "breathing rate" / 「呼吸率」, "skin temperature" /
    /// 「皮温」). nil for anything that is not a secondary channel, and the sentence is then left out.
    static func channelName(_ rawValue: String) -> LocalizedCopy? {
        switch FeatureKey(rawValue: rawValue) {
        case .respiratoryRate: LocalizedCopy(en: "breathing rate", zhHans: "呼吸率")
        case .skinTemp: LocalizedCopy(en: "skin temperature", zhHans: "皮温")
        default: nil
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
