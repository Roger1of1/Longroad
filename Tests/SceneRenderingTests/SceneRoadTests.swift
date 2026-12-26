import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// How far the road goes back under him (25 December 2026; the plan's section 3.2): by the ground of each drawing that gives way to
/// the next, and by nothing else (`SceneFramePlayhead.travelled`, `SceneFigurePlay`), through every change of posture, with the
/// repository's own drawings and their numbers. That those numbers are the ground his planted shoe covers in the pictures is
/// tools/drawn-home/pack.py's check. Foundation only, so it runs on Linux (tools/linux-check/Package.swift.linux).
@Suite("The road under him: its distance")
struct SceneRoadTests {

    private static let root: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    /// The repository's table of the drawn Home's frames.
    private static let table: SceneFrameTable? = {
        guard let data = try? Data(contentsOf: root.appendingPathComponent("App/DrawnHome/drawn-home.json")) else { return nil }
        return try? SceneFrameTable.read(data)
    }()

    /// A whole minute in seconds since the reference date, and a little more, so that no picture falls on a drawing's edge.
    private static let start: TimeInterval = 812_345_640 + 0.004

    /// One picture as it is shown: what is drawn, and how far the road has gone.
    private struct Seen {
        let time: TimeInterval
        let shot: SceneFramePlayhead.Shot
        let travelled: Double
    }

    /// The pictures of a day at `rate` a second: each clip is what the day plays for as many seconds.
    private static func pictures(
        _ day: [(clip: String, seconds: Double)], rate: Double = 30, level: Bool = true
    ) throws -> [Seen] {
        let table: SceneFrameTable = try #require(table)
        var play = SceneFigurePlay()
        var seen: [Seen] = []
        var begin: TimeInterval = start
        for (clip, seconds) in day {
            for picture in 0..<Int(seconds * rate) {
                let time: TimeInterval = begin + Double(picture) / rate
                let moment = play.show(clip, moves: nil, of: table.clips, at: time, level: level, travels: false)
                seen.append(Seen(time: time, shot: try #require(moment).shot, travelled: play.travelled))
            }
            begin += seconds
        }
        return seen
    }

    /// The ground the drawing `frame` covers until the next.
    private static func ground(_ frame: SceneFramePlayhead.Frame) throws -> Double {
        let table: SceneFrameTable = try #require(table)
        let road: [Double] = try #require(table.clips[frame.clip]).road
        return road.isEmpty ? 0 : road[frame.index]
    }

    @Test("whenever a drawing gives way to the next the road goes back by that drawing's ground, and at no other time: every walk and run, a walk that stops, stands, sits, rises and starts again, one walk after another")
    func byTheDrawing() throws {
        var days: [[(clip: String, seconds: Double)]] = [
            [("child.walk", 7)], [("child.run", 7)], [("child.walkStopStretch", 13)], [("middle.run", 7)],
        ]
        for age in ["middle", "old"] {
            days.append([("\(age).walk", 4), ("\(age).stand", 9), ("\(age).walk", 9), ("\(age).seat", 12), ("\(age).walk", 16)])
        }
        for day in days {
            let seen: [Seen] = try Self.pictures(day)
            var drawings: Set<String> = []
            for (one, next) in zip(seen, seen.dropFirst()) {
                let expected: Double = one.shot.current == next.shot.current ? 0 : try Self.ground(one.shot.current)
                let gone: Double = next.travelled - one.travelled
                #expect(abs(gone - expected) < 1e-6, "\(day[0].clip) at \(one.shot.current): \(gone), not \(expected)")
                #expect(next.shot.previous == nil)
                drawings.insert(one.shot.current.clip)
            }
            if day.count > 1 {
                let age: String = String(day[0].clip.prefix { $0 != "." })
                #expect(drawings == Set(["walk", "stop", "stand", "start", "sit", "seat", "rise"].map { "\(age).\($0)" }))
            }
        }
    }

    @Test("at half the pictures (Low Power Mode) and at an uneven pace the road ends up as far as with all of them")
    func anyRate() throws {
        let day: [(clip: String, seconds: Double)] = [("middle.walk", 4), ("middle.stand", 9), ("middle.walk", 9)]
        let all: [Seen] = try Self.pictures(day)
        let half: [Seen] = try Self.pictures(day, rate: 15)
        for picture in half {
            let same: Seen = try #require(all.min { abs($0.time - picture.time) < abs($1.time - picture.time) })
            #expect(abs(same.time - picture.time) < 1e-6 && same.shot.current == picture.shot.current)
            #expect(abs(same.travelled - picture.travelled) < 1e-6)
        }
        // Uneven, with gaps up to a fifth of a second.
        let table: SceneFrameTable = try #require(Self.table)
        var play = SceneFigurePlay()
        var random = SceneSeededRandom(seed: 7)
        var last: SceneFramePlayhead.Shot?
        var time: TimeInterval = Self.start
        while time < Self.start + 3.9 {
            last = play.show("middle.walk", moves: nil, of: table.clips, at: time, level: true, travels: false)?.shot
            time += random.uniform(0.01...0.2)
        }
        let shot = try #require(last)
        let same: Seen = try #require(all.last { $0.shot.current == shot.current && $0.time <= time })
        #expect(abs(same.travelled - play.travelled) < 1e-6)
    }

    @Test("on a slope, where a change dissolves, the road goes on at the pace between the two: no leap and no hesitation as a start becomes the walk")
    func dissolves() throws {
        let table: SceneFrameTable = try #require(Self.table)
        for age in ["middle", "old"] {
            let seen: [Seen] = try Self.pictures(
                [("\(age).walk", 4), ("\(age).stand", 9), ("\(age).walk", 9)], level: false
            )
            let walk: [Double] = try #require(table.clips["\(age).walk"]).road
            let start: [Double] = try #require(table.clips["\(age).start"]).road
            let stop: [Double] = try #require(table.clips["\(age).stop"]).road
            let slowest: Double = try #require(walk.min())
            let joined: Int = try #require(seen.lastIndex { $0.shot.previous?.clip == "\(age).start" })
            // From where the start gives way to the walk the road goes on with every picture, no slower than the walk ever is.
            for (one, next) in zip(seen[(joined - 8)...], seen[(joined - 7)...]) where next.shot.current.clip == "\(age).walk" {
                let gone: Double = next.travelled - one.travelled
                let first: Bool = one.shot.current.clip != "\(age).walk"
                #expect(gone >= (first ? start[start.count - 2] : slowest) - 1e-6, "\(age) \(next.shot.current): \(gone)")
            }
            let most: Double = try #require((walk + start + stop).max())
            for (one, next) in zip(seen, seen.dropFirst()) {
                let gone: Double = next.travelled - one.travelled
                #expect(gone >= 0 && gone <= most + 1e-6, "\(age) \(one.shot.current): \(gone)")
            }
        }
    }

    @Test("one walk that dissolves into another moves the road by the mix of both, ending at the second's pace")
    func mix() throws {
        let steady: (String, Double) -> SceneFramePlayhead.Reel = { clip, ground in
            .loop(clip, fps: 30, count: 10, road: Array(repeating: ground, count: 10))
        }
        var playhead = SceneFramePlayhead()
        var steps: [Double] = []
        var before: Double = 0
        for picture in 0..<30 {
            let reel: SceneFramePlayhead.Reel = picture < 10 ? steady("slow", 1) : steady("fast", 3)
            _ = playhead.advance(reel, at: Self.start + Double(picture) / 30)
            steps.append(playhead.travelled - before)
            before = playhead.travelled
        }
        #expect(steps[0] == 0 && steps[1...10].allSatisfy { abs($0 - 1) < 1e-9 })
        #expect(zip(steps[10...], steps[11...]).allSatisfy { $0 <= $1 + 1e-9 })
        #expect(steps.last == 3 && steps[14] > 1.5 && steps[14] < 2.5)
    }

    @Test("he stands: the road is still, and through his idle moves, whose drawings stand: under a tenth of a point between their first and last")
    func still() throws {
        let table: SceneFrameTable = try #require(Self.table)
        for (state, age) in SceneFrameAge.allCases.flatMap({ age in SceneFrameState.allCases.map { ($0, age) } }) {
            for pick in table.idleCell(state, age: age)?.picks ?? [] {
                let road: [Double] = try #require(table.clips[pick.clip]).road
                let ground: Double = road.isEmpty ? 0 : pick.frames.reduce(0) { $0 + road[$1] }
                #expect(ground * 0.3486 < 0.1, "\(pick.move): \(ground) pixels")
            }
        }
        let cell: SceneIdleCell = try #require(table.idleCell(.standing, age: .child))
        var play = SceneFigurePlay()
        var clips: Set<String> = []
        for picture in 0..<1200 {
            let time: TimeInterval = Self.start + Double(picture) / 30
            let moment = play.show(cell.rest, moves: cell, of: table.clips, at: time, level: true, travels: false)
            clips.insert(try #require(moment).shot.current.clip)
            #expect(play.travelled == 0)
        }
        #expect(clips.count > 1, "no move played")
    }

    @Test("away and back, or held under a sheet, the road goes on from where it was; so it does when an earlier moment is asked")
    func timeAway() throws {
        let table: SceneFrameTable = try #require(Self.table)
        var play = SceneFigurePlay()
        var gone: Double = 0
        let show: (inout SceneFigurePlay, TimeInterval) -> Double = { play, time in
            _ = play.show("child.walk", moves: nil, of: table.clips, at: time, level: true, travels: false)
            return play.travelled
        }
        for picture in 0..<45 { gone = show(&play, Self.start + Double(picture) / 30) }
        #expect(gone > 0)
        let last: TimeInterval = Self.start + 44.0 / 30
        for away in [0.4, 7, 36_000.5] {
            var copy = play
            #expect(show(&copy, last + away) == gone, "\(away) s away")
            #expect(show(&copy, last + away + 1.0 / 30) > gone)
        }
        var copy = play
        #expect(show(&copy, last - 5) == gone)
        #expect(show(&copy, last - 5 + 1.0 / 30) > gone)
    }
}
