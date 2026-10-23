import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// LP5 (22 October 2026, docs/research/2026-10-22-lp5-quality-freshness-audit.md): each quality/freshness rule in
/// `SceneComposer` touches only its own axis. A missing or stale daily input dashes the slope or blanks the sky but keeps the
/// chronic body-age information (body shape, age line, opacity); low watch wear sketches only the figure; body-age calibration
/// locks only the body. The sketch table itself is pinned in `SceneComposerTests`; these tests pin the "everything else stays"
/// half by comparing each degraded composition with the complete one, field by field.
@Suite("LP5: quality and freshness rules stay on their own axis")
struct QualityAxisIndependenceTests {

    /// The complete day the degraded compositions are compared with (tier Care so the slope is not the gentle fallback).
    private static let complete = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: .care)))

    @Test("Stale settlement (as rewritten by the app's `.stale` freshness): slope dashed and sky blank, chronic body information kept")
    func staleSettlementKeepsChronicBody() {
        // `SceneInputsBuilder.facts(…freshness: .stale)` keeps the tier column but sets provisional, unscored and no sleep record;
        // the body-age fields come from the last settlement unchanged.
        let facts = SceneFixtures.facts(
            statusTier: .care, isProvisional: true, isScored: false, hasSleepRecord: false, ageHalfWidth: 2.25
        )
        let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: facts))
        #expect(parameters.sketch == [.dashedGround, .emptySky])
        #expect(parameters.slopeTier == .gentle, "an old tier is not drawn as today's slope")
        #expect(parameters.weather == nil, "no forecast without last night's sleep")
        // Chronic axis: weekly body shape, age line and interval opacity are untouched.
        #expect(parameters.body == Self.complete.body)
        #expect(parameters.body != .level)
        #expect(parameters.ageLine == facts.ageLine)
        #expect(isApproximatelyEqual(parameters.figureOpacity, 0.85, tolerance: 1e-12))
        // Today's live axis: the position still follows today's steps (rested origin, same as the complete day on this ladder).
        #expect(!parameters.sketch.contains(.figureSketch))
        #expect(parameters.position == Self.complete.position)
    }

    @Test("Pending morning score (provisional, sleep record present): only the slope is withheld; sky, body and position kept")
    func pendingScoreWithholdsOnlySlope() {
        let facts = SceneFixtures.facts(statusTier: .care, isProvisional: true, isScored: false)
        let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: facts))
        #expect(parameters.sketch == [.dashedGround])
        #expect(parameters.slopeTier == .gentle)
        #expect(parameters.weather == Self.complete.weather)
        #expect(parameters.body == Self.complete.body)
        #expect(parameters.ageLine == Self.complete.ageLine)
        #expect(parameters.position == Self.complete.position)
        #expect(parameters.projectedPosition == Self.complete.projectedPosition)
    }

    @Test("Low watch wear yesterday: only the figure is sketched at the start; slope, sky, body and age line keep their evidence")
    func lowWearSketchesOnlyFigure() {
        let facts = SceneFixtures.facts(statusTier: .care, watchWornYesterday: false)
        let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: facts))
        #expect(parameters.sketch == [.figureSketch])
        #expect(parameters.slopeTier == Self.complete.slopeTier)
        #expect(parameters.slopeTier == SlopeTier(tier: .care))
        #expect(parameters.weather == Self.complete.weather)
        #expect(parameters.body == Self.complete.body)
        #expect(parameters.ageLine == Self.complete.ageLine)
        #expect(parameters.figureOpacity == Self.complete.figureOpacity)
        // The position is a placeholder, not a measurement: u = 0 and no projection even though steps were read.
        #expect(parameters.position == 0)
        #expect(parameters.projectedPosition == nil)
    }

    @Test("No intraday steps (Health data unreadable): same as low wear, nothing else changes")
    func missingStepsSketchesOnlyFigure() {
        let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: .care), stepsNow: nil))
        #expect(parameters.sketch == [.figureSketch])
        #expect(parameters.slopeTier == Self.complete.slopeTier)
        #expect(parameters.weather == Self.complete.weather)
        #expect(parameters.body == Self.complete.body)
        #expect(parameters.position == 0)
        #expect(parameters.projectedPosition == nil)
    }

    @Test("Body-age calibration: body locked and figure sketched, but today's position, projection, slope and sky are real")
    func calibrationLocksOnlyBody() {
        let facts = SceneFixtures.facts(statusTier: .care, isAgeCalibrating: true, ageDisplayDelta: nil, ageLine: "Calibrating")
        let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: facts))
        #expect(parameters.sketch == [.figureSketch, .lockedBody])
        #expect(parameters.body == .level)
        #expect(parameters.position == Self.complete.position)
        #expect(parameters.projectedPosition == Self.complete.projectedPosition)
        #expect(parameters.slopeTier == Self.complete.slopeTier)
        #expect(parameters.weather == Self.complete.weather)
    }

    @Test("Travel: slope not assessed, but position, sky and body are kept")
    func travelWithholdsOnlySlope() {
        let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: .care, isTravel: true)))
        #expect(parameters.sketch == [.dashedGround])
        #expect(parameters.slopeTier == .gentle)
        #expect(parameters.weather == Self.complete.weather)
        #expect(parameters.body == Self.complete.body)
        #expect(parameters.position == Self.complete.position)
    }

    @Test("A snapshot timeline carries absolute instants: read on a later day it has no future transitions (consumers must expire it)")
    func oldTimelineHasNoFutureTransitions() {
        let inputs = GoldenDay.inputs()
        let timeline = GoldenDay.timeline(inputs)
        #expect(!timeline.isEmpty)
        let nextMorning = GoldenDay.at(day: 1, hour: 8)
        // What the Live Activity's 3 h window (`FocusSessionService.upcomingWeather`) would carry from yesterday's snapshot.
        let window = nextMorning.addingTimeInterval(SceneConstants.Forecast.forecastWindow)
        #expect(timeline.filter { $0.at > nextMorning && $0.at <= window }.isEmpty)
        // The timeline itself has no expiry: the builder keeps returning yesterday's last weather. The widget expires the
        // snapshot at the next 04:00 (`SceneWidgetPlanner.horizon`); the app screen does not yet (audit gap G1).
        let snapshot = SceneSnapshot(
            base: Self.complete, generatedAt: GoldenDay.at(day: 0, hour: 7), weatherTimeline: timeline, postureTimeline: [],
            eveningEntryAt: GoldenDay.at(day: 0, hour: 20), ageLineUntil: nil, eveningSubtitle: nil
        )
        let lastWeather = timeline.last?.weather
        #expect(SceneTimelineBuilder.parameters(at: nextMorning, snapshot: snapshot).weather == lastWeather)
    }
}
