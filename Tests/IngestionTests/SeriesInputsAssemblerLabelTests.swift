import Foundation
import Insights
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import Ingestion

/// The series assembler's wiring of Insights 1.4.0's rows (engines review E1): `SeriesInputsAssembler.inputs` gives the chart and
/// the readiness explanation the rows of `InsightsNightRows.rows`, so the explanation's HRV band after a let-go R1 night is the
/// engine's. macOS only (the assembler names Storage types); the rule itself is tested on Linux in `InsightsNightRowsTests`, whose
/// person and engine run this reuses.
struct SeriesInputsAssemblerLabelTests {

    typealias Fixture = InsightsNightRowsTests

    /// The assembler's inputs at a settlement of day `t`: every recorded cycle, the outputs so far, the relabels after the day.
    static func inputs(through t: Int) -> SeriesInputs {
        let run = Fixture.run
        let first = DailyReportBuilder.day(of: run.rows[0])
        let last = DailyReportBuilder.day(of: run.rows[t])
        return SeriesInputsAssembler.inputs(
            days: first...last, cycles: run.records.cycles, sleeps: run.records.sleeps, recoveries: run.records.recoveries,
            appleDailies: [], settlements: [], outputs: run.storedOutputs(through: t), relabels: run.relabelsAfter[t], reports: [],
            hardwareChanges: [], holidays: .weekdayOnly, baselineOptions: Fixture.options, vo2SampleSD: 1
        )
    }

    @Test("The assembler's nights carry InsightsNightRows' rows: a let-go R1 night without EXOGENOUS, the confirmed one with it")
    func nightsCarryTheSharedRows() {
        let run = Fixture.run
        let t = run.rows.count - 1
        let nights = Self.inputs(through: t).nights
        let rows = run.insightsRows(through: t)
        #expect(nights.map(\.row) == rows)
        #expect(nights[Fixture.Night.released].row.labels == [.weekend])
        #expect(nights[Fixture.Night.releasedHighRHR].row.labels.isEmpty)
        #expect(nights[Fixture.Night.confirmed].row.labels == [.weekend, .exogenous])
    }

    @Test("The explanation's HRV band in the 28 nights after a let-go R1 night is the band the engine compared")
    func explanationBandAfterALetGoNight() {
        let run = Fixture.run
        for t in (Fixture.Night.releasedHighRHR + 1)...(Fixture.Night.releasedHighRHR + 28) {
            let nights = Self.inputs(through: t).nights
            #expect(ReadinessInputsBuilder.measured(nights: nights, options: Fixture.options).hrvBand == run.bands[t], "day \(t)")
        }
    }
}
