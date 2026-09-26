import Foundation
import VitalsCore

extension ReportCopy {
    // MARK: - 行为关联（B6；Task 24 先放行为的说法——周报第五句「试一试」要用，Task 25 加关联的句子）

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

    /// 行为的说法加进目录的条目。
    public static let associationBehaviorCatalog: [CopyEntry] = BehaviorKey.allCases.map {
        CopyEntry("association.behavior." + $0.rawValue, behaviorName($0))
    }
}
