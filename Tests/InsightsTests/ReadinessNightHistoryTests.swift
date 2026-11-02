import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// `ReadinessInputsBuilder.NightHistory` (31 October 2026): a history rebuild measures each report's night on one prepared
/// sequence instead of on a copy of the nights up to it. The values must be those the code before that change gave on the copy,
/// bit for bit (compared through their descriptions, which print every Double in round-trip precision). `measured(nights:)` now
/// calls `measured(history:at:)`, so comparing the two would compare the new code with itself: the reference is a frozen copy of
/// the pre-change computation (`PreChangeReadiness`, below). The two-year benchmark checks the same against the code before the
/// change (`TwoYearPerformanceTests`, steps `readinessToday` and `readinessHistory`).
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

    @Test("Every night of a 150-night sequence: same bands, values and ranges as the pre-change code on the nights up to it")
    func everyNight() {
        let nights = Self.nights()
        let history = ReadinessInputsBuilder.NightHistory(nights: nights)
        var withBand = 0
        var signals: Set<String> = []
        var sdnnWeeks = 0
        for t in nights.indices {
            let upToT = Array(nights[...t])
            let expected = String(describing: PreChangeReadiness.measured(nights: upToT, options: .standard))
            let actual = ReadinessInputsBuilder.measured(history: history, at: t, options: .standard)
            #expect(String(describing: actual) == expected, "night \(t): on the history")
            let single = ReadinessInputsBuilder.measured(nights: upToT, options: .standard)
            #expect(String(describing: single) == expected, "night \(t): on the nights up to it")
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

/// **Pre-change reference, frozen: do not edit.** `ReadinessInputsBuilder.measured(nights:options:)` as it was before the
/// 31 October 2026 performance change (the parent of commit 34a79ae, Sources/Insights/Readiness/ReadinessInputsBuilder.swift),
/// copied verbatim apart from naming `ReadinessInputsBuilder` on its two internal helpers. It measures the last night of the array
/// it is given, so it reads no later night. It calls the helpers that change left as they were (`BandCalculator`,
/// `HRVMeasure.of`, `ReadinessInputsBuilder.sleepRHRRange` and `priorLoadRange`): a later change to one of them moves both sides
/// alike, and given only the nights up to `t` they cannot read past it here.
private enum PreChangeReadiness {

    static func measured(nights: [SeriesInputs.Night], options: BaselineOptions) -> (hrvBand: ClosedRange<Double>?, measured: [ReadinessInputs.Measured]) {
        guard let today = nights.last else { return (hrvBand: nil, measured: []) }
        let t = nights.count - 1
        let rows = nights.map(\.row)
        let row = today.row
        var measured: [ReadinessInputs.Measured] = []

        let hrvBand = BandCalculator.swc28(nights: nights).last ?? nil
        if let band = hrvBand, let rolling = today.output?.swcRolling7Mean {
            measured.append(ReadinessInputs.Measured(
                signal: .hrvWeek, value: rolling, range: band, unit: .milliseconds, restWhenHigh: false,
                displayValue: exp(rolling), displayRange: exp(band.lowerBound)...exp(band.upperBound),
                hrvMeasure: rows.suffix(EngineParameters.SWC.rollingWindowCycles).last { $0.swcHRV != nil }.flatMap(HRVMeasure.of)
            ))
        }

        if let rhr = row.sleepRHR, let range = ReadinessInputsBuilder.sleepRHRRange(rows: rows, at: t) {
            measured.append(ReadinessInputs.Measured(signal: .sleepingHeartRate, value: rhr, range: range, unit: .beatsPerMinute, restWhenHigh: true))
        }

        if let seconds = row.totalSleepTime, let need = BandCalculator.personalNeed(needHours: today.sleepNeedHours) {
            measured.append(ReadinessInputs.Measured(signal: .sleepVersusNeed, value: seconds / 3_600, range: need, unit: .hours, restWhenHigh: false))
        }

        if let bedtime = today.bedtimeMinute {
            var minutes: [LocalDay: Double] = [:]
            for night in nights.dropLast() {
                if let minute = night.bedtimeMinute { minutes[night.day] = minute }
            }
            if let range = BandCalculator.circularMedian28(minutes: minutes, day: today.day) {
                let center = (range.lowerBound + range.upperBound) / 2
                let unwrapped = BandCalculator.unwrapped([bedtime], around: center).first ?? bedtime
                measured.append(ReadinessInputs.Measured(signal: .bedtime, value: unwrapped, range: range, unit: .minuteOfDay, restWhenHigh: true))
            }
        }

        if t >= 1, let load = rows[t - 1].strain, let range = ReadinessInputsBuilder.priorLoadRange(rows: rows, before: t - 1) {
            measured.append(ReadinessInputs.Measured(signal: .priorDayLoad, value: load, range: range, unit: nil, restWhenHigh: true))
        }

        if let rate = row.respiratoryRate,
           let range = BandCalculator.laggedTypicalRange(rows: rows, at: t, channel: .respiratoryRate, options: options) {
            measured.append(ReadinessInputs.Measured(signal: .respiratoryRate, value: rate, range: range, unit: .breathsPerMinute, restWhenHigh: true))
        }
        if let skin = row.skinTemp, let trend = BandCalculator.skinTempTrend(rows: rows, at: t),
           let range = BandCalculator.laggedTypicalRange(rows: rows, at: t, channel: .skinTemp, options: options) {
            measured.append(ReadinessInputs.Measured(
                signal: .skinTemperature, value: skin - trend, range: range, unit: .degreesCelsiusDelta, restWhenHigh: true
            ))
        }
        return (hrvBand: hrvBand, measured: measured)
    }
}
