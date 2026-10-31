import Foundation
import Insights
import SceneEngine
import Testing
import VitalsCore
@testable import InspectCore

/// Section 6d, LP6 part (docs/plans/2026-10-22-lp6-calibration-trial-protocol.md sections 11 and 14): coverage, triggers, F0
/// divergence at issue, bit-for-bit reproducibility of the stored F0 bands and C1 entries, and each candidate's weekly δ. No
/// outcome scores for the candidates.
@Suite("Section 6d: LP6 issue-time inputs, F0-fixed and the C1 shadow")
struct ShadowForecastLinesTests {

    /// UTC midnight of a Monday (2026-06-22): 1,782,086,400 s.
    private static let monday = Date(timeIntervalSince1970: 1_782_086_400)

    private static func at(day: Int, hour: Double) -> Date {
        monday.addingTimeInterval(Double(day) * 86_400 + hour * 3_600)
    }

    private static func inputs(day: Int, lastNightHours: Double) -> ForecastInputs {
        var episodes: [SleepEpisode] = []
        for endDay in (day - 6)...day {
            let end = at(day: endDay, hour: 7)
            let hours = endDay == day ? lastNightHours : 8
            episodes.append(SleepEpisode(start: end.addingTimeInterval(-hours * 3_600), end: end))
        }
        return ForecastInputs(
            episodes: episodes, wakeTime: at(day: day, hour: 7), habitualWakeSecondsOfDay: 7 * 3_600, lastWorkoutEnd: nil,
            timezoneOffset: 0, usesSteadyStateStart: false
        )
    }

    private static func issue(day: Int, hour: Double, lastNightHours: Double, trigger: String?) throws -> IssuedForecast {
        let inputs = Self.inputs(day: day, lastNightHours: lastNightHours)
        let end = inputs.wakeTime.addingTimeInterval(16 * 3_600)
        let timeline = WeatherForecaster.timeline(
            from: inputs.wakeTime, until: end, step: SceneConstants.Forecast.timelineStep, inputs: inputs, parameters: .initial
        )
        let time = at(day: day, hour: hour)
        let base = SceneParameters(
            slopeTier: .gentle, position: 0.5, projectedPosition: 0.7, weather: timeline.last { $0.at <= time }?.weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .standing, keyframePhase: 0, sketch: [], figureOpacity: 1,
            subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
        let snapshot = SceneSnapshot(
            base: base, generatedAt: time, weatherTimeline: timeline, postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
            eveningSubtitle: nil
        )
        return try #require(IssuedForecast.issue(
            snapshot: snapshot, inputs: inputs, parameters: .initial, timelineEnd: end, wakeSource: .mainSleep, trigger: trigger
        ))
    }

    /// Two weeks: forecasts at 09:00 and 15:00, answered with low energy an hour later; each record's block is what the device
    /// computes from what it held at issue. The first record is stored without the LP6 fields (written before them).
    private static func history() throws -> (records: [IssuedForecast], responses: [EnergyResponse]) {
        var records: [IssuedForecast] = []
        var responses: [EnergyResponse] = []
        for day in 0..<14 {
            for (index, hour) in [9.0, 15].enumerated() {
                let issued = try issue(day: day, hour: hour, lastNightHours: [8, 6][index], trigger: index == 0 ? "settlement" : "postureOrPosition")
                if records.isEmpty {
                    records.append(IssuedForecast(
                        issuedAt: issued.issuedAt, issueSlot: issued.issueSlot, targetTime: issued.targetTime, horizon: issued.horizon,
                        responseWindow: issued.responseWindow, outcome: issued.outcome, predictedWeather: issued.predictedWeather,
                        predictedBand: issued.predictedBand, shownWeather: issued.shownWeather, resistanceAtIssue: issued.resistanceAtIssue,
                        resistanceAtTarget: issued.resistanceAtTarget, sceneVersion: issued.sceneVersion, parameters: issued.parameters,
                        inputs: issued.inputs
                    ))
                } else {
                    let known = responses.map(ShadowForecastLines.response)
                    let block = PersonalOffsetCalibration.recomputedShadowForecasts(for: issued, records: records, responses: known)
                    records.append(issued.withShadowForecasts(block))
                }
                responses.append(EnergyResponse(id: "feel.\(day).\(index)", recordedAt: at(day: day, hour: hour + 1), timezoneOffset: 0, energy: 1 + index))
            }
        }
        return (records, responses)
    }

    @Test("Coverage, triggers, divergence, reproducibility and the weekly δ of each candidate")
    func summary() throws {
        let (records, responses) = try Self.history()
        let summary = ShadowForecastLines.summary(records: records, responses: responses)
        #expect(summary.records == 28)
        #expect(summary.withInputs == 27 && summary.withReference == 27 && summary.withShadow == 27)
        #expect(summary.triggers == ["settlement": 13, "postureOrPosition": 14, ShadowForecastLines.notRecorded: 1])
        #expect(summary.divergent == 0, "production parameters are the reference here")
        #expect(summary.displayReproduced == 27 && summary.displayChecked == 27)
        #expect(summary.referenceReproduced == 27 && summary.referenceChecked == 27)
        #expect(summary.entriesReproduced == 135 && summary.entriesChecked == 135)
        #expect(summary.mismatched.isEmpty)
        #expect(summary.candidates.map(\.id) == SceneConstants.Forecast.PersonalOffset.candidates.map(\.id))
        for candidate in summary.candidates {
            #expect(candidate.entries == 27 && candidate.fallbacks == 0)
            #expect(candidate.weeks.map(\.cutoff) == [Self.at(day: 0, hour: 0), Self.at(day: 7, hour: 0)])
            #expect(candidate.weeks.first?.steps == 0 && candidate.weeks.first?.trainingCount == 0)
            #expect(candidate.weeks.last?.trainingCount == 13 && candidate.weeks.last?.pairsWithoutInputs == 1)
        }

        // A tampered entry is reported by record id.
        var tampered = records
        let last = try #require(tampered.last)
        let entries = try #require(last.shadowForecasts)
        let flipped = entries.map { entry in
            IssuedForecast.ShadowForecast(
                candidateID: entry.candidateID, version: entry.version, weather: entry.weather,
                band: entry.band == .high ? .low : .high, auxiliary: entry.auxiliary
            )
        }
        tampered[tampered.count - 1] = last.withShadowForecasts(flipped)
        let checked = ShadowForecastLines.summary(records: tampered, responses: responses)
        #expect(checked.entriesReproduced == 130)
        #expect(checked.mismatched == [last.recordID])
    }

    @Test("Sub-second issue times: F0-fixed still reproduces after the JSON round trip (bands exactly, R within its tolerance)")
    func subSecondIssueTimes() throws {
        var records: [IssuedForecast] = []
        for day in 0..<4 {
            for hour in stride(from: 8.0, through: 20.0, by: 0.5) {
                // About 0.44 s per day past the half hour, as real snapshot times have.
                let issued = try Self.issue(day: day, hour: hour + 0.000_123_4 * Double(day + 1), lastNightHours: 7, trigger: nil)
                records.append(try CanonicalJSON.decode(IssuedForecast.self, from: CanonicalJSON.encode(issued)))
            }
        }
        let summary = ShadowForecastLines.summary(records: records, responses: [])
        #expect(summary.referenceChecked == records.count && summary.referenceReproduced == records.count)
        #expect(summary.displayChecked == records.count && summary.displayReproduced == records.count)
        #expect(summary.mismatched.isEmpty)
        #expect(records.contains { $0.recomputedReferenceForecast != $0.referenceForecast }, "premise: some round trips move R by ulps")
    }

    @Test("Lines: counts, the reproducibility line and the candidate table; no outcome scores; nothing stored yet")
    func lines() throws {
        let (records, responses) = try Self.history()
        let text = ShadowForecastLines.lines(records: records, responses: responses, offset: 0).joined(separator: "\n")
        #expect(text.contains("#### LP6: issue-time inputs, F0-fixed and the C1 shadow (operations only, no outcome scores)"))
        #expect(text.contains("Records 28: with issue-time inputs 27, with F0-fixed 27, with a shadow block 27 (earlier records: not recorded)."))
        #expect(text.contains("Issue triggers: postureOrPosition 14, settlement 13, not recorded 1."))
        #expect(text.contains("F0-display ≠ F0-fixed at issue: 0 of 27 (0%)."))
        #expect(text.contains("Recomputed from the stored data, bit for bit (F0-fixed's R(target) within 1e-9): F0-display 27 / 27, F0-fixed 27 / 27, C1 entries 135 / 135."))
        #expect(text.contains("| Candidate | Entries | Fallbacks | Band ≠ F0-fixed | Weeks | δ changes | Weeks at a grid edge | Latest δ | Latest training pairs | Pairs without inputs |"))
        #expect(text.contains("| C1-λ0.25 | 27 | 0 |"))
        #expect(text.contains("Latest estimation cutoff \(InspectFormat.timestamp(Self.at(day: 7, hour: 0), offset: 0))"))
        #expect(!text.contains("Mean abs. error"))
        #expect(ShadowForecastLines.lines(records: [], responses: responses, offset: 0).last == "No issued forecasts recorded yet.")
    }
}
