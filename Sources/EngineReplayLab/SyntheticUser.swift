import Foundation
import ModelEngine

/// 一个合成用户：特质 + 逐夜生活计划 + 经期起点。引擎要的档案与月经锚点由它派生，与 app 的组合根同一规则：
/// 年龄取整年（承接清单第 5 条）、有经期记录才给中位周期与锚点（规格 5.1）。
public struct SyntheticUser: Sendable, Equatable {
    public let traits: UserTraits
    public let nights: [NightPlan]
    /// 经期第一天的当地日序号（含回放开始前的一次，保证第 0 夜就有相位）。
    public let periodStartDayNumbers: [Int]
    /// 每个月经周期的实际长度，天；男性为空。
    public let cycleLengths: [Int]

    public init(traits: UserTraits, nights: [NightPlan], periodStartDayNumbers: [Int], cycleLengths: [Int]) {
        self.traits = traits
        self.nights = nights
        self.periodStartDayNumbers = periodStartDayNumbers
        self.cycleLengths = cycleLengths
    }

    /// 实际周期长度的中位数（偶数个取下中位），HealthKit 有记录时组合根会填的值。
    public var medianCycleLength: Int? {
        guard !cycleLengths.isEmpty else { return nil }
        let sorted = cycleLengths.sorted()
        return sorted[(sorted.count - 1) / 2]
    }

    /// 引擎档案。无经期记录的女性不填周期长度（规格 5.1「无记录则不加」）。
    public var profile: UserProfile {
        let tracked = traits.menstrual?.isTracked ?? false
        return UserProfile(
            sex: traits.sex,
            ageYears: Double(traits.ageYears),
            isRegularlyTrained: traits.isRegularlyTrained,
            menstrualCycleLengthDays: tracked ? medianCycleLength.map(Double.init) : nil
        )
    }

    /// 月经锚点：经期起点取家庭时区（含夏令时）当地日零点，与 `HealthKitSource` 按当地日归一同一约定。
    public var anchor: MenstrualAnchor? {
        guard traits.menstrual?.isTracked == true, let median = medianCycleLength else { return nil }
        let calendar = Calendar.deterministic(offset: 0)
        let starts = periodStartDayNumbers.map { dayNumber -> Date in
            let date = CivilDate(dayNumber: dayNumber, calendar: calendar)
            let dst = traits.observesDST && date.isNorthernDST ? 1 : 0
            let offset = (traits.homeOffsetHours + dst) * 3600
            return Date(timeIntervalSince1970: TimeInterval(dayNumber * 86_400 - offset))
        }
        return MenstrualAnchor(periodStarts: starts, cycleLengthDays: Double(median))
    }

    /// 由特质抽出完整用户（阶段 A）。
    public static func generate(populationSeed: UInt64, userIndex: Int, dayRange: ClosedRange<Int>) -> SyntheticUser {
        LifePlanner.plan(UserTraits.sample(populationSeed: populationSeed, userIndex: userIndex, dayRange: dayRange))
    }
}
