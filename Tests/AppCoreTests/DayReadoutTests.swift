import ActionEngine
import Foundation
import Insights
import ModelEngine
import Testing
import VitalsCore
@testable import AppCore

/// The numbers a picture carries, from the day's own report and the person's usual day (25 December 2026, D-UI-25). Pure: it runs on
/// Linux too.
@Suite("The numbers a picture carries")
struct DayReadoutTests {

    /// A report with `asleep` hours and a week `percent` off the usual 50 ms.
    private static func report(asleep: Double? = 5 + 50.0 / 60, percent: Double? = -12) -> DailyReport {
        let usual: Double = log(50)
        let readiness = ReadinessSummary(
            displayTier: .care, sustainedTier: .care, rawTier: .care, displayAdjustment: nil, bandPosition: nil,
            rolling7LnRMSSD: percent.map { usual + log(1 + $0 / 100) }, band: (usual - 0.06)...(usual + 0.06), contributors: [],
            driver: .noClearDriver, tierChange: nil
        )
        return DailyReport(
            cycleID: CycleID("c"), day: LocalDay(year: 2026, month: 12, day: 24), generatedAt: Date(timeIntervalSince1970: 1_798_200_000),
            versions: EngineVersions(model: "t", age: "t", scene: "t", action: "t", insights: "t"), settlementKind: .final,
            coverage: NightCoverage(
                sleepDetected: true, recoveryScored: true, inBedHours: 8, asleepHours: asleep, hrvQuality: .good, channelsPresent: [],
                watchWearHours: 12, watchWearAdequate: true
            ),
            baseline: BaselineDepth(validHRVNights: 60, bandEstablished: true), confidence: .high,
            haze: HazeResolver.haze(from: .complete), readiness: readiness, offSignal: .none, bodyAge: nil, action: nil, feel: nil,
            dataNotes: [], revision: nil
        )
    }

    private static let usual = UsualDay(night: UsualNight(hours: 7.6), steps: 5_780, ageYears: 41)

    @Test("Last night beside the usual night, the week beside the usual week, and the steps behind the day's walk")
    func everyNumber() throws {
        let readout = try #require(DayReadout(report: Self.report(), usual: Self.usual, advice: .walk(minutes: 25), isAgeRepeated: true))
        #expect(readout.night?.asleepMinutes == 350 && readout.night?.usualMinutes == 456)
        #expect(readout.recoveryPercent == -12)
        #expect(readout.walkSteps?.typical == 5_800 && readout.walkSteps?.goal == 8_000)
        #expect(readout.isAgeRepeated == true)
    }

    @Test("Each number only where it is known: no hours without a usual night, no recovery that is as usual, no steps but for a walk they gave its length")
    func eachOnItsOwn() {
        func readout(_ report: DailyReport?, _ usual: UsualDay?, _ advice: DayAdvice?) -> DayReadout? {
            DayReadout(report: report, usual: usual, advice: advice, isAgeRepeated: false)
        }
        #expect(readout(Self.report(), nil, .walk(minutes: 25)) == DayReadout(recoveryPercent: -12))
        #expect(readout(Self.report(asleep: nil), Self.usual, nil) == DayReadout(recoveryPercent: -12))
        for percent in [-4.4, 0, 4.4] {
            #expect(readout(Self.report(percent: percent), Self.usual, nil)?.recoveryPercent == nil, "\(percent)%: as usual")
        }
        #expect(readout(Self.report(percent: 9), Self.usual, nil)?.recoveryPercent == 9)
        #expect(readout(Self.report(percent: nil), Self.usual, nil)?.recoveryPercent == nil)
        for advice: DayAdvice? in [nil, .easyDay, .bedtime(minuteOfDay: 1_380), .carryOn, .outdoorCardio, .walk(minutes: 40)] {
            #expect(readout(Self.report(), Self.usual, advice)?.walkSteps == nil, "\(String(describing: advice))")
        }
    }

    @Test("A picture that is not of today's cycle has no report to read: no number of the night, and none at all without a walk")
    func anotherDay() {
        #expect(DayReadout(report: nil, usual: Self.usual, advice: nil, isAgeRepeated: false) == nil)
        let walk = DayReadout(report: nil, usual: Self.usual, advice: .walk(minutes: 25), isAgeRepeated: false)
        #expect(walk?.night == nil && walk?.recoveryPercent == nil && walk?.walkSteps?.typical == 5_800)
    }
}
