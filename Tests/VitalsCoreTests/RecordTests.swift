import Foundation
import Testing
@testable import VitalsCore

@Suite("观测记录值类型")
struct RecordTests {

    @Test("当前周期的 end 为 nil")
    func openCycle() {
        let c = CycleRecord(
            cycleID: CycleID("1"), start: Date(timeIntervalSince1970: 0),
            end: nil, timezoneOffset: 28800, strain: nil,
            scoreState: .pendingScore, updatedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(c.isOpen)
    }

    @Test("锻炼区间时长按 zone 索引访问")
    func zoneDurations() {
        let w = WorkoutRecord(
            workoutID: WorkoutID("w1"), start: Date(timeIntervalSince1970: 0),
            end: Date(timeIntervalSince1970: 3600), sport: "running",
            strain: 12.4, zoneDurations: [600, 900, 1200, 600, 240, 60],
            source: .whoop
        )
        #expect(w.duration(inZone: 2) == 1200)
        #expect(w.duration(inZone: 9) == 0)
        // 动作 D 的采纳判据：zone 1-2 占比 ≥70% 且 zone 4-5 <5 分钟
        #expect(abs(w.lowIntensityFraction - (900 + 1200) / 3600.0) < 0.0001)
        #expect(w.highIntensitySeconds == 300)
    }
}
