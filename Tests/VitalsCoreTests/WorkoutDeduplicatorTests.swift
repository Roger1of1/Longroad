import Foundation
import Testing
@testable import VitalsCore

@Suite("锻炼跨源去重")
struct WorkoutDeduplicatorTests {

    private func workout(
        _ id: String, startMin: Double, durationMin: Double,
        source: WorkoutSource, strain: Double? = nil,
        zones: [TimeInterval] = []
    ) -> WorkoutRecord {
        WorkoutRecord(
            workoutID: WorkoutID(id),
            start: Date(timeIntervalSince1970: startMin * 60),
            end: Date(timeIntervalSince1970: (startMin + durationMin) * 60),
            sport: "running", strain: strain, zoneDurations: zones, source: source
        )
    }

    @Test("完全重叠且同时开始视为同一次")
    func identicalSessionsMerge() {
        let apple = workout("a", startMin: 0, durationMin: 60, source: .appleWatch)
        let whoop = workout("w", startMin: 0, durationMin: 60, source: .whoop)
        #expect(WorkoutDeduplicator.isSameSession(apple, whoop))
    }

    @Test("起始差 8 分钟、重叠 87% 视为同一次")
    func nearlyAlignedSessionsMerge() {
        // Apple 0-60 分，WHOOP 8-68 分：重叠 52 分，较短时长 60 分，比例 0.87
        let apple = workout("a", startMin: 0, durationMin: 60, source: .appleWatch)
        let whoop = workout("w", startMin: 8, durationMin: 60, source: .whoop)
        #expect(WorkoutDeduplicator.isSameSession(apple, whoop))
    }

    @Test("起始差 15 分钟即使重叠很多也不合并")
    func startTooFarApartDoesNotMerge() {
        let apple = workout("a", startMin: 0, durationMin: 120, source: .appleWatch)
        let whoop = workout("w", startMin: 15, durationMin: 120, source: .whoop)
        #expect(!WorkoutDeduplicator.isSameSession(apple, whoop))
    }

    @Test("首尾恰好相接（起始差等于阈值）且重叠为 0 不合并")
    func adjacentSessionsDoNotMerge() {
        // Apple 0-10 分，WHOOP 10-15 分：起始差 10 分钟（恰好等于阈值），
        // 重叠时间为 0（overlayEnd 10 == overlayStart 10），应不合并。
        // 这条测试强制执行到 `overlap > 0` 判定并使其返回 false。
        let apple = workout("a", startMin: 0, durationMin: 10, source: .appleWatch)
        let whoop = workout("w", startMin: 10, durationMin: 5, source: .whoop)
        #expect(!WorkoutDeduplicator.isSameSession(apple, whoop))
    }

    @Test("重叠不足 50%（起始差内但重叠率低）不合并")
    func lowOverlapWithinStartDeltaDoesNotMerge() {
        // Apple 0-12 分，WHOOP 10-22 分：起始差 10 分钟（恰好等于阈值），
        // 重叠 2 分钟，较短时长 12 分钟，比例 0.167 < 0.5，应不合并。
        // 这条测试强制重叠判定代码路径执行。
        let apple = workout("a", startMin: 0, durationMin: 12, source: .appleWatch)
        let whoop = workout("w", startMin: 10, durationMin: 12, source: .whoop)
        #expect(!WorkoutDeduplicator.isSameSession(apple, whoop))
    }

    @Test("时长差异悬殊但短的那条被完全覆盖时合并")
    func containedSessionMerges() {
        // Apple 0-20 分，WHOOP 0-200 分：重叠 20 分 ÷ 较短时长 20 分 = 1.0，起始差 0。
        // 分母取较短者而非较长者，否则手表记的一段与 WHOOP 记的整场永远配不上。
        let apple = workout("a", startMin: 0, durationMin: 20, source: .appleWatch)
        let whoop = workout("w", startMin: 0, durationMin: 200, source: .whoop)
        #expect(WorkoutDeduplicator.isSameSession(apple, whoop))
    }

    @Test("完全不重叠不合并")
    func disjointDoesNotMerge() {
        let apple = workout("a", startMin: 0, durationMin: 30, source: .appleWatch)
        let whoop = workout("w", startMin: 120, durationMin: 30, source: .whoop)
        #expect(!WorkoutDeduplicator.isSameSession(apple, whoop))
    }

    @Test("合并后区间来自 Apple，strain 来自 WHOOP")
    func mergeTakesZonesFromAppleAndStrainFromWhoop() throws {
        let apple = workout(
            "a", startMin: 0, durationMin: 60, source: .appleWatch,
            zones: [600, 900, 1200, 600, 240, 60]
        )
        let whoop = workout("w", startMin: 2, durationMin: 60, source: .whoop, strain: 12.4)
        let merged = WorkoutDeduplicator.merge(apple: [apple], whoop: [whoop])

        #expect(merged.count == 1)
        let one = try #require(merged.first)
        #expect(one.zoneDurations == [600, 900, 1200, 600, 240, 60])
        #expect(one.strain == 12.4)
        #expect(one.appleID == WorkoutID("a"))
        #expect(one.whoopID == WorkoutID("w"))
        #expect(one.hasZoneData)
    }

    @Test("只有 WHOOP 记录时保留，但标记无区间数据")
    func whoopOnlySessionKept() throws {
        let whoop = workout("w", startMin: 0, durationMin: 60, source: .whoop, strain: 9.0)
        let merged = WorkoutDeduplicator.merge(apple: [], whoop: [whoop])
        let one = try #require(merged.first)
        #expect(one.appleID == nil)
        #expect(one.whoopID == WorkoutID("w"))
        #expect(!one.hasZoneData)
    }

    @Test("只有 Apple 记录时保留，strain 为 nil")
    func appleOnlySessionKept() throws {
        let apple = workout(
            "a", startMin: 0, durationMin: 60, source: .appleWatch,
            zones: [600, 900, 1200, 600, 240, 60]
        )
        let merged = WorkoutDeduplicator.merge(apple: [apple], whoop: [])
        let one = try #require(merged.first)
        #expect(one.strain == nil)
        #expect(one.hasZoneData)
    }

    @Test("一条 Apple 记录只配对一条 WHOOP 记录")
    func eachAppleMatchesAtMostOneWhoop() {
        let apple = workout("a", startMin: 0, durationMin: 60, source: .appleWatch)
        let w1 = workout("w1", startMin: 1, durationMin: 60, source: .whoop, strain: 10)
        let w2 = workout("w2", startMin: 2, durationMin: 60, source: .whoop, strain: 11)
        let merged = WorkoutDeduplicator.merge(apple: [apple], whoop: [w1, w2])
        // 一条合并，另一条 WHOOP 记录独立保留
        #expect(merged.count == 2)
        #expect(merged.filter { $0.appleID != nil }.count == 1)
    }

    @Test("结果按开始时间升序")
    func resultIsSorted() {
        let a1 = workout("a1", startMin: 300, durationMin: 30, source: .appleWatch)
        let a2 = workout("a2", startMin: 60, durationMin: 30, source: .appleWatch)
        let merged = WorkoutDeduplicator.merge(apple: [a1, a2], whoop: [])
        #expect(merged.map(\.appleID) == [WorkoutID("a2"), WorkoutID("a1")])
    }
}
