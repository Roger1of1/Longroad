import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// `ReadinessInputsBuilder.NightHistory` (31 October 2026): a history rebuild measures each report's night on one prepared
/// sequence instead of on a copy of the nights up to it. The values must be those of the copy, bit for bit (compared through
/// their descriptions, which print every Double in round-trip precision). The two-year benchmark checks the same against the
/// code before the change (`TwoYearPerformanceTests`, steps `readinessToday` and `readinessHistory`).
@Suite("Readiness measured on a prepared night history equals measuring the nights up to each night")
struct ReadinessNightHistoryTests {

    typealias F = SeriesFixtures

    /// 150 nights that switch every input on and off: SWC band resets, nights without an engine output, a device change, an
    /// R1 night, unscored nights, missing values, SDNN-only nights (the 7-day HRV's measure), bedtimes on both sides of midnight.
    static func nights() -> [SeriesInputs.Night] {
        F.nights(150) { i, spec in
            spec.hrv = 60 * exp(0.15 * sin(Double(i) / 4))
            if (i / 9) % 3 == 1 {
                spec.sdnn = spec.hrv
                spec.hrv = nil
            }
            spec.rhr = 52 + Double(i % 5) * 0.4
            spec.rr = 14 + Double(i % 3) * 0.2
            spec.skin = 33.4 + Double(i % 4) * 0.05
            spec.bedtimeHour = [22.5, 23, 23.75, 24.5][i % 4]
            spec.rolling7 = log(55 + Double(i % 7))
            spec.swcActive = i % 37 != 0
            spec.hasOutput = i % 53 != 7
            spec.hardwareChanged = i == 90
            spec.scored = i % 29 != 3
            if i % 41 == 5 { spec.acute = .exogenousSingleNight }
            if i % 23 == 4 {
                spec.tstHours = nil
                spec.rhr = nil
            }
        }
    }

    @Test("Every night of a 150-night sequence: same bands, values and ranges as the nights up to it")
    func everyNight() {
        let nights = Self.nights()
        let history = ReadinessInputsBuilder.NightHistory(nights: nights)
        var withBand = 0
        var signals: Set<String> = []
        var sdnnWeeks = 0
        for t in nights.indices {
            let expected = ReadinessInputsBuilder.measured(nights: Array(nights[...t]), options: .standard)
            let actual = ReadinessInputsBuilder.measured(history: history, at: t, options: .standard)
            #expect(String(describing: actual) == String(describing: expected), "night \(t)")
            if actual.hrvBand != nil { withBand += 1 }
            signals.formUnion(actual.measured.map { "\($0.signal)" })
            sdnnWeeks += actual.measured.filter { $0.signal == .hrvWeek && $0.hrvMeasure == .sdnn }.count
        }
        // The sequence reaches the paths it is meant to cover.
        #expect(withBand > 50)
        #expect(sdnnWeeks > 0)
        #expect(signals.count >= 6, "\(signals.sorted())")
    }
}
