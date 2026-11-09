import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// SceneEngine 3.10.0 (9 November 2026, Roger's decision after TestFlight 1567.2): the figure is drawn in color whenever the picture
/// has any of today's data (this morning's main sleep, a step sample today or a scored settlement), also while body age calibrates,
/// in an unsettled snapshot and after a day the watch was worn too little. The gray sketch (`figureSketch`) is left for a day with
/// none of them; the no-snapshot, locked and pending pictures are AppCore's (`SceneScreenFrame.noData`, `SessionPresentationTests`).
@Suite("3.10.0: the figure is in color whenever there is data of today")
struct FigureColorTests {

    /// The facts `SceneInputsBuilder.unsettledFacts` gives before any settlement (AppCore; built by hand here, SceneEngine has no
    /// AppCore): unscored, provisional, calibrating, wear assumed, no tier or age line.
    static func unsettledFacts(hasSleepRecord: Bool, bodyAgeOptOut: Bool = false) -> SettlementFacts {
        SettlementFacts(
            statusTier: nil, isProvisional: true, isScored: false, hasSleepRecord: hasSleepRecord, watchWornYesterday: true,
            isAgeCalibrating: true, ageDisplayDelta: nil, ageHalfWidth: 0, ageLine: "", isTravel: false, bodyAgeOptOut: bodyAgeOptOut
        )
    }

    /// Every combination of the three data signals with the flags that used to sketch the figure.
    static func grid() -> [(name: String, inputs: SceneInputs)] {
        var cases: [(String, SceneInputs)] = []
        for sleep in [false, true] {
            for scored in [false, true] {
                for steps in [nil, 6_000.0] {
                    for calibrating in [false, true] {
                        for worn in [false, true] {
                            for optOut in [false, true] {
                                let facts = SceneFixtures.facts(
                                    statusTier: scored ? .care : nil, isProvisional: !scored, isScored: scored, hasSleepRecord: sleep,
                                    watchWornYesterday: worn, isAgeCalibrating: calibrating,
                                    ageDisplayDelta: calibrating ? nil : -3, bodyAgeOptOut: optOut
                                )
                                let name = "sleep \(sleep) scored \(scored) steps \(steps != nil) calibrating \(calibrating) worn \(worn) "
                                    + "optOut \(optOut)"
                                cases.append((name, SceneFixtures.inputs(facts: facts, stepsNow: steps)))
                            }
                        }
                    }
                }
            }
        }
        return cases
    }

    @Test("Sketched exactly when none of today's data is in: no sleep record, no step sample, no score")
    func sketchedOnlyWithoutData() {
        let cases = Self.grid()
        #expect(cases.count == 64)
        for (name, inputs) in cases {
            let hasData = inputs.facts.hasSleepRecord || inputs.stepsNow != nil || inputs.facts.isScored
            #expect(SceneComposer.hasTodayData(inputs) == hasData, "\(name)")
            #expect(SceneComposer.compose(inputs).sketch.contains(.figureSketch) == !hasData, "\(name)")
        }
    }

    @Test("Calibrating with data: in color, body locked level, age line kept, position real; each signal alone is enough")
    func calibratingWithDataIsInColor() {
        let calibrating = { (sleep: Bool, scored: Bool) in
            SceneFixtures.facts(
                statusTier: scored ? .steady : nil, isProvisional: !scored, isScored: scored, hasSleepRecord: sleep,
                isAgeCalibrating: true, ageDisplayDelta: nil, ageLine: "Calibrating"
            )
        }
        let both = SceneComposer.compose(SceneFixtures.inputs(facts: calibrating(true, true)))
        #expect(both.sketch == [.lockedBody])
        #expect(both.body == .level)
        #expect(both.ageLine == "Calibrating")
        #expect(isApproximatelyEqual(both.position, 0.630, tolerance: 0.001))
        #expect(both.projectedPosition != nil)
        let signals: [(String, SettlementFacts, Double?)] = [
            ("sleep only", calibrating(true, false), nil),
            ("steps only", calibrating(false, false), 6_000),
            ("score only", calibrating(false, true), nil),
        ]
        for (name, facts, steps) in signals {
            let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: facts, stepsNow: steps))
            #expect(!parameters.sketch.contains(.figureSketch), "\(name)")
            #expect(parameters.sketch.contains(.lockedBody) && parameters.body == .level, "\(name)")
        }
    }

    @Test("An unsettled snapshot (always calibrating): in color with this morning's sleep or any steps; the full sketch with neither")
    func unsettledSnapshot() {
        let full = SceneComposer.compose(SceneFixtures.inputs(facts: Self.unsettledFacts(hasSleepRecord: true)))
        #expect(full.sketch == [.dashedGround, .lockedBody])
        #expect(full.position > 0 && full.weather == .clear)
        let stepsOnly = SceneComposer.compose(SceneFixtures.inputs(facts: Self.unsettledFacts(hasSleepRecord: false)))
        #expect(stepsOnly.sketch == [.dashedGround, .emptySky, .lockedBody])
        #expect(stepsOnly.position > 0)
        let sleepOnly = SceneComposer.compose(SceneFixtures.inputs(facts: Self.unsettledFacts(hasSleepRecord: true), stepsNow: nil))
        #expect(sleepOnly.sketch == [.dashedGround, .lockedBody])
        #expect(sleepOnly.position == 0 && sleepOnly.projectedPosition == nil)
        // Neither: the flags of the no-snapshot picture (`SceneScreenFrame.noData`), the figure at the start.
        let nothing = SceneComposer.compose(SceneFixtures.inputs(facts: Self.unsettledFacts(hasSleepRecord: false), stepsNow: nil))
        #expect(nothing.sketch == [.dashedGround, .emptySky, .figureSketch, .lockedBody])
        #expect(nothing.position == 0 && nothing.projectedPosition == nil && nothing.weather == nil)
        // Body age turned off: the same, the body lock from the opt-out.
        let optOut = Self.unsettledFacts(hasSleepRecord: false, bodyAgeOptOut: true)
        #expect(SceneComposer.compose(SceneFixtures.inputs(facts: optOut, stepsNow: nil)).sketch == nothing.sketch)
        #expect(SceneComposer.compose(SceneFixtures.inputs(facts: optOut)).sketch == [.dashedGround, .emptySky, .lockedBody])
    }

    @Test("Watch not worn yesterday but steps today: in color, the position and projection follow today's steps")
    func lowWearWithStepsIsInColor() {
        let worn = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: .care)))
        let unworn = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: .care, watchWornYesterday: false)))
        #expect(unworn.sketch.isEmpty)
        #expect(unworn == worn)
        #expect(isApproximatelyEqual(unworn.position, 0.630, tolerance: 0.001))
        #expect(unworn.projectedPosition != nil)
        // Not worn and no steps yet, last night's sleep in: in color at the start.
        let early = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(watchWornYesterday: false), stepsNow: nil))
        #expect(early.sketch.isEmpty && early.position == 0 && early.projectedPosition == nil)
    }

    @Test("No data today (stale settlement, no steps yet): the gray sketch at the start, also while calibrating or after low wear")
    func noDataIsTheSketch() {
        for calibrating in [false, true] {
            for worn in [false, true] {
                // The `.stale` rewrite: unscored, provisional, no sleep record; the chronic facts stay.
                let facts = SceneFixtures.facts(
                    statusTier: .care, isProvisional: true, isScored: false, hasSleepRecord: false, watchWornYesterday: worn,
                    isAgeCalibrating: calibrating, ageDisplayDelta: calibrating ? nil : -3
                )
                let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: facts, stepsNow: nil))
                let expected: SketchFlags = calibrating
                    ? [.dashedGround, .emptySky, .figureSketch, .lockedBody] : [.dashedGround, .emptySky, .figureSketch]
                #expect(parameters.sketch == expected, "calibrating \(calibrating) worn \(worn)")
                #expect(parameters.position == 0 && parameters.projectedPosition == nil)
                // The first step sample of the day turns it to color.
                let walked = SceneComposer.compose(SceneFixtures.inputs(facts: facts, stepsNow: 120))
                #expect(!walked.sketch.contains(.figureSketch), "calibrating \(calibrating) worn \(worn)")
            }
        }
    }

    /// SceneEngine 3.9.0's flags and position (the composer before this change), for the bitwise claim below.
    static func legacy(_ inputs: SceneInputs) -> (sketch: SketchFlags, placeholder: Bool) {
        let facts = inputs.facts
        var sketch: SketchFlags = []
        let placeholder = inputs.stepsNow == nil || !facts.watchWornYesterday
        if placeholder { sketch.insert(.figureSketch) }
        if facts.bodyAgeOptOut {
            sketch.insert(.lockedBody)
        } else if facts.isAgeCalibrating {
            sketch.insert([.figureSketch, .lockedBody])
        }
        return (sketch, placeholder)
    }

    @Test("Where calibration and low wear do not apply and steps are in, or no data is in at all, the figure is as in 3.9.0")
    func unchangedOutsideTheDecision() {
        let figureFlags: SketchFlags = [.figureSketch, .lockedBody]
        var unchanged = 0
        for (name, inputs) in Self.grid() {
            let facts = inputs.facts
            let calibrationSketch = facts.isAgeCalibrating && !facts.bodyAgeOptOut
            let applies = !calibrationSketch && facts.watchWornYesterday && inputs.stepsNow != nil
            guard applies || !SceneComposer.hasTodayData(inputs) else { continue }
            unchanged += 1
            let composed = SceneComposer.compose(inputs)
            let old = Self.legacy(inputs)
            #expect(composed.sketch.intersection(figureFlags) == old.sketch, "\(name)")
            if old.placeholder { #expect(composed.position == 0 && composed.projectedPosition == nil, "\(name)") }
        }
        // 12 with steps (worn, no calibration sketch) and 8 with no data at all.
        #expect(unchanged == 20)
    }
}
