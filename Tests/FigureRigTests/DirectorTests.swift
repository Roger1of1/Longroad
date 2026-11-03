import Foundation
import Testing
@testable import FigureRig

/// The parts lab's director runs (`tools/figure-rig/fixtures/lab-director.json`, written by
/// `tools/figure-rig/export_clip_poses.js` from `createDirector` in `lab/editor-states.js` over `clips/states.json`): scripts of
/// triggers and routes, stepped at 1/240 s, with the director's changes of state and every step's player events.
struct DirectorFixture: Decodable {
    struct Command: Decodable {
        let step: Int
        let op: String
        let arg: String
    }

    struct Change: Decodable, Equatable {
        let step: Int
        let from: String?
        let to: String
        let how: String
    }

    struct EventRecord: Decodable, Equatable {
        let step: Int
        let name: String
        let source: String
    }

    struct Sample: Decodable {
        let step: Int
        let state: String
        let pending: String?
        let root: Double
        let hip: [Double]
    }

    struct Run: Decodable {
        let name: String
        let x: Double
        let slopeDegrees: Double
        let seed: UInt32
        let steps: Int
        let script: [Command]
        let states: [Change]
        let events: [EventRecord]
        let locomotion: [ClipFixture.Locomotion]
        let samples: [Sample]
    }

    let stepHz: Double
    let runs: [Run]

    static func load() throws -> DirectorFixture {
        let url = ClipFixture.repository.appendingPathComponent("tools/figure-rig/fixtures/lab-director.json")
        return try JSONDecoder().decode(DirectorFixture.self, from: Data(contentsOf: url))
    }

    /// The lab's state table, read against the bundled clips.
    static func states() throws -> FigureStates {
        let url = ClipFixture.repository.appendingPathComponent("examples/character-parts-lab/clips/states.json")
        return try FigureStates(json: Data(contentsOf: url), clips: try FigureClipLibrary.loadBundled())
    }
}

@Suite("FigureDirector")
struct DirectorTests {
    @Test("the lab's states.json reads: states in file order, transitions, defaults")
    func reads() throws {
        let s = try DirectorFixture.states()
        #expect(s.initial == "walk" && s.seed == 7)
        #expect(s.stateOrder == ["walk", "stand", "scratch", "stretch", "sit_down", "sit_idle", "stand_up"])
        #expect(s.states["sit_idle"]?.loop == true && s.states["sit_down"]?.loop == false && s.states["walk"]?.locomotion == .walk)
        let first = try #require(s.transitions.first)
        #expect(first.from == "walk" && first.to == "stand" && first.trigger == "stop" && first.footPlant && first.canInterrupt && first.weight == 1)
        #expect(s.transitions.contains { $0.trigger == "idle" && $0.weight == 2 })
        #expect(s.transitions.contains { !$0.canInterrupt && $0.trigger == "go" })
        #expect(s.route(from: "sit_idle", to: "walk").map { $0.map { s.transitions[$0].to } } == ["stand_up", "stand", "walk"])
        #expect(s.route(from: "walk", to: "walk") == [])
    }

    @Test("what the format forbids is refused (the lab's parseStates cases)")
    func rejects() throws {
        let url = ClipFixture.repository.appendingPathComponent("examples/character-parts-lab/clips/states.json")
        let clips = try FigureClipLibrary.loadBundled()
        let good = try ClipJSON(Data(contentsOf: url)).tree
        func edited(_ change: (inout [String: FigureClip.Value]) -> Void) -> FigureClip.Value {
            var o = good.object!
            change(&o)
            return .object(o)
        }
        func transition(_ t: [String: FigureClip.Value]) -> (inout [String: FigureClip.Value]) -> Void {
            { o in o["transitions"] = .array(o["transitions"]!.array! + [.object(t)]) }
        }
        let cases: [(String, (inout [String: FigureClip.Value]) -> Void)] = [
            ("either clip or locomotion", { o in
                var states = o["states"]!.object!
                states["walk"] = .object(["locomotion": .string("walk"), "clip": .string("stretch")])
                o["states"] = .object(states)
            }),
            ("no clip", { o in
                var states = o["states"]!.object!
                states["sit_idle"] = .object(["clip": .string("no_such_clip")])
                o["states"] = .object(states)
            }),
            ("after is for automatic", transition(["from": .string("stand"), "to": .string("walk"), "trigger": .string("go"), "after": .number(2)])),
            ("no trigger", transition(["from": .string("stand"), "to": .string("walk"), "trigger": .string("nope")])),
            ("weight must be > 0", transition(["from": .string("stand"), "to": .string("walk"), "trigger": .string("go"), "weight": .number(0)])),
            ("needs a trigger", transition(["from": .string("*"), "to": .string("walk")])),
            ("initial", { o in o["initial"] = .string("nowhere") }),
            ("format", { o in o["format"] = .string("longroad-clip") }),
        ]
        #expect(throws: Never.self) { try FigureStates(parsing: good, clips: clips) }
        for (expected, change) in cases {
            do {
                _ = try FigureStates(parsing: edited(change), clips: clips)
                Issue.record("read: \(expected)")
            } catch let error as FigureClip.FormatError {
                #expect(error.description.contains(expected), "\(error)")
            }
        }
    }

    @Test("the director follows the lab's, step for step: the same changes of state, events and locomotion", arguments: 0..<5)
    func golden(_ index: Int) throws {
        let fixture = try DirectorFixture.load()
        let run = fixture.runs[index]
        let clips = try FigureClipLibrary.loadBundled()
        let player = FigureActionPlayer(parameters: WalkParameters(labBody: 0, labSpirit: 1, gait: .c, slopeDegrees: run.slopeDegrees),
                                        clips: clips, seed: run.seed)
        var director = FigureDirector(states: try DirectorFixture.states(), player: player, x: run.x)
        director.start()
        var changes: [DirectorFixture.Change] = [], events: [DirectorFixture.EventRecord] = []
        var locomotion: [ClipFixture.Locomotion] = []
        var samples = run.samples[...]
        var worst = 0.0
        for step in 1...run.steps {
            for c in run.script where c.step == step {
                if c.op == "fire" { director.fire(c.arg) } else { director.travel(to: c.arg) }
            }
            let r = director.advance(by: 1 / fixture.stepHz)
            changes += r.changes.map { DirectorFixture.Change(step: step, from: $0.from, to: $0.to, how: $0.how) }
            events += r.events.map { DirectorFixture.EventRecord(step: step, name: $0.name, source: $0.source) }
            let loco = ClipFixture.labName(director.player.locomotion)
            if locomotion.last?.loco != loco { locomotion.append(ClipFixture.Locomotion(step: step, loco: loco)) }
            if let sample = samples.first, sample.step == step {
                samples = samples.dropFirst()
                #expect(director.state == sample.state && director.pending?.to == sample.pending, "\(run.name) at step \(step)")
                worst = max(worst, abs(director.player.distance - sample.root),
                            ClipGoldenTests.distance(director.player.current.joints.hip, sample.hip))
            }
        }
        #expect(changes == run.states, "\(run.name): \(changes.map { "\($0.to)(\($0.how))@\($0.step)" })")
        #expect(events == run.events, "\(run.name): events differ")
        #expect(locomotion == run.locomotion, "\(run.name): locomotion differs")
        #expect(worst < ClipGoldenTests.pointTolerance, "\(run.name): the figure is \(worst) px from the lab's")
        print("DIRECTOR \(run.name): \(changes.map { "\($0.to)(\($0.how))@\($0.step)" }.joined(separator: " > ")); \(worst) px")
    }

    @Test("deterministic: the same table, seed and calls give the same run; weighted picks follow the seed")
    func deterministic() throws {
        let states = try DirectorFixture.states()
        func picks(seed: UInt32) -> [String] {
            var s = states
            s.seed = seed
            var director = FigureDirector(states: s, player: FigureActionPlayer(parameters: WalkParameters(labBody: 0, labSpirit: 1, gait: .c, slopeDegrees: 0)))
            director.start()
            var out: [String] = []
            for step in 1...(16 * 30) {
                if step == 12 { director.fire("stop") }
                if step % 120 == 0 { director.fire("idle") }
                let r = director.advance(by: 1.0 / 30)
                out += r.changes.filter { $0.how == "idle" }.map(\.to)
            }
            return out
        }
        let a = picks(seed: 3), b = picks(seed: 3)
        #expect(a == b && a.count >= 3)
        let all = Set((0..<6).flatMap { picks(seed: UInt32($0)) })
        #expect(all == ["scratch", "stretch"])
    }
}
