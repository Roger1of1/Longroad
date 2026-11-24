import Testing
@testable import AppPresentation

/// What the scene Home draws in each state (U-1 step 1, UI plan lane 3 part 2). Pure: also built and run on Linux.
@Suite("SceneHomeSketch: the scene Home's first-run, no-data and pending states")
struct SceneHomeSketchTests {

    @Test("The first run: paper, the words and both links, the strip; no notes, no handle")
    func firstRun() {
        let plan = SceneHomeSketch.plan(isPendingEntitlement: false, drawsLastScene: true, isFirstRun: true, paintsWash: false)
        #expect(plan == SceneHomeSketch.Plan(
            onPaper: true, showsWords: true, notes: .none, showsHandle: false, showsStrip: true, showsWhenLink: true
        ))
    }

    @Test("A settled morning without a sleep record: paper, only the notes with a reading, the handle; a painted one: everything")
    func settled() {
        let sketch = SceneHomeSketch.plan(isPendingEntitlement: false, drawsLastScene: true, isFirstRun: false, paintsWash: false)
        #expect(sketch.onPaper && sketch.notes == .withReadingsOnly && sketch.showsHandle && !sketch.showsWhenLink)
        let painted = SceneHomeSketch.plan(isPendingEntitlement: false, drawsLastScene: true, isFirstRun: false, paintsWash: true)
        #expect(!painted.onPaper && painted.notes == .all && painted.showsHandle && painted.showsStrip && painted.showsWords)
    }

    @Test("The entitlement pending: the picture and the header only; the paper without the last scene")
    func pending() {
        let last = SceneHomeSketch.plan(isPendingEntitlement: true, drawsLastScene: true, isFirstRun: false, paintsWash: true)
        #expect(!last.onPaper && !last.showsWords && last.notes == .none && !last.showsHandle && !last.showsStrip && !last.showsWhenLink)
        let none = SceneHomeSketch.plan(isPendingEntitlement: true, drawsLastScene: false, isFirstRun: false, paintsWash: true)
        #expect(none.onPaper && !none.showsWords && !none.showsStrip)
    }
}
