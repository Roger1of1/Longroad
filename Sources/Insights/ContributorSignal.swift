import Foundation

/// 贡献因素的信号（R-P7-29：只引用测到或记下的；WHOOP 的 Recovery / Strain / 睡眠表现分不在这里）。rawValue 是契约。
public enum ContributorSignal: String, Sendable, Codable, CaseIterable {
    case hrvWeek
    case sleepingHeartRate
    case sleepVersusNeed
    case bedtime
    case priorDayLoad
    case respiratoryRate
    case skinTemperature
    case feelCheckIn
    case feelingUnwellTag
    case loggedAlcohol
    case loggedLateCaffeine
    case travel
    case altitude
    case clockShift
}
