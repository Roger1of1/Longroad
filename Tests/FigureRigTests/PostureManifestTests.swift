import Foundation
import Testing
@testable import FigureRig

/// The postures manifest (`FigurePostures`, `Resources/postures.json`) and the stage's posture program.
@Suite("Postures manifest")
struct PostureManifestTests {
    static let sitting = FigurePostures.Clips(enter: "sit_down", hold: "sit_idle", exit: "stand_up", stillClip: "sit_idle", stillAt: 1)

    /// What the bundled manifest has each posture play: standing breathes (Roger, 4 November 2026); resting and reading sit on the
    /// ground and running runs (9 November 2026; reconciled with the main line's standing reading and walking run on 10 November
    /// 2026). No posture draws the still.
    static let breathing = FigurePostures.Clips(hold: "idle_breathe", stillClip: "idle_breathe", stillAt: 0)
    static let groundRest = FigurePostures.Clips(enter: "sit_ground_down", hold: "sit_ground_idle", exit: "sit_ground_up",
                                                 stillClip: "sit_ground_idle", stillAt: 0)
    static let groundRead = FigurePostures.Clips(enter: "sit_ground_down", hold: "read_ground_idle", exit: "sit_ground_up",
                                                 stillClip: "read_ground_idle", stillAt: 2)

    @Test("the bundled manifest: the walk for walking, the run for running, the breath for standing, the ground seat for resting and reading")
    func bundled() throws {
        let url = try #require(Bundle.module.url(forResource: "postures", withExtension: "json"))
        let read = try FigurePostures(json: Data(contentsOf: url))
        #expect(read == FigurePostures.bundled)
        #expect(read.checked(against: .bundled) == read, "every clip it names is bundled, every hold loops")
        let want: [String: FigurePostures.Plan] = ["walking": .walk, "standing": .clips(Self.breathing), "running": .run,
                                                   "reading": .clips(Self.groundRead), "resting": .clips(Self.groundRest)]
        for posture in FigurePostures.postureNames.sorted() {
            #expect(FigurePostures.bundled.plan(posture) == want[posture], "\(posture)")
        }
        #expect(FigureClipLibrary.bundled["idle_breathe"]?.loop?.cyclic == true, "the breath loops without a seam")
        for name in ["sit_ground_idle", "read_ground_idle"] {
            #expect(FigureClipLibrary.bundled[name]?.loop?.cyclic == true, "\(name) loops without a seam")
        }
    }

    @Test("the reading book: held where reading sits or is drawn, not where it stands and breathes, walks or runs")
    func readingBook() {
        #expect(FigurePostures.bundled.readingHoldsBook(), "the bundled manifest: the ground seat brings the book up")
        func manifest(reading plan: FigurePostures.Plan) -> FigurePostures {
            var manifest = FigurePostures.bundled
            manifest.figures["young"]?.postures["reading"] = plan
            return manifest
        }
        #expect(manifest(reading: .drawn).readingHoldsBook(), "the PSD's reading pose holds it")
        #expect(manifest(reading: .clips(Self.sitting)).readingHoldsBook(), "any seated hold")
        // Release's reading for a day (9 November 2026): the standing breath, the far hand behind the near arm.
        #expect(!manifest(reading: .clips(Self.breathing)).readingHoldsBook(), "the stand holds none")
        #expect(!manifest(reading: .walk).readingHoldsBook() && !manifest(reading: .run).readingHoldsBook())
        #expect(!manifest(reading: .clips(FigurePostures.Clips(hold: "no_such_clip"))).readingHoldsBook(), "a clip the bundle lacks")
    }

    @Test("a clips plan reads, falls back to the drawn pose when a clip is missing or its hold has no loop, and refuses bad entries")
    func reading() throws {
        func manifest(_ reading: String, figureArt: String = "first_psd") -> String {
            """
            { "format": "longroad-postures", "version": 1, "figure": "young",
              "figures": { "young": { "art": "\(figureArt)", "postures": { "walking": { "plays": "walk" }, "reading": \(reading) } } } }
            """
        }
        let sit = try FigurePostures(json: Data(manifest(#"{ "plays": "clips", "enter": "sit_down", "hold": "sit_idle", "exit": "stand_up", "still": { "clip": "sit_idle", "t": 1 } }"#).utf8))
        #expect(sit.plan("reading") == .clips(Self.sitting))
        #expect(sit.checked(against: .bundled).plan("reading") == .clips(Self.sitting))
        #expect(sit.plan("resting") == .drawn && sit.plan("walking") == .walk)
        let noLoop = try FigurePostures(json: Data(manifest(#"{ "plays": "clips", "hold": "sit_down" }"#).utf8))
        #expect(noLoop.checked(against: .bundled).plan("reading") == .drawn, "a hold without a loop")
        let missing = try FigurePostures(json: Data(manifest(#"{ "plays": "clips", "hold": "read_book" }"#).utf8))
        #expect(missing.checked(against: .bundled).plan("reading") == .drawn, "a clip the bundle lacks")
        // A figure whose art FigureRig cannot draw yet falls back to the default plans.
        let other = try FigurePostures(json: Data(manifest(#"{ "plays": "clips", "hold": "sit_idle" }"#, figureArt: "old").utf8))
        #expect(other.plan("reading") == .drawn)
        #expect(sit.plan("running") == .drawn, "running plays the run only when the manifest says so")
        for bad in [#"{ "plays": "walk" }"#, #"{ "plays": "run" }"#, #"{ "plays": "dance" }"#, #"{ "plays": "clips" }"#, #"{ "plays": "drawn", "extra": 1 }"#,
                    #"{ "plays": "clips", "hold": "Sit" }"#, #"{ "plays": "clips", "hold": "sit_idle", "still": { "clip": "sit_idle", "t": -1 } }"#] {
            #expect(throws: FigurePostures.FormatError.self, "\(bad)") { try FigurePostures(json: Data(manifest(bad).utf8)) }
        }
        #expect(throws: FigurePostures.FormatError.self) {
            try FigurePostures(json: Data(#"{ "format": "longroad-postures", "version": 2, "figure": "a", "figures": {} }"#.utf8))
        }
        // Running may walk where a manifest asks for the walk instead of the run (as Release's did on 9 November 2026, before
        // the run cycle); reading may not.
        let running = try FigurePostures(json: Data("""
            { "format": "longroad-postures", "version": 1, "figure": "young",
              "figures": { "young": { "art": "first_psd", "postures": { "running": { "plays": "walk" } } } } }
            """.utf8))
        #expect(running.plan("running") == .walk && FigurePostures.walkingPostures == ["walking", "running"])
    }

    @Test("the stage's posture program sits down, holds sit_idle until it is left, then stands up and stands")
    func stage() {
        var stage = FigureActionStage(program: .posture(Self.sitting), time: 0)
        var held = false
        for k in 1...(30 * 8) {
            stage.advance(to: Double(k) / 30)
            held = held || stage.engine.playing.contains { $0.clip == "sit_idle" && $0.held }
        }
        #expect(held, "sit_idle is held")
        #expect(stage.engine.isBusy && !stage.hasLeft, "still seated")
        stage.leave()
        var stoodUp = false
        for k in (30 * 8 + 1)...(30 * 16) {
            stage.advance(to: Double(k) / 30)
            stoodUp = stoodUp || stage.engine.playing.contains { $0.clip == "stand_up" }
            if stage.hasLeft { break }
        }
        #expect(stoodUp && stage.hasLeft, "stood up and left")
        // The skeleton a blend reads is the pose's: the drawn frame lands every part at its box.
        let drawn = FigureRigFrame.drawn(ground: FigureJoints.Point(x: 859.25, y: 1445), slopeDegrees: 0).pose()
        for part in drawn.parts {
            let box = part.part.artBox
            for strip in part.strips {
                let p = strip.transform.apply(x: strip.source.x, y: strip.source.y)
                let want = (x: box.x + strip.source.x - FigureOrigin.drawnHip.x, y: box.y + strip.source.y - 1445)
                #expect(abs(p.x - want.x) < 1e-6 && abs(p.y - want.y) < 1e-6, "\(part.part)")
            }
        }
    }
}
