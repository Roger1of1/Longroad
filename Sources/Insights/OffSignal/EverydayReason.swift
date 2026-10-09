import Foundation

/// 常见的日常原因（只列测到或记下的；B3）。文案一律 common everyday reasons / 常见的日常原因，不点病名。rawValue 是契约。
public enum EverydayReason: String, Sendable, Codable, CaseIterable {
    case travel
    case altitude
    case clockShift
    case lateWorkout
    case hardTrainingDay
    case warmNight
    case lateBedtime
    case loggedAlcohol
    case lutealPhase
}
