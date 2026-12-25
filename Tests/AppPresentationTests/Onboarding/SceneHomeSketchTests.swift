import Testing
@testable import AppPresentation

/// What the scene Home draws in each state (U-1 step 1, UI plan lane 3 part 2). Pure: also built and run on Linux. Since 1 December
/// 2026 the scene Home has no notes (D-UI-23); what the plan said of them is now only whether the picture's own taps open pages.
@Suite("SceneHomeSketch: the scene Home before the first picture, on a morning without data and pending")
struct SceneHomeSketchTests {

    @Test("Before the first picture: paper, the words, the strip; no handle, no taps on the picture")
    func firstRun() {
        let plan = SceneHomeSketch.plan(isPendingEntitlement: false, drawsLastScene: true, hasSettledSnapshot: false, paintsWash: false)
        #expect(plan == SceneHomeSketch.Plan(
            onPaper: true, showsWords: true, pictureOpensPages: false, showsHandle: false, showsStrip: true
        ))
    }

    /// Before the first settled picture, whatever the line says: a notice, a setup prompt, the trial's last day, a subtitle or nothing at
    /// all outrank or replace `.firstRun` on the line. Since 25 December 2026 a sample day stands in this page's place then (D-UI-25), but
    /// for a focus session; the two links that stood under the words ("See an example", "What to expect") went with that.
    @Test("Before the first picture, under any line: the words and the strip, no handle, no taps on the picture", arguments: [
        SceneChromeState.firstRun(.fetchingHistory), .firstRun(.waitingForFirstScore), .setup(.completeProfileInHealth),
        .setup(.connectWhoop), .notice(.startFailed), .trialEndingSoon, .subtitle("Waiting on sleep data"), .empty,
    ])
    func firstRunUnderAnyLine(chrome: SceneChromeState) {
        for paints in [false, true] {
            let plan = SceneHomeSketch.plan(chrome: chrome, hasSettledSnapshot: false, paintsWash: paints)
            #expect(plan == SceneHomeSketch.Plan(
                onPaper: !paints, showsWords: true, pictureOpensPages: false, showsHandle: false, showsStrip: true
            ), "\(chrome), paints \(paints)")
        }
    }

    /// Pen blue belongs to paper; what the pen sets on the painting takes the words' ink.
    @Test("The pen's marks in the words' column: pen on paper, the words' ink over a painted picture", arguments: [false, true])
    func penInk(hasSettledSnapshot: Bool) {
        for paints in [false, true] {
            let plan = SceneHomeSketch.plan(
                isPendingEntitlement: false, drawsLastScene: true, hasSettledSnapshot: hasSettledSnapshot, paintsWash: paints
            )
            #expect(plan.penTakesWordsInk == paints)
        }
    }

    @Test("A settled picture is never the first run, whatever the line says")
    func settledUnderAnyLine() {
        for chrome: SceneChromeState in [.setup(.connectWhoop), .notice(.startFailed), .trialEndingSoon, .subtitle("x"), .empty] {
            let plan = SceneHomeSketch.plan(chrome: chrome, hasSettledSnapshot: true, paintsWash: true)
            #expect(plan.showsHandle && plan.pictureOpensPages, "\(chrome)")
        }
    }

    @Test("Pending comes first, on the first run too")
    func pendingFirst() {
        let plan = SceneHomeSketch.plan(chrome: .pendingEntitlement(drawsLastScene: false), hasSettledSnapshot: false, paintsWash: false)
        #expect(plan.onPaper && !plan.showsWords && !plan.showsStrip && !plan.showsHandle)
        #expect(!plan.pictureOpensPages)
    }

    @Test("A settled morning, without a sleep record on paper or painted: the words, the handle, the strip and the picture's taps")
    func settled() {
        let sketch = SceneHomeSketch.plan(isPendingEntitlement: false, drawsLastScene: true, hasSettledSnapshot: true, paintsWash: false)
        #expect(sketch.onPaper && sketch.pictureOpensPages && sketch.showsHandle)
        let painted = SceneHomeSketch.plan(isPendingEntitlement: false, drawsLastScene: true, hasSettledSnapshot: true, paintsWash: true)
        #expect(!painted.onPaper && painted.pictureOpensPages && painted.showsHandle && painted.showsStrip && painted.showsWords)
    }

    @Test("The entitlement pending: the picture and the header only; the paper without the last scene")
    func pending() {
        let last = SceneHomeSketch.plan(isPendingEntitlement: true, drawsLastScene: true, hasSettledSnapshot: true, paintsWash: true)
        #expect(!last.onPaper && !last.showsWords && !last.pictureOpensPages && !last.showsHandle && !last.showsStrip)
        let none = SceneHomeSketch.plan(isPendingEntitlement: true, drawsLastScene: false, hasSettledSnapshot: true, paintsWash: true)
        #expect(none.onPaper && !none.showsWords && !none.showsStrip)
    }
}
