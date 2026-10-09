import Experiment
import Foundation
import Storage
import Testing
@testable import AppCore

/// 方法页的实验读取器（阶段 6 Task 12，裁定 R-P6-13）：取库里最新一条 `experimentAnalysis`、生命周期从 App Group 读。真实的内存库。
@Suite("实验状态读取器：最新一条周分析、生命周期从 App Group 读（阶段 6 Task 12）", .serialized)
struct ExperimentStatusReaderTests {

    static let kind = AppCoreConstants.ExperimentData.analysisEventKind

    static func analysis(asOf: Date, walk: FactorState, reading: FactorState) -> ExperimentAnalysis {
        ExperimentAnalysis(
            asOf: asOf, totalUnits: 40, eligibleUnits: 40, rating: OutcomeAnalysis(
                outcome: .rating, n: 40, main: [:], interaction: nil, states: [.walkLength: walk, .readingInterval: reading],
                directions: [:], recent: [:], decaying: [:], droppedColumns: [], status: .fitted
            ), heartRate: nil, distal: nil, moderators: []
        )
    }

    static func append(_ store: VitalsStore, _ detail: Data, at: Date) async throws {
        try await store.appendEvent(cycleID: "", kind: kind, detail: detail, at: at)
    }

    @Test("读取器：取最新一条 experimentAnalysis；没有 → notStarted；最新一条坏 JSON → unavailable（不退回更早的一条）")
    func readsLatestAnalysis() async throws {
        let store = try Fixture.makeStore()
        let reader = ExperimentStatusReader(store: store, defaults: makeDefaults())
        #expect(await reader.read(enabled: true) == ExperimentDisplay(availability: .notStarted))

        let firstWeek = Fixture.at(day: 7, hour: 0)
        let secondWeek = Fixture.at(day: 14, hour: 0)
        try await Self.append(
            store, try ExperimentCodec.encode(Self.analysis(asOf: firstWeek, walk: .observing(n: 12, needed: 60), reading: .observing(n: 9, needed: 60))),
            at: firstWeek.addingTimeInterval(3_600)
        )
        try await Self.append(
            store, try ExperimentCodec.encode(Self.analysis(asOf: secondWeek, walk: .observing(n: 20, needed: 60), reading: .helps)),
            at: secondWeek.addingTimeInterval(3_600)
        )
        let running = await reader.read(enabled: true)
        #expect(running.availability == .running)
        #expect(running.analyzedAt == secondWeek, "最新一条（按记录时刻）")
        #expect(running.factors.map(\.status) == [.observing(n: 20, needed: 60), .helps])

        try await Self.append(store, Data("not json".utf8), at: Fixture.at(day: 21, hour: 1))
        let broken = await reader.read(enabled: true)
        #expect(broken == ExperimentDisplay(availability: .unavailable), "最新一条解不开 → 读不出来，不拿上一周的冒充")
    }

    @Test("读取器：生命周期从 App Group 读（没存过按初值，两个因子都随机）；存了定案 → settled 带定案日；关闭时只列结论、不看分析")
    func lifecycleFromAppGroup() async throws {
        let store = try Fixture.makeStore()
        let defaults = makeDefaults()
        let reader = ExperimentStatusReader(store: store, defaults: defaults)
        let week = Fixture.at(day: 70, hour: 0)
        try await Self.append(store, try ExperimentCodec.encode(Self.analysis(asOf: week, walk: .helps, reading: .helps)), at: week)

        let initial = await reader.read(enabled: true)
        #expect(initial.factors.map(\.status) == [.helps, .helps], "没存过生命周期 → 初值：两个因子都还在随机化，取分析态")

        let concluded = Fixture.at(day: 63, hour: 0)
        try ExperimentLifecycleState(modes: [.walkLength: .fixedHigh], concludedAt: [.walkLength: concluded]).save(to: defaults)
        let settled = await reader.read(enabled: true)
        #expect(settled.factors.map(\.status) == [.settled(.fixedHigh, since: concluded), .helps])

        let off = await reader.read(enabled: false)
        #expect(off == ExperimentDisplay(availability: .off, factors: [
            ExperimentFactorDisplay(factor: .walkLength, status: .settled(.fixedHigh, since: concluded), recentlyWeakening: false),
        ]))
    }
}
