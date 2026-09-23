import Foundation
import ModelEngine

/// 从 HealthKit 读到的档案三项（性别、生日、经期中位间隔）。组合根每次读档案时记下，设置页与首启引导显示它；
/// 设置改了要重建引擎时用它重新合成 `UserProfile`，不必再读一次 HealthKit。
struct HealthProfileFacts: Sendable, Equatable {
    /// nil = 健康 app 里没填，或未授权。
    let sex: Sex?
    /// nil = 健康 app 里没填，或未授权。
    let dateOfBirth: DateComponents?
    /// 经期中位间隔（天）；nil = 没有经期记录（周期项不建模，规格 16 第 14 条）。
    let menstrualCycleLengthDays: Double?
}
