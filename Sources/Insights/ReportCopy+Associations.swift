import Foundation
import VitalsCore

extension ReportCopy {
    // MARK: - 行为关联（B6；Task 24 放了行为的说法——周报第五句「试一试」要用；Task 25 加关联的句子，裁定 R-P7-31）
    //
    // 只说「在这些日子里，次夜的某个数平均高 / 低多少」，恒标「关联，未证实」；不出现「导致」「因为」一类因果词（`causalTerms`，只用于本目录）。

    /// 行为在句子里的说法（只说测到或记下的；「记下的」两项写明是你记的）。
    public static func behaviorName(_ behavior: BehaviorKey) -> LocalizedCopy {
        switch behavior {
        case .highStepDay: LocalizedCopy(en: "days with a lot more steps than usual", zhHans: "步数比平常多很多的日子")
        case .workoutDay: LocalizedCopy(en: "workout days", zhHans: "有锻炼的日子")
        case .lateWorkout: LocalizedCopy(en: "workouts close to bedtime", zhHans: "临睡前的锻炼")
        case .lateBedtime: LocalizedCopy(en: "later bedtimes", zhHans: "比平常晚睡")
        case .shortSleep: LocalizedCopy(en: "short nights", zhHans: "睡得少的夜")
        case .hardTrainingDay: LocalizedCopy(en: "hard training days", zhHans: "训练特别重的日子")
        case .napDay: LocalizedCopy(en: "naps", zhHans: "小睡")
        case .loggedAlcohol: LocalizedCopy(en: "the alcohol you logged", zhHans: "你记下的饮酒")
        case .loggedLateCaffeine: LocalizedCopy(en: "the late caffeine you logged", zhHans: "你记下的晚间咖啡因")
        }
    }

    /// 「在 {n} 个……的日子」里的那一段（行为日的说法）。
    public static func behaviorDays(_ behavior: BehaviorKey) -> LocalizedCopy {
        switch behavior {
        case .highStepDay: LocalizedCopy(en: "days with a lot more steps than usual", zhHans: "步数比平常多很多的日子")
        case .workoutDay: LocalizedCopy(en: "days with a workout", zhHans: "有锻炼的日子")
        case .lateWorkout: LocalizedCopy(en: "days with a workout close to bedtime", zhHans: "临睡前锻炼的日子")
        case .lateBedtime: LocalizedCopy(en: "days you went to bed later than usual", zhHans: "比平常晚睡的日子")
        case .shortSleep: LocalizedCopy(en: "days after a short night", zhHans: "前一夜睡得少的日子")
        case .hardTrainingDay: LocalizedCopy(en: "days with especially hard training", zhHans: "训练特别重的日子")
        case .napDay: LocalizedCopy(en: "days with a nap", zhHans: "有小睡的日子")
        case .loggedAlcohol: LocalizedCopy(en: "days you logged alcohol", zhHans: "你记了饮酒的日子")
        case .loggedLateCaffeine: LocalizedCopy(en: "days you logged late caffeine", zhHans: "你记了晚间咖啡因的日子")
        }
    }

    /// 结局的说法。
    public static func associationOutcome(_ outcome: AssociationOutcome) -> LocalizedCopy {
        switch outcome {
        case .nextNightHRV: LocalizedCopy(en: "overnight heart rate variability that night", zhHans: "当晚的夜间心率变异性")
        case .nextNightSleepingHeartRate: LocalizedCopy(en: "sleeping heart rate that night", zhHans: "当晚的睡眠静息心率")
        case .nextNightSleepDuration: LocalizedCopy(en: "sleep time that night", zhHans: "当晚的睡眠时长")
        case .nextMorningFeel: LocalizedCopy(en: "check-in the next morning", zhHans: "第二天早上的感觉打卡")
        }
    }

    public static let associationHigher = LocalizedCopy(
        en: "On the {days} {behaviorDays}, your {outcome} was {amount} higher on average",
        zhHans: "在 {days} 个{behaviorDays}，你{outcome}平均高 {amount}"
    )
    public static let associationLower = LocalizedCopy(
        en: "On the {days} {behaviorDays}, your {outcome} was {amount} lower on average",
        zhHans: "在 {days} 个{behaviorDays}，你{outcome}平均低 {amount}"
    )
    /// 标签（恒有）。
    public static let associationNotProven = LocalizedCopy(en: "Associated, not proven", zhHans: "关联，未证实")
    /// 共现（φ > 0.5）。
    public static let associationCoOccurs = LocalizedCopy(
        en: "{behavior} and {other} often happen on the same days, so the two can't be told apart here",
        zhHans: "{behavior}和{other}常在同一些日子出现，这里分不开"
    )
    /// 自我实验提议。
    public static let associationProposal = LocalizedCopy(
        en: "To check it, try {blocks} blocks of {length} days, switching between with and without, about {total} days in all",
        zhHans: "想验证的话，可以 {length} 天一块、有和没有交替来，共 {blocks} 块，大约 {total} 天"
    )

    /// 行为关联的文案不许出现的因果词（计划 Task 25 测试清单「新加的 causal 词表，只用于本目录」）。英文整词（含词组）不分大小写，中文子串。
    public static func causalTerms(_ language: CopyLanguage) -> [String] {
        switch language {
        case .en:
            [
                "cause", "causes", "caused", "causing", "because", "due to", "leads to", "led to", "results in", "resulted in",
                "makes you", "made you", "drives", "triggers", "affects", "effect", "effects", "impact", "impacts", "therefore",
            ]
        case .zhHans:
            ["导致", "因为", "造成", "引起", "使得", "由于", "所以", "影响", "引发", "害得"]
        }
    }

    /// 行为关联加进目录的条目（行为的两种说法、结局、句子、标签、共现、提议）。
    public static let associationBehaviorCatalog: [CopyEntry] = BehaviorKey.allCases.map {
        CopyEntry("association.behavior." + $0.rawValue, behaviorName($0))
    }
        + BehaviorKey.allCases.map { CopyEntry("association.behaviorDays." + $0.rawValue, behaviorDays($0)) }
        + AssociationOutcome.allCases.map { CopyEntry("association.outcome." + $0.rawValue, associationOutcome($0)) }
        + [
            CopyEntry("association.higher", associationHigher),
            CopyEntry("association.lower", associationLower),
            CopyEntry("association.notProven", associationNotProven),
            CopyEntry("association.coOccurs", associationCoOccurs),
            CopyEntry("association.proposal", associationProposal),
        ]
}
