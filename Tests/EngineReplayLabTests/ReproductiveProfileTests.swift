import Foundation
import ModelEngine
import Testing
@testable import EngineReplayLab

/// 生殖档案与登记行为（阶段 7 Task 1）：激素避孕没有黄体生理、撤退性出血每 28 天；晚登记与漏登按「当时已登记」逐日进锚点。
@Suite("ReproductiveProfile：激素避孕、晚登记、漏登")
struct ReproductiveProfileTests {

    private static let seed: UInt64 = 20_260_923

    /// 种子 20260923 里满足条件的前几名女性（阶段 7 人群）。
    private static func women(where predicate: (SyntheticUser) -> Bool, count: Int = 1) -> [SyntheticUser] {
        var found: [SyntheticUser] = []
        var index = 0
        while found.count < count, index < 80 {
            let user = SyntheticUser.generate(populationSeed: seed, userIndex: index, dayRange: 600...600)
            if user.traits.reproductive != nil, predicate(user) { found.append(user) }
            index += 1
        }
        return found
    }

    @Test("激素避孕：没有黄体效应、登记的「经期」每 28 天一次")
    func hormonalContraceptionHasNoLutealPhysiology() throws {
        let users = Self.women(where: { $0.traits.reproductive?.kind == .hormonalContraception && $0.traits.menstrual?.isTracked == true })
        let user = try #require(users.first)
        #expect(user.traits.recordStatus == .femaleHormonal)
        #expect(user.nights.allSatisfy { $0.lutealWeight == 0 })
        #expect((0..<user.nights.count).allSatisfy { user.cyclePhase(night: $0) == .unknown })
        #expect(user.cycles.allSatisfy { $0.length == 28 && !$0.isOvulatory })
        guard case .asLogged(let starts, let length) = user.anchorSchedule else {
            Issue.record("有记录的激素避孕用户应拿逐日锚点")
            return
        }
        #expect(length == 28 && user.profile.menstrualCycleLengthDays == 28)
        let logged = starts.map(\.startDayNumber)
        #expect(logged.count >= 15)
        #expect(zip(logged, logged.dropFirst()).allSatisfy { ($1 - $0) % 28 == 0 && $1 > $0 })
        // 人群比例：约四分之一的女性激素避孕（种子 20260923 的前 80 人里）。
        let women = (0..<80).map { SyntheticUser.generate(populationSeed: Self.seed, userIndex: $0, dayRange: 100...100) }
            .compactMap(\.traits.reproductive)
        let share = Double(women.filter { $0.kind == .hormonalContraception }.count) / Double(women.count)
        #expect(share > 0.1 && share < 0.45)
    }

    @Test("晚登记：第 t 天的锚点只含 t 之前已登记的起点")
    func lateLoggedStartsAppearOnlyAfterLogging() throws {
        let users = Self.women(where: { user in
            user.traits.menstrual?.isTracked == true && user.cycles.contains { ($0.logDelayDays ?? 0) >= 2 && $0.start > 200 }
        })
        let user = try #require(users.first)
        let schedule = user.anchorSchedule
        #expect(!schedule.isFixed)
        let cycle = try #require(user.cycles.first { ($0.logDelayDays ?? 0) >= 2 && $0.start > 200 })
        let delay = try #require(cycle.logDelayDays)
        let startDay = user.traits.firstNightDayNumber + cycle.start
        let startDate = user.periodStartDate(dayNumber: startDay)
        // 登记当天的清晨运行还看不到，登记后的第一个清晨才看得到。
        for runDay in (startDay - 2)...(startDay + delay) {
            #expect(schedule.anchor(runDayNumber: runDay)?.periodStarts.contains(startDate) == false, "运行日 \(runDay)")
        }
        #expect(schedule.anchor(runDayNumber: startDay + delay + 1)?.periodStarts.contains(startDate) == true)
        // 一般规则：每一天锚点里的起点都是运行日之前登记的、且在 180 天回看之内。
        guard case .asLogged(let starts, _) = schedule else { return }
        let byDate = Dictionary(uniqueKeysWithValues: starts.map { ($0.date, $0) })
        for night in stride(from: 0, to: user.nights.count, by: 7) {
            let runDay = user.nights[night].dayNumber + 1
            for date in schedule.anchor(night: night, nights: user.nights)?.periodStarts ?? [] {
                let start = try #require(byDate[date])
                #expect(start.loggedDayNumber <= runDay - 1)
                #expect(start.startDayNumber >= runDay - AnchorSchedule.lookbackDays)
            }
        }
    }

    @Test("漏登的周期不出现在任何一天的锚点里")
    func missedCyclesNeverEnterTheAnchor() throws {
        let users = Self.women(where: { user in
            user.traits.menstrual?.isTracked == true && user.cycles.contains { $0.logDelayDays == nil && $0.start >= 0 }
        })
        let user = try #require(users.first)
        let missed = user.cycles.filter { $0.logDelayDays == nil }
            .map { user.periodStartDate(dayNumber: user.traits.firstNightDayNumber + $0.start) }
        #expect(!missed.isEmpty)
        for night in user.nights.indices {
            let starts = Set(user.anchorSchedule.anchor(night: night, nights: user.nights)?.periodStarts ?? [])
            #expect(starts.isDisjoint(with: missed))
        }
        // 不记经期的女性没有锚点。
        let untrackedWomen = Self.women(where: { $0.traits.menstrual?.isTracked == false })
        let untracked = try #require(untrackedWomen.first)
        #expect(untracked.anchorSchedule == .fixed(nil))
    }
}
