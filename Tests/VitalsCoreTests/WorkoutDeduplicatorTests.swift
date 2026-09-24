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

    /// WHOOP 落库的原始锻炼（阶段 4 收口）：`startMin` 起 `durationMin` 分钟，区间 0–5 的秒数给定。
    private func whoopWorkout(_ id: String, startMin: Double, durationMin: Double, strain: Double?, zones: [TimeInterval]) -> WhoopWorkoutRecord {
        WhoopWorkoutRecord(
            workoutID: WorkoutID(id), start: Date(timeIntervalSince1970: startMin * 60),
            end: Date(timeIntervalSince1970: (startMin + durationMin) * 60), timezoneOffset: 8 * 3_600,
            sportName: "running", sportID: 0, scoreState: strain == nil ? .pendingScore : .scored, strain: strain,
            averageHeartRate: 131, maxHeartRate: 168, kilojoule: 1_250, percentRecorded: 100,
            distanceMeter: 8_100, altitudeGainMeter: 42, altitudeChangeMeter: -1.5,
            zoneDurations: zones, updatedAt: Date(timeIntervalSince1970: (startMin + durationMin + 5) * 60)
        )
    }

    @Test("WHOOP 原始锻炼接进去重（阶段 4 收口）：与 Apple 同一次的合并成一条——区间取 Apple、strain 与 WHOOP 区间另存；没配上的各自保留；id 加 whoop: 前缀")
    func whoopWorkoutsMergeWithAppleWorkouts() throws {
        let appleZones: [TimeInterval] = [600, 900, 1_200, 600, 240, 60]
        let whoopZones: [TimeInterval] = [300, 1_500, 1_200, 400, 200, 0]
        let apple = workout("apple:run", startMin: 0, durationMin: 60, source: .appleWatch, zones: appleZones)
        let appleWalk = workout("apple:walk", startMin: 600, durationMin: 30, source: .appleWatch)
        let sameRun = whoopWorkout("ecfc6a15-4661-442f-a9a4-f160dd7afae8", startMin: 3, durationMin: 58, strain: 12.4, zones: whoopZones)
        let evening = whoopWorkout("9f3c", startMin: 1_200, durationMin: 45, strain: nil, zones: [])

        #expect(sameRun.workoutRecord.workoutID == WorkoutID("whoop:ecfc6a15-4661-442f-a9a4-f160dd7afae8"))
        #expect(sameRun.workoutRecord.source == .whoop && sameRun.workoutRecord.zoneDurations == whoopZones)

        let merged = WorkoutDeduplicator.merge(apple: [apple, appleWalk], whoopWorkouts: [evening, sameRun])
        #expect(merged.count == 3)
        let run = try #require(merged.first)
        #expect(run.appleID == WorkoutID("apple:run") && run.whoopID == WorkoutID("whoop:ecfc6a15-4661-442f-a9a4-f160dd7afae8"))
        #expect(run.zoneDurations == appleZones, "区间先取 Apple 的")
        #expect(run.whoopZoneDurations == whoopZones, "WHOOP 的区间另存，供动作 D 回退")
        #expect(run.strain == 12.4)
        #expect(merged[1].appleID == WorkoutID("apple:walk") && merged[1].whoopID == nil && merged[1].whoopZoneDurations.isEmpty)
        let whoopOnly = merged[2]
        #expect(whoopOnly.appleID == nil && whoopOnly.whoopID == WorkoutID("whoop:9f3c"))
        #expect(!whoopOnly.hasZoneData && whoopOnly.whoopZoneDurations.isEmpty, "还没打分的 WHOOP 锻炼没有区间")

        // 只有 WHOOP 的一次（打过分）：Apple 口径的区间为空，WHOOP 的另存。
        let solo = try #require(WorkoutDeduplicator.merge(apple: [], whoopWorkouts: [sameRun]).first)
        #expect(!solo.hasZoneData && solo.whoopZoneDurations == whoopZones)
    }

    @Test("结果按开始时间升序")
    func resultIsSorted() {
        let a1 = workout("a1", startMin: 300, durationMin: 30, source: .appleWatch)
        let a2 = workout("a2", startMin: 60, durationMin: 30, source: .appleWatch)
        let merged = WorkoutDeduplicator.merge(apple: [a1, a2], whoop: [])
        #expect(merged.map(\.appleID) == [WorkoutID("a2"), WorkoutID("a1")])
    }
}
