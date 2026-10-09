import Foundation

/// 关联里的行为（B6）。rawValue 是契约。
public enum BehaviorKey: String, Sendable, Codable, CaseIterable {
    case highStepDay
    case workoutDay
    case lateWorkout
    case lateBedtime
    case shortSleep
    case hardTrainingDay
    case napDay
    case loggedAlcohol
    case loggedLateCaffeine
}
