import Foundation
import VitalsCore

/// 「有点不对劲」的句子（计划 Task 21，裁定 R-P7-28、R-P7-E45）：只说信号和平时不一样，不说是什么（wellness 表）；日常原因只陈述
/// 测到或记下的，不推测。
extension ReportCopy {

    public static let offSignalPossible = LocalizedCopy(
        en: "Your overnight signals look a little different from usual",
        zhHans: "夜里的身体信号和平时有点不一样"
    )
    public static let offSignalLikely = LocalizedCopy(
        en: "Your overnight signals have looked different from usual for a few nights; this is the kind of change the alerts watch for",
        zhHans: "这几晚的身体信号都和平时不一样，提醒关注的正是这种变化"
    )

    /// 一条测到或记下的日常原因。
    public static func everydayReason(_ reason: EverydayReason) -> LocalizedCopy {
        switch reason {
        case .travel: LocalizedCopy(en: "You're traveling", zhHans: "你在出行")
        case .altitude: LocalizedCopy(en: "You're at a higher altitude than usual", zhHans: "你在比平时高的海拔")
        case .clockShift: LocalizedCopy(en: "Your clock changed recently", zhHans: "最近调过时钟")
        case .lateWorkout: LocalizedCopy(en: "You worked out within a few hours of bedtime", zhHans: "睡前几小时内运动过")
        case .hardTrainingDay: LocalizedCopy(en: "You trained hard yesterday", zhHans: "昨天训练量大")
        case .warmNight: LocalizedCopy(en: "Your night looked warm", zhHans: "夜里偏热")
        case .lateBedtime: LocalizedCopy(en: "You went to bed later than usual", zhHans: "比平时睡得晚")
        case .loggedAlcohol: LocalizedCopy(en: "You logged alcohol", zhHans: "你记下了饮酒")
        case .lutealPhase: LocalizedCopy(en: "You're in the second half of your cycle", zhHans: "你在周期的后半段")
        }
    }

    /// 目录（T21）。
    public static let offSignalCatalog: [CopyEntry] = [
        CopyEntry("offsignal.possible", offSignalPossible),
        CopyEntry("offsignal.likely", offSignalLikely),
    ] + EverydayReason.allCases.map { CopyEntry("offsignal.reason." + $0.rawValue, everydayReason($0)) }
}
