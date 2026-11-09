import Foundation
import ModelEngine

/// 一个合成用户：特质 + 逐夜生活计划 + 月经周期。引擎要的档案与月经锚点由它派生，与 app 的组合根同一规则：
/// 年龄取整年（承接清单第 5 条）、有经期记录才给中位周期与锚点（规格 5.1）。
public struct SyntheticUser: Sendable, Equatable {
    public let traits: UserTraits
    public let nights: [NightPlan]
    /// 全部月经周期（激素避孕为撤退性出血间隔；含回放开始前的一个，保证第 0 夜就有相位）；男性为空。
    public let cycles: [MenstrualCycle]
    /// The realism variant this person was built for (`RealismModel.apply`, TS-6 preregistration); nil for the production person.
    /// It carries what `PhysiologyModel` and `AppleReadingModel` read beyond the traits and plans: G5's sleep rule and short
    /// nights, G1's Apple wear, G2's Apple device-noise tails, the Apple device-noise settings and whether wear is forced around
    /// injected clusters.
    public let realism: RealismOverlay?

    public init(traits: UserTraits, nights: [NightPlan], cycles: [MenstrualCycle], realism: RealismOverlay? = nil) {
        self.traits = traits
        self.nights = nights
        self.cycles = cycles
        self.realism = realism
    }

    /// 经期第一天的当地日序号（含回放开始前的一次）。
    public var periodStartDayNumbers: [Int] {
        cycles.map { traits.firstNightDayNumber + $0.start }
    }

    /// 每个月经周期的实际长度，天；男性为空。
    public var cycleLengths: [Int] {
        cycles.map(\.length)
    }

    /// 实际周期长度的中位数（偶数个取下中位），HealthKit 有记录时组合根会填的值。激素避孕的有记录者是撤退性出血的间隔（28）。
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

    /// 全知锚点（阶段 6 人群的口径）：一开始就知道全部经期起点。经期起点取家庭时区（含夏令时）当地日零点，
    /// 与 `HealthKitSource` 按当地日归一同一约定。阶段 7 人群的引擎拿逐日锚点（`anchorSchedule`），这个只留给对照与测试。
    public var anchor: MenstrualAnchor? {
        guard traits.menstrual?.isTracked == true, let median = medianCycleLength else { return nil }
        return MenstrualAnchor(
            periodStarts: periodStartDayNumbers.map { periodStartDate(dayNumber: $0) }, cycleLengthDays: Double(median)
        )
    }

    /// 引擎逐日拿到的锚点：阶段 6 人群恒为全知锚点；阶段 7 人群按「截至那天已登记、且在 HealthKit 180 天回看之内的起点」。
    public var anchorSchedule: AnchorSchedule {
        switch traits.population {
        case .phase6:
            return .fixed(anchor)
        case .phase7:
            guard traits.menstrual?.isTracked == true, let median = medianCycleLength else { return .fixed(nil) }
            let logged = cycles.compactMap { cycle -> AnchorSchedule.LoggedStart? in
                guard let delay = cycle.logDelayDays else { return nil }
                let startDay = traits.firstNightDayNumber + cycle.start
                return AnchorSchedule.LoggedStart(
                    startDayNumber: startDay, loggedDayNumber: startDay + delay, date: periodStartDate(dayNumber: startDay)
                )
            }
            return .asLogged(starts: logged, cycleLengthDays: Double(median))
        }
    }

    /// 经期起点（当地日序号）→ 家庭时区（含夏令时）的当地日零点。
    func periodStartDate(dayNumber: Int) -> Date {
        let calendar = Calendar.deterministic(offset: 0)
        let date = CivilDate(dayNumber: dayNumber, calendar: calendar)
        let dst = traits.observesDST && date.isNorthernDST ? 1 : 0
        let offset = (traits.homeOffsetHours + dst) * 3600
        return Date(timeIntervalSince1970: TimeInterval(dayNumber * 86_400 - offset))
    }

    /// 第 `night` 夜的真实周期相位（男性与激素避孕恒为 `unknown`）。
    public func cyclePhase(night: Int) -> CyclePhase {
        CyclePhase.of(night: night, cycles: cycles)
    }

    /// 由特质抽出完整用户（阶段 A）。
    public static func generate(
        populationSeed: UInt64, userIndex: Int, dayRange: ClosedRange<Int>, population: ReplayPopulation = .phase7
    ) -> SyntheticUser {
        LifePlanner.plan(UserTraits.sample(
            populationSeed: populationSeed, userIndex: userIndex, dayRange: dayRange, population: population
        ))
    }
}
