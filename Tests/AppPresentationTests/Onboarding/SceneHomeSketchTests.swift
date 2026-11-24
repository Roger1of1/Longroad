import Testing
@testable import AppPresentation

/// What the scene Home draws in each state (U-1 step 1, UI plan lane 3 part 2). Pure: also built and run on Linux.
@Suite("SceneHomeSketch: the scene Home's first-run, no-data and pending states")
struct SceneHomeSketchTests {

    @Test("The first run: paper, the words and both links, the strip; no notes, no handle")
    func firstRun() {
        let plan = SceneHomeSketch.plan(isPendingEntitlement: false, drawsLastScene: true, hasSettledSnapshot: false, paintsWash: false)
        #expect(plan == SceneHomeSketch.Plan(
            onPaper: true, showsWords: true, notes: .none, showsHandle: false, showsStrip: true, showsWhenLink: true
        ))
    }

    /// The first run is no settled picture, whatever the line says: a notice, a setup prompt ("Not now" on Health), the trial's
    /// last day, a subtitle or nothing at all outrank or replace `.firstRun` on the line, and the page is the first run's still.
    @Test("The first run under any line: words, no notes, no handle, the strip and the links", arguments: [
        SceneChromeState.firstRun(.fetchingHistory), .firstRun(.waitingForFirstScore), .setup(.completeProfileInHealth),
        .setup(.connectWhoop), .notice(.startFailed), .trialEndingSoon, .subtitle("Waiting on sleep data"), .empty,
    ])
    func firstRunUnderAnyLine(chrome: SceneChromeState) {
        for paints in [false, true] {
            let plan = SceneHomeSketch.plan(chrome: chrome, hasSettledSnapshot: false, paintsWash: paints)
            #expect(plan == SceneHomeSketch.Plan(
                onPaper: !paints, showsWords: true, notes: .none, showsHandle: false, showsStrip: true, showsWhenLink: true
            ), "\(chrome), paints \(paints)")
        }
    }

    /// Pen blue belongs to paper; words on the painting take the painting's ink, the first run's links and the backfill's rule
    /// included.
    @Test("The pen's marks (links, the backfill's rule): pen on paper, the words' ink over a painted picture; settled, the rule only")
    func linksInk() {
        let onPaper = SceneHomeSketch.plan(isPendingEntitlement: false, drawsLastScene: true, hasSettledSnapshot: false, paintsWash: false)
        #expect(onPaper.showsWhenLink && !onPaper.penTakesWordsInk)
        let painted = SceneHomeSketch.plan(isPendingEntitlement: false, drawsLastScene: true, hasSettledSnapshot: false, paintsWash: true)
        #expect(painted.showsWhenLink && painted.penTakesWordsInk)
        // Settled: no first-run links and no backfill's rule; the property only says which ink such a mark would take.
        let settledPainted = SceneHomeSketch.plan(isPendingEntitlement: false, drawsLastScene: true, hasSettledSnapshot: true, paintsWash: true)
        #expect(!settledPainted.showsWhenLink && settledPainted.penTakesWordsInk)
        let settledPaper = SceneHomeSketch.plan(isPendingEntitlement: false, drawsLastScene: true, hasSettledSnapshot: true, paintsWash: false)
        #expect(!settledPaper.showsWhenLink && !settledPaper.penTakesWordsInk)
    }

    @Test("A settled picture is never the first run, whatever the line says")
    func settledUnderAnyLine() {
        for chrome: SceneChromeState in [.setup(.connectWhoop), .notice(.startFailed), .trialEndingSoon, .subtitle("x"), .empty] {
            let plan = SceneHomeSketch.plan(chrome: chrome, hasSettledSnapshot: true, paintsWash: true)
            #expect(plan.showsHandle && plan.notes == .all && !plan.showsWhenLink, "\(chrome)")
        }
    }

    @Test("Pending comes first, on the first run too")
    func pendingFirst() {
        let plan = SceneHomeSketch.plan(chrome: .pendingEntitlement(drawsLastScene: false), hasSettledSnapshot: false, paintsWash: false)
        #expect(plan.onPaper && !plan.showsWords && !plan.showsStrip && !plan.showsWhenLink && !plan.showsHandle)
    }

    @Test("A settled morning without a sleep record: paper, only the notes with a reading, the handle; a painted one: everything")
    func settled() {
        let sketch = SceneHomeSketch.plan(isPendingEntitlement: false, drawsLastScene: true, hasSettledSnapshot: true, paintsWash: false)
        #expect(sketch.onPaper && sketch.notes == .withReadingsOnly && sketch.showsHandle && !sketch.showsWhenLink)
        let painted = SceneHomeSketch.plan(isPendingEntitlement: false, drawsLastScene: true, hasSettledSnapshot: true, paintsWash: true)
        #expect(!painted.onPaper && painted.notes == .all && painted.showsHandle && painted.showsStrip && painted.showsWords)
    }

    @Test("The entitlement pending: the picture and the header only; the paper without the last scene")
    func pending() {
        let last = SceneHomeSketch.plan(isPendingEntitlement: true, drawsLastScene: true, hasSettledSnapshot: true, paintsWash: true)
        #expect(!last.onPaper && !last.showsWords && last.notes == .none && !last.showsHandle && !last.showsStrip && !last.showsWhenLink)
        let none = SceneHomeSketch.plan(isPendingEntitlement: true, drawsLastScene: false, hasSettledSnapshot: true, paintsWash: true)
        #expect(none.onPaper && !none.showsWords && !none.showsStrip)
    }
}
