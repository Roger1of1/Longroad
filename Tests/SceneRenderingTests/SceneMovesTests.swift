import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The drawn figure's moves (2 December 2026; Roger: the standing figure should change every few seconds, composed from packs of
/// moves that can be reused, "把那些动作的组件包去把它组合起来"): the moves table (`SceneMoves`, tools/drawn-moves/moves.json) and
/// what it refuses, a composition resolved against the drawn clips (`SceneFrameTable.idleCell(_:age:)`), the moves it plays from
/// a glance on (`SceneIdleTimeline`, `SceneIdleGlances`), the playhead's runs, and the repository's own table. Foundation only,
/// so it runs on Linux (tools/linux-check/Package.swift.linux).
@Suite("Drawn Home: the moves table, the idle timeline and its glances")
struct SceneMovesTests {

    private static let root: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    /// The repository's table of the drawn Home's frames.
    private static let table: SceneFrameTable? = {
        guard let data = try? Data(contentsOf: root.appendingPathComponent("App/DrawnHome/drawn-home.json")) else { return nil }
        return try? SceneFrameTable.read(data)
    }()

    /// A whole minute in seconds since the reference date.
    private static let minute: TimeInterval = 812_345_640

    // MARK: - Compositions for the timeline

    private static let stretch = SceneIdleCell.Pick(
        move: "child.stretch", weight: 0.5, clip: "child.walkStopStretch", fps: 10, frames: Array(44...74), hold: (14, 0...0.6),
        cooldown: 10...20
    )
    private static let shift = SceneIdleCell.Pick(
        move: "child.shiftWeight", weight: 2, clip: "child.shift", fps: 15, frames: Array(0..<20), cooldown: 4...8
    )
    private static let breath = SceneIdleCell.Pick(
        move: "child.deepBreath", weight: 1, clip: "child.breath", fps: 15, frames: Array(0..<30), cooldown: 6...12
    )

    private static func cell(_ picks: [SceneIdleCell.Pick]) -> SceneIdleCell {
        SceneIdleCell(key: "child.standing", rest: "child.stand", first: 1...3, every: 3...8, picks: picks)
    }

    /// The plays of `timeline` over `seconds` from its anchor, in order, each once.
    private static func plays(_ timeline: inout SceneIdleTimeline, over seconds: TimeInterval) -> [SceneIdleTimeline.Play] {
        var found: [SceneIdleTimeline.Play] = []
        var time: TimeInterval = timeline.anchor
        while time < timeline.anchor + seconds {
            if let play = timeline.upcoming(after: time) {
                if play.start < timeline.anchor + seconds { found.append(play) }
                time = play.start
            } else {
                break
            }
        }
        return found
    }

    // MARK: - The table

    private static func moves(_ body: String) -> Data {
        Data(#"{"format":"longroad-drawn-moves","version":1,\#(body)}"#.utf8)
    }

    private static let goodMoves: String = #"""
        "moves":{"child.stretch":{"clip":"child.walkStopStretch","frames":[44,74],"hold":{"frame":58,"seconds":[0,0.6]},\#
        "cooldown":[10,20]},"child.seatYawn":{"clip":"child.seatYawn","times":2,"cooldown":[10,20]}},\#
        "planned":["child.shiftWeight"],\#
        "idles":{"child.standing":{"rest":"child.stand","first":[1,3],"every":[3,8],\#
        "moves":{"child.stretch":0.5,"child.shiftWeight":2}}}
        """#

    @Test("the table reads its moves, planned names and compositions")
    func reads() throws {
        let read = try SceneMoves.read(Self.moves(Self.goodMoves))
        let stretch = try #require(read.moves["child.stretch"])
        #expect(stretch.clip == "child.walkStopStretch" && stretch.first == 44 && stretch.last == 74 && stretch.times == 1)
        #expect(stretch.hold == SceneMoves.Hold(frame: 58, seconds: 0...0.6) && stretch.cooldown == 10...20)
        let yawn = try #require(read.moves["child.seatYawn"])
        #expect(yawn.first == nil && yawn.last == nil && yawn.times == 2 && yawn.hold == nil)
        #expect(read.planned == ["child.shiftWeight"])
        let standing = try #require(read.idles["child.standing"])
        #expect(standing.rest == "child.stand" && standing.first == 1...3 && standing.every == 3...8)
        #expect(standing.moves == ["child.stretch": 0.5, "child.shiftWeight": 2])
        #expect(SceneMoves.key(.standingTired, age: .middle) == "middle.standingTired")
    }

    @Test("the table refuses another format, frames out of order, no plays, a hold outside its frames, a bad range or weight, a name neither drawn nor planned, and one drawn and planned")
    func refusals() {
        let good: String = Self.goodMoves
        let refused: [String] = [
            good.replacingOccurrences(of: #""frames":[44,74]"#, with: #""frames":[74,44]"#),
            good.replacingOccurrences(of: #""frames":[44,74]"#, with: #""frames":[-1,44]"#),
            good.replacingOccurrences(of: #""times":2"#, with: #""times":0"#),
            good.replacingOccurrences(of: #""frame":58"#, with: #""frame":80"#),
            good.replacingOccurrences(of: #""cooldown":[10,20]},"child.seatYawn""#, with: #""cooldown":[20,10]},"child.seatYawn""#),
            good.replacingOccurrences(of: #""every":[3,8]"#, with: #""every":[3]"#),
            good.replacingOccurrences(of: #""first":[1,3]"#, with: #""first":[-1,3]"#),
            good.replacingOccurrences(of: #""child.shiftWeight":2"#, with: #""child.shiftWeight":-2"#),
            good.replacingOccurrences(of: #""child.stretch":0.5"#, with: #""child.strech":0.5"#),
            good.replacingOccurrences(of: #""planned":["child.shiftWeight"]"#, with: #""planned":["child.shiftWeight","child.stretch"]"#),
        ]
        for body in refused {
            #expect(body != good)
            #expect(throws: SceneMoves.ReadError.self, "\(body)") { try SceneMoves.read(Self.moves(body)) }
        }
        let other = Data(#"{"format":"longroad-drawn-moves","version":2,\#(good)}"#.utf8)
        #expect(throws: SceneMoves.ReadError.self) { try SceneMoves.read(other) }
    }

    @Test("a composition plays its drawn moves only: a planned one, one of weight 0, one whose clip or frames the table lacks are left out; none drawn, no rest or no composition plays the state's own clip")
    func resolves() throws {
        func clip(_ count: Int, fps: Int) -> String {
            let frames: String = (0..<count).map { "[\($0),1]" }.joined(separator: ",")
            return #"{"file":"f.frames","fps":\#(fps),"size":[10,20],"originPx":[5,19],"frames":[\#(frames)]}"#
        }
        let moves: String = #"""
            "moves":{"child.stretch":{"clip":"child.walkStopStretch","frames":[44,74],"hold":{"frame":58,"seconds":[0,0.6]},\#
            "cooldown":[10,20]},"child.seatYawn":{"clip":"child.seatYawn","times":2,"cooldown":[10,20]},\#
            "child.wave":{"clip":"child.wave","cooldown":[1,2]},"child.long":{"clip":"child.stand","frames":[0,15],"cooldown":[1,2]}},\#
            "planned":["child.shiftWeight"],\#
            "idles":{"child.standing":{"rest":"child.stand","first":[1,3],"every":[3,8],\#
            "moves":{"child.stretch":0.5,"child.shiftWeight":2,"child.wave":1,"child.long":1,"child.seatYawn":0}},\#
            "child.seatedTired":{"rest":"child.seat","first":[2,5],"every":[6,12],"moves":{"child.seatYawn":1}},\#
            "child.seated":{"rest":"child.seat","first":[2,5],"every":[5,12],"moves":{"child.shiftWeight":1}},\#
            "middle.standing":{"rest":"middle.stand","first":[1,3],"every":[3,8],"moves":{"child.stretch":1}}}
            """#
        let json: String = #"""
            {"format":"longroad-drawn-home","version":1,"pixelsPerUnit":0.48,"clips":{\#
            "child.stand":\#(clip(15, fps: 15)),"child.seat":\#(clip(15, fps: 15)),"child.seatYawn":\#(clip(15, fps: 15)),\#
            "child.walkStopStretch":\#(clip(100, fps: 10))},\#
            "moves":{"format":"longroad-drawn-moves","version":1,\#(moves)}}
            """#
        let table = try SceneFrameTable.read(Data(json.utf8))
        let standing = try #require(table.idleCell(.standing, age: .child))
        #expect(standing.key == "child.standing" && standing.rest == "child.stand")
        #expect(standing.picks.map(\.move) == ["child.stretch"])
        let stretch = try #require(standing.picks.first)
        #expect(stretch.clip == "child.walkStopStretch" && stretch.fps == 10 && stretch.frames == Array(44...74))
        #expect(stretch.hold?.index == 14 && stretch.hold?.seconds == 0...0.6 && stretch.weight == 0.5)
        let tired = try #require(table.idleCell(.seatedTired, age: .child))
        #expect(tired.picks.map(\.move) == ["child.seatYawn"] && tired.picks.first?.frames == Array(0..<15) + Array(0..<15))
        #expect(table.idleCell(.seated, age: .child) == nil)
        #expect(table.idleCell(.walking, age: .child) == nil)
        #expect(table.idleCell(.standing, age: .middle) == nil)
        #expect(table.idleCell(.standingTired, age: .child) == nil)
        let before = try SceneFrameTable.read(Data(json.replacingOccurrences(of: #","moves":{"format""#, with: #","unused":{"format""#).utf8))
        #expect(before.moves == nil && before.idleCell(.standing, age: .child) == nil)
    }

    // MARK: - The timeline

    @Test("a glance opens with a move within its first wait, from the move's first frame, and rests before and between moves")
    func opens() throws {
        for anchor in stride(from: Self.minute, to: Self.minute + 200, by: 1.37) {
            let seed: UInt32 = SceneIdleTimeline.seed(key: "child.standing", anchor: anchor)
            var timeline = SceneIdleTimeline(cell: Self.cell([Self.stretch, Self.shift, Self.breath]), anchor: anchor, seed: seed)
            let upcoming: SceneIdleTimeline.Play? = timeline.upcoming(after: anchor)
            let first = try #require(upcoming)
            #expect(first.start - anchor >= 1 && first.start - anchor < 3)
            #expect(timeline.opener == first.move)
            #expect(timeline.play(at: anchor) == nil && timeline.play(at: first.start - 0.01) == nil)
            #expect(timeline.play(at: first.start) == first && timeline.play(at: first.end - 0.01) == first)
            #expect(timeline.play(at: first.end) == nil)
            #expect(timeline.play(at: anchor - 1) == nil)
        }
    }

    @Test("over ten minutes: never the same move twice in a row, a gap of at least its least after each, each move cooled down, heavier moves more often")
    func paces() {
        var counts: [String: Int] = [:]
        for glance in 0..<20 {
            let anchor: TimeInterval = Self.minute + 997 * Double(glance)
            let seed: UInt32 = SceneIdleTimeline.seed(key: "child.standing", anchor: anchor)
            var timeline = SceneIdleTimeline(cell: Self.cell([Self.stretch, Self.shift, Self.breath]), anchor: anchor, seed: seed)
            let plays: [SceneIdleTimeline.Play] = Self.plays(&timeline, over: 600)
            #expect(plays.count > 40, "\(plays.count) moves in ten minutes")
            var lastEnd: [String: TimeInterval] = [:]
            for (index, play) in plays.enumerated() {
                counts[play.move, default: 0] += 1
                if index > 0 {
                    let before: SceneIdleTimeline.Play = plays[index - 1]
                    #expect(play.move != before.move)
                    #expect(play.start - before.end >= 3 - 1e-9)
                }
                let cooldown: ClosedRange<Double> = [Self.stretch, Self.shift, Self.breath].first { $0.move == play.move }!.cooldown
                if let ended = lastEnd[play.move] { #expect(play.start - ended >= cooldown.lowerBound - 1e-9) }
                lastEnd[play.move] = play.end
            }
        }
        #expect((counts["child.shiftWeight"] ?? 0) > (counts["child.stretch"] ?? 0))
        #expect((counts["child.stretch"] ?? 0) > 20)
    }

    @Test("a composition with one drawn move plays it at its cooldown's pace, not every few seconds")
    func oneMove() {
        let anchor: TimeInterval = Self.minute
        var timeline = SceneIdleTimeline(cell: Self.cell([Self.stretch]), anchor: anchor, seed: 7)
        let plays: [SceneIdleTimeline.Play] = Self.plays(&timeline, over: 600)
        #expect(plays.count >= 20 && plays.count <= 45, "\(plays.count)")
        for (before, play) in zip(plays, plays.dropFirst()) {
            #expect(play.move == "child.stretch")
            #expect(play.start - before.end >= 10 - 1e-9 && play.start - before.end < 20)
        }
    }

    @Test("each play holds its hold frame a little longer, by a drawn whole number of frames within its range")
    func holds() {
        var lengths: Set<Int> = []
        var timeline = SceneIdleTimeline(cell: Self.cell([Self.stretch]), anchor: Self.minute, seed: 11)
        for play in Self.plays(&timeline, over: 1200) {
            let extra: Int = play.frames.count - 31
            #expect(extra >= 0 && extra <= 6)
            #expect(Array(play.frames.prefix(15)) == Array(44...58))
            #expect(play.frames.dropFirst(15).prefix(extra).allSatisfy { $0 == 58 })
            #expect(Array(play.frames.suffix(16)) == Array(59...74))
            lengths.insert(extra)
        }
        #expect(lengths.count >= 4, "\(lengths.sorted())")
    }

    @Test("the same composition, anchor and seed play the same moves however they are asked: in order, out of order, an hour on and back")
    func deterministic() {
        let cell: SceneIdleCell = Self.cell([Self.stretch, Self.shift, Self.breath])
        var inOrder = SceneIdleTimeline(cell: cell, anchor: Self.minute, seed: 42)
        var jumping = SceneIdleTimeline(cell: cell, anchor: Self.minute, seed: 42)
        var times: [TimeInterval] = []
        for step in 0..<4000 {
            times.append(Self.minute + Double(step) * 0.9)
        }
        let expected: [SceneIdleTimeline.Play?] = times.map { inOrder.play(at: $0) }
        _ = jumping.play(at: Self.minute + 3600)
        for (time, play) in zip(times.reversed(), expected.reversed()) {
            #expect(jumping.play(at: time) == play)
        }
        var other = SceneIdleTimeline(cell: cell, anchor: Self.minute, seed: 43)
        #expect(times.map { other.play(at: $0) } != expected)
        #expect(SceneIdleTimeline.seed(key: "child.standing", anchor: Self.minute)
            != SceneIdleTimeline.seed(key: "child.standing", anchor: Self.minute + 0.001))
        #expect(SceneIdleTimeline.seed(key: "child.standing", anchor: Self.minute)
            != SceneIdleTimeline.seed(key: "child.seated", anchor: Self.minute))
        #expect(SceneIdleTimeline.seed(key: "child.standing", anchor: .nan) == SceneIdleTimeline.seed(key: "child.standing", anchor: 0))
    }

    @Test("the seed and the draws are the widget bake's: tools/drawn-moves/moves.py's seed and mulberry32 give the same numbers, so the widget's cycles draw the moves the app draws")
    func sameNumbersAsTheBake() {
        #expect(SceneIdleTimeline.seed(key: "child.seatedTired", anchor: 0) == 895_756_429)
        #expect(SceneIdleTimeline.seed(key: "child.standing", anchor: 1.5) == 1_392_455_901)
        var random = SceneSeededRandom(seed: 895_756_429)
        let drawn: [Double] = (0..<3).map { _ in random.next() }
        let expected: [Double] = [0.425_542_801, 0.505_427_507, 0.393_520_957]
        for (value, pinned) in zip(drawn, expected) {
            #expect(abs(value - pinned) < 1e-9, "\(value)")
        }
    }

    @Test("a glance does not open with the move the glance before opened with, while another is drawn")
    func newOpener() {
        let cell: SceneIdleCell = Self.cell([Self.stretch, Self.shift, Self.breath])
        var opener: String?
        for glance in 0..<200 {
            let anchor: TimeInterval = Self.minute + 31 * Double(glance)
            let timeline = SceneIdleTimeline(cell: cell, anchor: anchor, seed: SceneIdleTimeline.seed(key: cell.key, anchor: anchor),
                                             avoid: opener)
            #expect(timeline.opener != nil && timeline.opener != opener)
            opener = timeline.opener
        }
        let alone = SceneIdleTimeline(cell: Self.cell([Self.stretch]), anchor: Self.minute, seed: 3, avoid: "child.stretch")
        #expect(alone.opener == "child.stretch")
    }

    @Test("glances: one goes on while the picture is asked, a new one starts after 10 s away, at another composition or a time before it, and opens with another move")
    func glances() throws {
        let cell: SceneIdleCell = Self.cell([Self.stretch, Self.shift, Self.breath])
        var glances = SceneIdleGlances()
        let start: TimeInterval = Self.minute + 0.4
        _ = glances.play(cell, at: start)
        let first = try #require(glances.timeline)
        #expect(first.anchor == start)
        var time: TimeInterval = start
        while time < start + 60 {
            time += 1.0 / 15
            _ = glances.play(cell, at: time)
        }
        #expect(glances.timeline?.anchor == start)
        // Away 9 s: the same glance; away 10 s: a new one, opening with another move.
        time += 9
        _ = glances.play(cell, at: time)
        #expect(glances.timeline?.anchor == start)
        time += 10
        let back = glances.play(cell, at: time)
        var second: SceneIdleTimeline = try #require(glances.timeline)
        #expect(second.anchor == time && second.opener != first.opener && second.avoid == first.opener)
        #expect(back.now == nil && back.next == second.upcoming(after: time))
        // Another composition, then back: each a new glance.
        let seated = SceneIdleCell(key: "child.seatedTired", rest: "child.seat", first: 2...5, every: 6...12, picks: [Self.breath])
        _ = glances.play(seated, at: time + 0.1)
        #expect(glances.timeline?.cell.key == "child.seatedTired" && glances.timeline?.anchor == time + 0.1)
        _ = glances.play(cell, at: time + 0.2)
        #expect(glances.timeline?.cell.key == "child.standing" && glances.timeline?.anchor == time + 0.2)
        // A time before the glance's start: a new glance there.
        _ = glances.play(cell, at: time - 5)
        #expect(glances.timeline?.anchor == time - 5)
        // A walk: the glance ends, and the next idle state starts one.
        glances.leave()
        #expect(glances.timeline == nil)
        #expect(glances.openers["child.standing"] != nil && glances.openers["child.seatedTired"] == "child.deepBreath")
        #expect(glances.play(cell, at: .nan).now == nil)
    }

    // MARK: - The playhead's runs

    @Test("a run plays its frames from its start, holds the last after it ends, and dissolves from the loop before and into the loop after without going back to its first frame")
    func runs() {
        let play = SceneIdleTimeline.Play(move: "child.stretch", clip: "child.walkStopStretch", fps: 10, frames: [44, 45, 46, 46, 47],
                                          start: Self.minute + 10)
        let reel: SceneFramePlayhead.Reel = .run(play)
        #expect(reel.name == "child.stretch@\(Self.minute + 10)" && reel.clip == "child.walkStopStretch")
        #expect(reel.frame(at: play.start) == .init(clip: "child.walkStopStretch", index: 44))
        #expect(reel.frame(at: play.start + 0.15).index == 45)
        #expect(reel.frame(at: play.start + 0.25).index == 46 && reel.frame(at: play.start + 0.35).index == 46)
        #expect(reel.frame(at: play.start + 0.45).index == 47 && reel.frame(at: play.end + 3).index == 47)
        #expect(reel.frame(at: play.start - 1).index == 44 && reel.frame(at: .nan).index == 44)
        #expect(isApproximatelyEqual(play.end - play.start, 0.5, tolerance: 1e-9))
        let stand: SceneFramePlayhead.Reel = .loop("child.stand", fps: 15, count: 15)
        var playhead = SceneFramePlayhead()
        _ = playhead.advance(stand, at: play.start - 0.1)
        var shot = playhead.advance(reel, at: play.start)
        #expect(shot.current.index == 44 && shot.previous?.clip == "child.stand" && shot.mix == 0)
        shot = playhead.advance(reel, at: play.start + 0.15)
        #expect(shot.current.index == 45 && isApproximatelyEqual(shot.mix, 0.5, tolerance: 1e-6))
        shot = playhead.advance(reel, at: play.start + 0.35)
        #expect(shot.previous == nil && shot.mix == 1)
        shot = playhead.advance(stand, at: play.end)
        #expect(shot.current.clip == "child.stand" && shot.previous == .init(clip: "child.walkStopStretch", index: 47))
        shot = playhead.advance(stand, at: play.end + 0.2)
        #expect(shot.previous == .init(clip: "child.walkStopStretch", index: 47))
        #expect(shot.current.index == SceneFramePlayhead.index(at: play.end + 0.2, fps: 15, count: 15))
    }

    // MARK: - The repository's table

    @Test("the repository's table carries tools/drawn-moves/moves.json as it is, and every composed move is drawn or planned")
    func repositoryMoves() throws {
        let table = try #require(Self.table)
        let moves = try #require(table.moves)
        let source = try SceneMoves.read(Data(contentsOf: Self.root.appendingPathComponent("tools/drawn-moves/moves.json")))
        #expect(moves == source)
        var composed: Set<String> = []
        for age in SceneFrameAge.allCases {
            for state in SceneFrameState.allCases {
                let idle: SceneMoves.Idle? = moves.idles[SceneMoves.key(state, age: age)]
                let idleStates: Set<SceneFrameState> = [.seated, .seatedTired, .standing, .standingTired, .recovering]
                #expect((idle != nil) == idleStates.contains(state), "\(age) \(state)")
                guard let idle else { continue }
                #expect(table.clips[idle.rest] != nil && idle.rest.hasPrefix("\(age.rawValue)."), "\(idle.rest)")
                composed.formUnion(idle.moves.keys)
                let drawn: [String] = idle.moves.keys.filter { moves.moves[$0] != nil }.sorted()
                #expect(table.idleCell(state, age: age)?.picks.map(\.move) ?? [] == drawn, "\(age) \(state)")
            }
        }
        #expect(composed == Set(moves.moves.keys).union(moves.planned))
    }

    @Test("with the repository's frames the child stretches when he stands, yawns when he stands tired and yawns seated tired, each from his rest; the grown-up and the older man rest still and blink, standing, seated, tired or recovering; the rest wait for their packs")
    func repositoryCells() throws {
        let table = try #require(Self.table)
        let standing = try #require(table.idleCell(.standing, age: .child))
        #expect(standing.rest == "child.stand" && standing.picks.map(\.move) == ["child.stretch"])
        #expect(standing.picks.first?.frames == Array(44...74) && standing.picks.first?.fps == 10)
        let tired = try #require(table.idleCell(.standingTired, age: .child))
        #expect(tired.rest == "child.stand" && tired.picks.map(\.move) == ["child.yawn"])
        #expect(tired.picks.first?.frames == Array(0...41) && tired.picks.first?.hold?.index == 20)
        let seatedTired = try #require(table.idleCell(.seatedTired, age: .child))
        #expect(seatedTired.rest == "child.seat" && seatedTired.picks.map(\.move) == ["child.seatYawn"])
        #expect(seatedTired.picks.first?.frames.count == 30)
        #expect(table.idleCell(.seated, age: .child) == nil && table.idleCell(.recovering, age: .child) == nil)
        // Three Ages v4 (16 December 2026): the grown-up and the older man rest on one still picture in every idle state and
        // blink (Roger approved the round-2 videos on 15 December 2026: still rests, a blink every 3 to 6 s, no breathing loop).
        // Each blink holds the rest 0.4 s first (6 frames at 15 fps), so the move's dissolve in ends between identical pictures,
        // and its closing frame is a rest frame too; the next lid falls 2.9 to 5.9 s after the last.
        let idleStates: [SceneFrameState] = [.standing, .standingTired, .recovering, .seated, .seatedTired]
        for age in [SceneFrameAge.middle, .old] {
            for state in SceneFrameState.allCases {
                let cell: SceneIdleCell? = table.idleCell(state, age: age)
                guard idleStates.contains(state) else {
                    #expect(cell == nil, "\(age) \(state)")
                    continue
                }
                let seated: Bool = state == .seated || state == .seatedTired
                let rest: String = "\(age.rawValue).\(seated ? "seat" : "stand")"
                let blink: String = "\(age.rawValue).\(seated ? "seatBlink" : "blink")"
                let found = try #require(cell, "\(age) \(state)")
                #expect(found.rest == rest && found.picks.map(\.move) == [blink], "\(age) \(state)")
                let pick = try #require(found.picks.first)
                #expect(pick.clip == rest + "Blink" && pick.hold?.index == 0, "\(age) \(state)")
                let anchor: TimeInterval = Self.minute + 7.3
                var timeline = SceneIdleTimeline(cell: found, anchor: anchor, seed: SceneIdleTimeline.seed(key: found.key, anchor: anchor))
                var plays: [SceneIdleTimeline.Play] = []
                var time: TimeInterval = anchor
                while plays.count < 12, let next = timeline.upcoming(after: time) {
                    plays.append(next)
                    time = next.start
                }
                #expect(plays.count == 12, "\(age) \(state)")
                for play in plays {
                    #expect(play.frames.prefix(7) == [0, 0, 0, 0, 0, 0, 0] && play.frames.last == pick.frames.last, "\(play.frames)")
                }
                for (before, after) in zip(plays, plays.dropFirst()) {
                    let gap: TimeInterval = after.start - before.start
                    #expect(gap >= 2.9 && gap <= 6.0, "\(age) \(state): a blink \(gap) s after the last")
                }
            }
        }
        // Every glance at the standing child opens with his stretch within 1 to 3 s, and every frame it plays is drawn.
        let clip = try #require(table.clips["child.walkStopStretch"])
        for glance in 0..<50 {
            let anchor: TimeInterval = Self.minute + 13.7 * Double(glance)
            let seed: UInt32 = SceneIdleTimeline.seed(key: standing.key, anchor: anchor)
            var timeline = SceneIdleTimeline(cell: standing, anchor: anchor, seed: seed)
            let upcoming: SceneIdleTimeline.Play? = timeline.upcoming(after: anchor)
            let first = try #require(upcoming)
            #expect(first.move == "child.stretch" && first.start - anchor >= 1 && first.start - anchor < 3)
            #expect(first.frames.allSatisfy { clip.frames.indices.contains($0) })
        }
    }
}
