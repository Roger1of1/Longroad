import AppCore
import Foundation

/// 档案事实的显示判定（规格 10.6「设置页」档案；`ProfileFactRows`，设置的「You」页与引导的档案一步共用）：性别、出生年份、经期建模说明，只读——
/// 它们来自健康 app，这里不另存一份（两份会各说各话）。
///
/// 三种状态要分清：**还没读过**（`facts == nil`，HealthKit 没读到或锁屏）不能说成「没填」——那会让人去健康 app 找一个其实已经填了的项；
/// **读过没填**才给「在健康 app 填写」的去处。经期：有记录才建模（规格 16 第 14 条），没有开关；男性不显示这一行。
/// 模型不出字：视图把这些枚举 `switch` 成 `settings.profile.*` 的键。
public struct ProfileFactsDisplay: Sendable, Equatable {

    /// 一项档案事实。
    public enum Fact<Value: Sendable & Equatable>: Sendable, Equatable {
        /// 还没读过健康 app 的档案。
        case notRead
        /// 读过，健康 app 里没填。
        case missing
        case value(Value)
    }

    /// 健康 app 的生理性别（`ModelEngine.Sex` 的两个值；呈现层不依赖 ModelEngine，在这里另起名字）。
    public enum BiologicalSex: Sendable, Equatable {
        case female
        case male
    }

    /// 经期建模的说明。
    public enum CycleModeling: Sendable, Equatable {
        case notRead
        /// 没有经期记录：周期项不建模。
        case notModeled
        /// 按健康 app 的记录建模。
        case modeled
    }

    public let sex: Fact<BiologicalSex>
    public let birthYear: Fact<Int>
    public let cycle: CycleModeling

    public init(facts: HealthProfileFacts?) {
        guard let facts else {
            sex = .notRead
            birthYear = .notRead
            cycle = .notRead
            return
        }
        switch facts.sex {
        case .female?: sex = .value(.female)
        case .male?: sex = .value(.male)
        case nil: sex = .missing
        }
        if let year = facts.dateOfBirth?.year {
            birthYear = .value(year)
        } else {
            birthYear = .missing
        }
        cycle = facts.menstrualCycleLengthDays == nil ? .notModeled : .modeled
    }

    /// 经期一行显示与否：健康 app 里是男性时不显示（周期项只对女性建模）；没读过、没填时照常显示（说明还没读 / 没有记录）。
    public var showsCycle: Bool {
        sex != .value(.male)
    }

    /// 读过档案、但性别或出生年份没填：给「在健康 app 填写」的去处。
    public var needsHealthDetails: Bool {
        sex == .missing || birthYear == .missing
    }

    /// Neither detail is known. While Health is put off that is because nobody has answered for them yet, so the You page says "not read yet"
    /// and offers "Use my data"; with one of them known the person has answered before, and the page stays as it is.
    public var isEmpty: Bool {
        if case .value = sex { return false }
        if case .value = birthYear { return false }
        return true
    }
}
