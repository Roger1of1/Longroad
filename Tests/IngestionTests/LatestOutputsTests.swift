import Foundation
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import Ingestion

/// `DailyReportAssembler.latestOutputs` decodes newest first, one output per cycle (D6, 8 November 2026), and gives what the
/// old walk over every event gave: each cycle's last decodable output.
@Suite("latestOutputs: the last decodable engineRun per cycle, decoded newest first (D6)")
struct LatestOutputsTests {

    /// The walk before D6: every event decoded in order, later ones replacing earlier ones.
    static func everyEventWalk(_ events: [EventLogSnapshot]) -> [CycleID: DailyEngineOutput] {
        let decoder = JSONDecoder()
        var outputs: [CycleID: DailyEngineOutput] = [:]
        for event in events {
            guard let output = try? decoder.decode(DailyEngineOutput.self, from: event.detail) else { continue }
            outputs[output.cycleID] = output
        }
        return outputs
    }

    static func event(_ output: DailyEngineOutput, at seconds: TimeInterval) throws -> EventLogSnapshot {
        EventLogSnapshot(
            recordedAt: Date(timeIntervalSince1970: seconds), cycleID: output.cycleID.rawValue, kind: EngineService.engineRunEventKind,
            detail: try JSONEncoder().encode(output)
        )
    }

    static func undecodable(cycle: String, at seconds: TimeInterval) -> EventLogSnapshot {
        EventLogSnapshot(
            recordedAt: Date(timeIntervalSince1970: seconds), cycleID: cycle, kind: EngineService.engineRunEventKind,
            detail: Data("{\"not\":\"an output\"}".utf8)
        )
    }

    @Test("Replayed copies, a newest copy that does not decode, equal recording times and a cycle with nothing decodable")
    func sameAsTheEveryEventWalk() throws {
        var events: [EventLogSnapshot] = []
        // Three replays of four days: the same cycles, later runs with other labels.
        for run in 0..<3 {
            for day in 0..<4 {
                let labels: Set<ContextLabel> = run == 2 ? [.training] : []
                let output = EngineFixtures.output(cycleID: CycleID("\(day + 1)"), dayIndex: day + run * 10, labels: labels)
                events.append(try Self.event(output, at: TimeInterval(1_000 * run)))
            }
        }
        // Day 1's newest copy does not decode: its last decodable one is run 2's.
        events.append(Self.undecodable(cycle: "1", at: 5_000))
        // A cycle whose only event does not decode.
        events.append(Self.undecodable(cycle: "9", at: 5_000))
        // Two copies of day 3 at one recording time: the later in the list wins, as before.
        events.append(try Self.event(EngineFixtures.output(cycleID: CycleID("3"), dayIndex: 77), at: 6_000))
        events.append(try Self.event(EngineFixtures.output(cycleID: CycleID("3"), dayIndex: 78), at: 6_000))

        let latest = DailyReportAssembler.latestOutputs(in: events)
        #expect(latest == Self.everyEventWalk(events))
        #expect(latest[CycleID("1")]?.dayIndex == 20, "the last decodable copy, behind an undecodable newer one")
        #expect(latest[CycleID("3")]?.dayIndex == 78)
        #expect(latest[CycleID("9")] == nil)
        #expect(latest.count == 4)
        #expect(DailyReportAssembler.latestOutputs(in: []).isEmpty)
    }
}
