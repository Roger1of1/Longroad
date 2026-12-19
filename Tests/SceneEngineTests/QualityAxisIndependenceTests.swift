import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// LP5 (22 October 2026, docs/research/2026-10-22-lp5-quality-freshness-audit.md): each quality/freshness rule in
/// `SceneComposer` touches only its own axis. A missing or stale daily input dashes the slope or blanks the sky but keeps the
/// chronic body-age information (body shape, age line, opacity); body-age calibration locks the body while the composed position
/// and projection stay real. Since SceneEngine 3.10.0 (9 November 2026, Roger) low watch wear yesterday changes nothing in the
/// picture, missing steps only hold the position at the start, and the figure is sketched only with none of today's data, so
/// `figureSketch` again means "the position is a placeholder" (audit gap G6 closed). The sketch table itself is pinned in
/// `SceneComposerTests`; these tests pin the "everything else stays" half by comparing each degraded composition with the complete
/// one, field by field.
@Suite("LP5: quality and freshness rules stay on their own axis")
struct QualityAxisIndependenceTests {

    /// The complete day the degraded compositions are compared with (tier Care so the slope is not the gentle fallback).
    private static let complete = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: .care)))

    @Test("Stale-shaped facts (provisional, unscored, no sleep record): slope dashed and sky blank, chronic body information kept")
    func staleSettlementKeepsChronicBody() {
        // Composer-level only: the facts are built by hand to mirror what AppCore's `.stale` rewrite produces. The rewrite itself
        // (age line, delta and interval carried over) is pinned in `ReportSceneConsistencyTests.staleRewriteKeepsChronicFacts`.
        let facts = SceneFixtures.facts(
            statusTier: .care, isProvisional: true, isScored: false, hasSleepRecord: false, ageHalfWidth: 2.25
        )
        let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: facts))
        #expect(parameters.sketch == [.dashedGround, .emptySky])
        #expect(parameters.slopeTier == .steady, "an old tier is not drawn as today's slope")
        #expect(parameters.weather == nil, "no forecast without last night's sleep")
        // Chronic axis: weekly body shape, age line and interval opacity are untouched.
        #expect(parameters.body == Self.complete.body)
        #expect(parameters.body != .level)
        #expect(parameters.ageLine == facts.ageLine)
        // Interval opacity still follows the settlement's half-width (2.25 -> 0.85), not reset to solid; the default 1.5 would give
        // 1.0 and could not tell "kept" from "reset".
        #expect(isApproximatelyEqual(parameters.figureOpacity, 0.85, tolerance: 1e-12))
        #expect(parameters.figureOpacity < Self.complete.figureOpacity)
        // Today's live axis: the position still follows today's steps (rested origin, same as the complete day on this ladder).
        #expect(!parameters.sketch.contains(.figureSketch))
        #expect(parameters.position == Self.complete.position)
    }

    @Test("Pending morning score (provisional, sleep record present): only the slope is withheld; sky, body and position kept")
    func pendingScoreWithholdsOnlySlope() {
        let facts = SceneFixtures.facts(statusTier: .care, isProvisional: true, isScored: false)
        let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: facts))
        #expect(parameters.sketch == [.dashedGround])
        #expect(parameters.slopeTier == .steady)
        #expect(parameters.weather == Self.complete.weather)
        #expect(parameters.body == Self.complete.body)
        #expect(parameters.ageLine == Self.complete.ageLine)
        #expect(parameters.position == Self.complete.position)
        #expect(parameters.projectedPosition == Self.complete.projectedPosition)
    }

    @Test("Low watch wear yesterday (3.10.0): the picture is the complete day's; the wear is said only in the details")
    func lowWearChangesNothingInThePicture() {
        let facts = SceneFixtures.facts(statusTier: .care, watchWornYesterday: false)
        let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: facts))
        #expect(parameters == Self.complete)
        #expect(parameters.sketch.isEmpty)
        #expect(parameters.slopeTier == SlopeTier(tier: .care))
        // Today's steps are today's data: the position and the projection follow them, and the figure is in color.
        #expect(parameters.position > 0)
        #expect(parameters.projectedPosition != nil)
    }

    @Test("No intraday steps (Health data unreadable, sleep record in): the figure is in color at the start, nothing else changes")
    func missingStepsHoldOnlyThePosition() {
        let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: .care), stepsNow: nil))
        #expect(parameters.sketch.isEmpty, "this morning's sleep is today's data")
        #expect(parameters.slopeTier == Self.complete.slopeTier)
        #expect(parameters.weather == Self.complete.weather)
        #expect(parameters.body == Self.complete.body)
        #expect(parameters.position == 0)
        #expect(parameters.projectedPosition == nil)
    }

    @Test("Body-age calibration (3.10.0) locks the body; the figure is in color, and position, projection, slope and sky stay real")
    func calibrationLocksBodyOnly() {
        let facts = SceneFixtures.facts(statusTier: .care, isAgeCalibrating: true, ageDisplayDelta: nil, ageLine: "Calibrating")
        let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: facts))
        #expect(parameters.sketch == [.lockedBody])
        #expect(parameters.body == .level)
        #expect(parameters.ageLine == "Calibrating", "the calibrating line the figure's tap shows in the widget is kept")
        #expect(parameters.position > 0)
        #expect(parameters.position == Self.complete.position)
        #expect(parameters.projectedPosition == Self.complete.projectedPosition)
        #expect(parameters.slopeTier == Self.complete.slopeTier)
        #expect(parameters.weather == Self.complete.weather)
    }

    @Test("Travel: slope not assessed, but position, sky and body are kept")
    func travelWithholdsOnlySlope() {
        let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: .care, isTravel: true)))
        #expect(parameters.sketch == [.dashedGround])
        #expect(parameters.slopeTier == .steady)
        #expect(parameters.weather == Self.complete.weather)
        #expect(parameters.body == Self.complete.body)
        #expect(parameters.position == Self.complete.position)
    }

    @Test("A snapshot timeline has no expiry: read the next morning, the builder still returns yesterday's last weather")
    func oldTimelineIsNotExpiredByBuilder() {
        let inputs = GoldenDay.inputs()
        let timeline = GoldenDay.timeline(inputs)
        #expect(!timeline.isEmpty)
        let nextMorning = GoldenDay.at(day: 1, hour: 8)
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
