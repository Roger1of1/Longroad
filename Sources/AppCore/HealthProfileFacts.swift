import Foundation
import ModelEngine

/// 从 HealthKit 读到的档案三项（性别、生日、经期中位间隔）与轮椅使用。组合根每次读档案时记下，设置页与首启引导显示它；
/// 设置改了要重建引擎时用它重新合成 `UserProfile`，不必再读一次 HealthKit。
///
/// 阶段 6 Task 1：由 app target 迁入 AppCore（`public`），呈现层（`AppPresentation` 的 `HealthAccessPort`）与测试都要用它；
/// 字段与 `Equatable` 语义不变。
public struct HealthProfileFacts: Sendable, Equatable {
    /// nil = 健康 app 里没填，或未授权。
    public let sex: Sex?
    /// nil = 健康 app 里没填，或未授权。
    public let dateOfBirth: DateComponents?
    /// 经期中位间隔（天）；nil = 没有经期记录（周期项不建模，规格 16 第 14 条）。
    public let menstrualCycleLengthDays: Double?
    /// 健康 app 里的轮椅使用（阶段 7 Task 4）：nil = 没设置、未授权或读失败。不进 `UserProfile`（引擎不读），T7 的身体年龄经
    /// `UserProfileBuilder.usesWheelchair` 解读后才用。
    public let usesWheelchair: Bool?

    /// `usesWheelchair` 放在最后且缺省 nil：阶段 7 之前的调用点不必改。
    public init(sex: Sex?, dateOfBirth: DateComponents?, menstrualCycleLengthDays: Double?, usesWheelchair: Bool? = nil) {
        self.sex = sex
        self.dateOfBirth = dateOfBirth
        self.menstrualCycleLengthDays = menstrualCycleLengthDays
        self.usesWheelchair = usesWheelchair
    }
}
