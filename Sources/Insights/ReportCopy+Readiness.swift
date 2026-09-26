import Foundation
import VitalsCore

/// 准备度解释的句子（计划 Task 20，裁定 R-P7-29）：「你的 {signal} 为 {value}，你的范围是 {low}–{high}」式——详情层允许数字，数字只来自
/// 占位符（`ReportRenderer.contributorLines` 按单位格式化）；记下的与标签只陈述记了什么，不推测（「可能喝了酒」一类不出现）。
extension ReportCopy {

    /// 测到的信号：`{value}` 今天的值，`{low}` / `{high}` 个人范围。前一天负荷只说上沿（范围的下沿是对称出来的，没有意义）。
    public static func contributorMeasured(_ signal: ContributorSignal) -> LocalizedCopy? {
        switch signal {
        case .hrvWeek:
            LocalizedCopy(
                en: "Your HRV this past week averaged {value} ms; your range is {low}–{high} ms",
                zhHans: "你近一周的 HRV 平均 {value} 毫秒，你的范围是 {low}–{high} 毫秒"
            )
        case .sleepingHeartRate:
            LocalizedCopy(
                en: "Your sleeping heart rate was {value} bpm; your range is {low}–{high} bpm",
                zhHans: "你睡眠时的心率是每分钟 {value} 次，你的范围是 {low}–{high} 次"
            )
        case .sleepVersusNeed:
            LocalizedCopy(
                en: "You slept {value} h; your need is {low}–{high} h",
                zhHans: "你睡了 {value} 小时，你需要 {low}–{high} 小时"
            )
        case .bedtime:
            LocalizedCopy(
                en: "You fell asleep at {value}; you usually fall asleep between {low} and {high}",
                zhHans: "你 {value} 入睡，平时在 {low} 到 {high} 之间"
            )
        case .priorDayLoad:
            LocalizedCopy(
                en: "Yesterday's load was {value}; your usual load tops out around {high}",
                zhHans: "昨天的负荷是 {value}，你平常的负荷大约到 {high}"
            )
        case .respiratoryRate:
            LocalizedCopy(
                en: "Your breathing rate was {value} per minute; your range is {low}–{high}",
                zhHans: "你的呼吸是每分钟 {value} 次，你的范围是 {low}–{high} 次"
            )
        case .skinTemperature:
            LocalizedCopy(
                en: "Your skin temperature was {value} °C from your usual; your range is {low} to {high} °C",
                zhHans: "你的皮温比平时偏了 {value} °C，你的范围是 {low} 到 {high} °C"
            )
        case .feelCheckIn, .feelingUnwellTag, .loggedAlcohol, .loggedLateCaffeine, .travel, .altitude, .clockShift:
            nil
        }
    }

    /// 记下的与标签：只陈述记了什么。
    public static func contributorLogged(_ signal: ContributorSignal) -> LocalizedCopy? {
        switch signal {
        case .feelCheckIn: LocalizedCopy(en: "You noted you weren't feeling your best", zhHans: "你打卡时说状态不太好")
        case .feelingUnwellTag: LocalizedCopy(en: "You marked yourself as feeling unwell", zhHans: "你标记了身体不适")
        case .loggedAlcohol: LocalizedCopy(en: "You logged alcohol last night", zhHans: "你记下了昨晚喝了酒")
        case .loggedLateCaffeine: LocalizedCopy(en: "You logged caffeine late in the day", zhHans: "你记下了晚上喝过咖啡因")
        case .travel: LocalizedCopy(en: "You're traveling", zhHans: "你在出行")
        case .altitude: LocalizedCopy(en: "You're at a higher altitude than usual", zhHans: "你在比平时高的海拔")
        case .clockShift: LocalizedCopy(en: "Your clock changed recently", zhHans: "最近调过时钟")
        case .hrvWeek, .sleepingHeartRate, .sleepVersusNeed, .bedtime, .priorDayLoad, .respiratoryRate, .skinTemperature: nil
        }
    }

    /// Steady 日「值得注意」的引子（不作解释）。
    public static let readinessWorthNoting = LocalizedCopy(en: "Worth noting", zhHans: "值得注意")

    /// 目录（T20）。
    public static let readinessCatalog: [CopyEntry] = ContributorSignal.allCases.compactMap { signal in
        (contributorMeasured(signal) ?? contributorLogged(signal)).map { CopyEntry("contributor." + signal.rawValue, $0) }
    } + [CopyEntry("readiness.worthNoting", readinessWorthNoting)]
}
