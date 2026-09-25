import Foundation
import Ingestion
import ModelEngine
import Storage
import Testing
@testable import AppCore

@Suite("finding 事件只留每个 (周期, 层, 指标) 的最后一版（R-P5-C6）")
struct LatestFindingsTests {
    static let base = Date(timeIntervalSince1970: 1_790_000_000)

    static func longTerm(_ key: FeatureKey, change: Double, improving: Bool) -> EngineFindingEvent {
        EngineFindingEvent(dayIndex: 0, layer: .longTerm, longTerm: LongTermFinding(
            key: key, cumulativeChange: change, credibleInterval: min(change, 0)...max(change, 0), isImprovement: improving,
            exceedsMDC: true, exceedsMCID: true, evaluatedAtDay: 0
        ), behavior: nil)
    }

    static func behavior(_ key: FeatureKey, change: Double) -> EngineFindingEvent {
        EngineFindingEvent(dayIndex: 0, layer: .behavior, longTerm: nil, behavior: BehaviorFinding(
            key: key, slopePerWeek: change / 4, probabilityDeclining: 0.97, cumulativeChange: change, weeks: 4
        ))
    }

    static func snapshot(_ event: EngineFindingEvent, cycle: String, at seconds: TimeInterval) throws -> EventLogSnapshot {
        EventLogSnapshot(
            recordedAt: base.addingTimeInterval(seconds), cycleID: cycle, kind: EngineService.findingEventKind,
            detail: try JSONEncoder().encode(event)
        )
    }

    @Test("同一周期同一指标：细化后的一版取代先记的一版")
    func laterRecordingWins() throws {
        let events = [
            try Self.snapshot(Self.longTerm(.sleepRHR, change: 4, improving: false), cycle: "c1", at: 0),
            try Self.snapshot(Self.longTerm(.sleepRHR, change: -2, improving: true), cycle: "c1", at: 60),
        ]
        let latest = LatestFindings.reduce(events, decoder: JSONDecoder())
        #expect(latest.count == 1)
        #expect(latest.first?.event.longTerm?.isImprovement == true)
        #expect(latest.first?.recordedAt == Self.base.addingTimeInterval(60))
    }

    @Test("记录时刻相同：数组里靠后的为准；输入顺序打乱时仍按记录时刻取最后一版")
    func tiesAndOrder() throws {
        let first = try Self.snapshot(Self.longTerm(.vo2Max, change: -1, improving: false), cycle: "c1", at: 0)
        let second = try Self.snapshot(Self.longTerm(.vo2Max, change: -3, improving: false), cycle: "c1", at: 0)
        #expect(LatestFindings.reduce([first, second], decoder: JSONDecoder()).first?.event.longTerm?.cumulativeChange == -3)

        let older = try Self.snapshot(Self.longTerm(.vo2Max, change: -1, improving: false), cycle: "c1", at: 0)
        let newer = try Self.snapshot(Self.longTerm(.vo2Max, change: -5, improving: false), cycle: "c1", at: 30)
        #expect(LatestFindings.reduce([newer, older], decoder: JSONDecoder()).first?.event.longTerm?.cumulativeChange == -5)
    }

    @Test("不同周期、不同指标、不同层各自保留，结果按胜出事件在输入里的先后排")
    func distinctGroupsKept() throws {
        let events = [
            try Self.snapshot(Self.longTerm(.sleepRHR, change: 4, improving: false), cycle: "c1", at: 0),
            try Self.snapshot(Self.longTerm(.sleepRHR, change: 3, improving: false), cycle: "c2", at: 10),
            try Self.snapshot(Self.longTerm(.vo2Max, change: -2, improving: false), cycle: "c1", at: 20),
            try Self.snapshot(Self.behavior(.steps, change: -900), cycle: "c1", at: 30),
            try Self.snapshot(Self.longTerm(.sleepRHR, change: 5, improving: false), cycle: "c1", at: 40),
        ]
        let latest = LatestFindings.reduce(events, decoder: JSONDecoder())
        #expect(latest.map(\.cycleID) == ["c2", "c1", "c1", "c1"])
        #expect(latest.map { LatestFindings.featureKey(of: $0.event) } == [.sleepRHR, .vo2Max, .steps, .sleepRHR])
        #expect(latest.last?.event.longTerm?.cumulativeChange == 5)
    }

    @Test("解不开的、层与载荷对不上的跳过")
    func malformedSkipped() throws {
        let garbage = EventLogSnapshot(recordedAt: Self.base, cycleID: "c1", kind: EngineService.findingEventKind, detail: Data("{".utf8))
        let mismatched = try Self.snapshot(
            EngineFindingEvent(dayIndex: 0, layer: .behavior, longTerm: nil, behavior: nil), cycle: "c1", at: 5
        )
        let valid = try Self.snapshot(Self.longTerm(.walkingSpeed, change: -0.2, improving: false), cycle: "c1", at: 10)
        let latest = LatestFindings.reduce([garbage, mismatched, valid], decoder: JSONDecoder())
        #expect(latest.map { LatestFindings.featureKey(of: $0.event) } == [.walkingSpeed])
    }
}
