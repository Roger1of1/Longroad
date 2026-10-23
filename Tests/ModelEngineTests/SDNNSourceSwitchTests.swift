import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// LP5 (22 October 2026, docs/research/2026-10-22-lp5-quality-freshness-audit.md): a night-source switch from WHOOP (ln rMSSD)
/// to an SDNN-only Apple Watch never mixes the two measures in the slope. The switch night is a hardware change
/// (`NightSourceTimeline.hardwareChanges`), so `HardwareChangeFloor` hides the earlier rMSSD nights from the 7-night mean and
/// the band, and the band is rebuilt from SDNN nights only with the SDNN half-width floor. `EngineRunner` replaces the SWC state
/// with `SWCState()` on the change row; this test does the same around `SWCBand.step`.
@Suite("LP5: night-source switch keeps rMSSD and SDNN apart in the slope")
struct SDNNSourceSwitchTests {

    private static let epoch: TimeInterval = 1_700_000_000
    /// WHOOP nights: ln rMSSD around 4.0; Apple nights after the switch: ln SDNN at 3.5 (a different scale, not a change in the person).
    private static let rmssdLevel = 4.0
    private static let sdnnLevel = 3.5
    private static let switchDay = 30
    private static let days = 50

    private func row(_ day: Int) -> FeatureRow {
        let isApple = day >= Self.switchDay
        let rmssd: Double? = isApple ? nil : Self.rmssdLevel + (day % 2 == 0 ? 0.05 : -0.05)
        let sdnn: Double? = isApple ? Self.sdnnLevel : nil
        return FeatureRow(
            cycleID: CycleID("c\(day)"), cycleStart: Date(timeIntervalSince1970: Self.epoch + Double(day) * 86_400), timezoneOffset: 0,
            labels: [], lnRMSSD: rmssd, sleepRHR: nil, spo2: nil, skinTemp: nil, isCalibrating: false, isScored: true,
            totalSleepTime: nil, remTime: nil, slowWaveTime: nil, respiratoryRate: nil, sleepOnset: nil, sleepEnd: nil,
            strain: nil, steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil,
            hardwareChanged: day == Self.switchDay, lnSDNN: sdnn
        )
    }

    /// Steps every day, resetting the SWC state on the switch row as `EngineRunner` does on a hardware-change row.
    private func run() -> (steps: [SWCStep], halfWidths: [Double?]) {
        let rows = (0..<Self.days).map(row)
        var state = SWCState()
        var steps: [SWCStep] = []
        var halfWidths: [Double?] = []
        for t in rows.indices {
            if rows[t].hardwareChanged { state = SWCState() }
            steps.append(SWCBand.step(&state, rows: rows, at: t))
            halfWidths.append(state.bandHalfWidth)
        }
        return (steps, halfWidths)
    }

    @Test("Before the switch the band is established on ln rMSSD with the rMSSD floor")
    func whoopSegmentUsesRMSSD() throws {
        let (steps, halfWidths) = run()
        let before = Self.switchDay - 1
        #expect(steps[before].position != .unavailable)
        let halfWidth = try #require(halfWidths[before])
        #expect(halfWidth < EngineParameters.SWC.sdnnMinimumHalfWidth)
        let mean = try #require(steps[before].rolling7Mean)
        #expect(abs(mean - Self.rmssdLevel) < 0.05)
    }

    @Test("After the switch the 7-night mean never borrows rMSSD nights: unavailable until 5 SDNN nights, then SDNN only")
    func rollingMeanUsesOnlyPostSwitchNights() throws {
        let (steps, _) = run()
        let early = EngineParameters.SWC.earlyRollingMinimumValidNights
        for t in Self.switchDay..<(Self.switchDay + early - 1) {
            #expect(steps[t].rolling7Mean == nil, "day \(t - Self.switchDay) after the switch")
        }
        let first = try #require(steps[Self.switchDay + early - 1].rolling7Mean)
        #expect(first == Self.sdnnLevel)
        for t in (Self.switchDay + early)..<Self.days {
            #expect(steps[t].rolling7Mean == Self.sdnnLevel, "day \(t - Self.switchDay) after the switch")
        }
    }

    @Test("After the switch the slope is not assessed until the band is rebuilt from 14 SDNN nights, with the SDNN floor")
    func bandRebuildsFromSDNNNightsOnly() throws {
        let (steps, halfWidths) = run()
        let rebuild = Self.switchDay + EngineParameters.SWC.baselineMinimumValidNights
        for t in Self.switchDay..<rebuild {
            #expect(steps[t].position == .unavailable, "day \(t - Self.switchDay) after the switch")
            #expect(halfWidths[t] == nil, "day \(t - Self.switchDay) after the switch")
        }
        #expect(halfWidths[rebuild] == EngineParameters.SWC.sdnnMinimumHalfWidth)
        #expect(steps[rebuild].position == .within, "SDNN level read against an SDNN band, not as a drop from rMSSD")
        // No night after the switch is read as "below" the old rMSSD band.
        #expect(steps[Self.switchDay...].allSatisfy { $0.position != .below })
    }
}
