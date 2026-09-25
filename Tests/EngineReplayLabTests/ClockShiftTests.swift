import Foundation
import ModelEngine
import Testing
@testable import EngineReplayLab

/// 夏令时切换（阶段 7 Task 2）。
@Suite("ClockShift：只在切换后的夜、只对 observesDST 的用户")
struct ClockShiftTests {

    @Test("夏令时：只在切换后的夜、只对 observesDST 的用户；春季 3–5 夜少睡、HRV 低、RHR 高，秋季那一夜多睡")
    func onlyAfterSwitchesForDSTUsers() {
        let calendar = Calendar.deterministic(offset: 0)
        var springSegments = 0
        var dstUsers = 0
        for index in 0..<16 {
            let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: index, dayRange: 800...800)
            let shift = ClockShift.generate(user: user)
            let affected = Set(shift.springSegments.flatMap { Array($0) } + shift.autumnNights)
            for night in user.nights.indices where !affected.contains(night) {
                #expect(shift.totalSleepMinutes[night] == 0 && shift.lnRMSSD[night] == 0 && shift.restingHeartRate[night] == 0)
            }
            guard user.traits.observesDST else {
                #expect(affected.isEmpty)
                continue
            }
            dstUsers += 1
            #expect(!shift.springSegments.isEmpty && !shift.autumnNights.isEmpty)
            for segment in shift.springSegments {
                springSegments += 1
                let first = segment.lowerBound
                let isDST = CivilDate(dayNumber: user.nights[first].dayNumber, calendar: calendar).isNorthernDST
                let wasDST = CivilDate(dayNumber: user.nights[first].dayNumber - 1, calendar: calendar).isNorthernDST
                #expect(isDST && !wasDST)
                #expect((3...5).contains(segment.count) || segment.upperBound == user.nights.count - 1)
                for night in segment {
                    #expect(shift.totalSleepMinutes[night] <= -10 && shift.totalSleepMinutes[night] > -40)
                    #expect(shift.lnRMSSD[night] < 0 && shift.restingHeartRate[night] >= 0.5)
                }
            }
            for night in shift.autumnNights {
                #expect(!CivilDate(dayNumber: user.nights[night].dayNumber, calendar: calendar).isNorthernDST)
                #expect(CivilDate(dayNumber: user.nights[night].dayNumber - 1, calendar: calendar).isNorthernDST)
                #expect(shift.totalSleepMinutes[night] >= 0 && shift.lnRMSSD[night] == 0 && shift.restingHeartRate[night] == 0)
            }
        }
        #expect(dstUsers > 0 && springSegments >= dstUsers)
        // 阶段 6 人群没有这一成分。
        let legacy = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: 2, dayRange: 800...800, population: .phase6)
        #expect(ClockShift.generate(user: legacy).springSegments.isEmpty && LifestyleNightEffects.of(user: legacy) == nil)
    }
}
