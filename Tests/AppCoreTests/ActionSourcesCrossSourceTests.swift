import Foundation
import HealthKitSource
import Ingestion
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 阶段 7 Task 5：动作层的「设备不一致」（`ActionSources.live` 装配的 `deviceInconsistent`）读 `CrossSourceRHRStatus.suppressesRHRAlerts`
/// ——只有 `shifted` 为真，语义同旧的 `isInconsistent`。生产装配：真的 `EngineService`（还没跑过，回退读库里最近一条 `crossSourceRHR`
/// 事件）与接假查询层的 `HealthKitSource`。串行（内存库）。
@Suite("动作来源：跨源抑制读 suppressesRHRAlerts（阶段 7 Task 5）", .serialized)
struct ActionSourcesCrossSourceTests {

    @Test("ActionSources.live：shifted → 设备不一致；learning、consistent（含异常偏移）、relearning、旧事件 → 一致；没有事件 → 一致")
    func liveDeviceInconsistentReadsSuppression() async throws {
        let cases: [(state: CrossSourceRHRState?, unusual: Bool, expected: Bool)] = [
            (nil, false, false),
            (.learning(daysWithDifference: 30), false, false),
            (.consistent(offset: 9, band: 4...14), false, false),
            (.consistent(offset: 27, band: 22...32), true, false),
            (.shifted(since: "2026-03-01", offset: 9, band: 4...14, recentMedian: 1.5), false, true),
            (.relearning(since: "2026-03-29"), false, false),
        ]
        for item in cases {
            let store = try Fixture.makeStore()
            if let state = item.state {
                let status = CrossSourceRHRStatus(latestDate: "2026-03-06", recentDifferences: [], state: state, unusualOffset: item.unusual)
                try await store.appendEvent(
                    cycleID: "", kind: CrossSourceRHRCheck.eventKind, detail: try JSONEncoder().encode(status), at: Fixture.at(day: 0, hour: 8)
                )
            }
            #expect(try await sources(store).deviceInconsistent() == item.expected, "\(String(describing: item.state))")
        }

        // 阶段 7 之前落的事件（固定带判的「不一致」）不再抑制（裁定 R-P7-G11）。
        let legacyStore = try Fixture.makeStore()
        try await legacyStore.appendEvent(
            cycleID: "", kind: CrossSourceRHRCheck.eventKind,
            detail: Data(#"{"isInconsistent":true,"latestDate":"2026-03-06","recentDifferences":[]}"#.utf8), at: Fixture.at(day: 0, hour: 8)
        )
        #expect(try await sources(legacyStore).deviceInconsistent() == false)
    }

    private func sources(_ store: VitalsStore) async throws -> ActionSources {
        let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let engine = EngineService(store: store, profile: profile, seed: 1, now: { Fixture.at(day: 0, hour: 9) })
        let health = HealthKitSource(querying: FakeHealthQuerying(), calendar: Fixture.calendar)
        return ActionSources.live(engine: engine, health: health, workouts: MergedWorkoutReader(store: store, health: health))
    }
}
