import Foundation
import Testing
@testable import SceneRendering

/// The sky's piece changing sides without a pop (picture 2, 10 November 2026). Foundation only: this file also runs on Linux
/// (`tools/linux-check/Package.swift.linux`).
@Suite("The sky's piece changing sides")
struct WeatherPlaceDissolveTests {

    private static let t0 = Date(timeIntervalSinceReferenceDate: 1_000_000)
    private static func at(_ seconds: Double) -> Date { t0.addingTimeInterval(seconds) }
    private static let duration = WeatherPlaceDissolve.duration

    @Test("The dissolve lasts between 1.2 and 2 seconds, and its ease has no speed at either end")
    func duration_and_ease() {
        #expect(Self.duration >= 1.2 && Self.duration <= 2)
        #expect(WeatherPlaceDissolve.ease(0) == 0 && WeatherPlaceDissolve.ease(1) == 1)
        #expect(WeatherPlaceDissolve.ease(-3) == 0 && WeatherPlaceDissolve.ease(7) == 1 && WeatherPlaceDissolve.ease(.nan) == 1)
        #expect(isApproximatelyEqual(WeatherPlaceDissolve.ease(0.5), 0.5, tolerance: 1e-12))
        #expect(WeatherPlaceDissolve.ease(0.01) < 2e-5 && WeatherPlaceDissolve.ease(0.99) > 1 - 2e-5)
        var last = 0.0
        for step in 1...100 {
            let now = WeatherPlaceDissolve.ease(Double(step) / 100)
            #expect(now >= last)
            last = now
        }
    }

    @Test("At rest nothing moves and nothing is drawn: no frames, no end")
    func atRest() {
        var piece = WeatherPlaceDissolve(side: 1)
        #expect(!piece.isMoving(at: Self.t0) && piece.end == nil && piece.blend(at: Self.t0) == 1 && piece.share(at: Self.t0) == 1)
        #expect(piece.frames(from: Self.t0, interval: 1.0 / 30).isEmpty)
        piece.retarget(to: 1, at: Self.t0, animated: true)
        #expect(piece.end == nil, "the same side changes nothing")
        #expect(WeatherPlaceDissolve(side: -1).blend(at: Self.t0) == -1)
    }

    @Test("A change of sides fades the old place out as the new one fades in, steadily, and ends on the new place")
    func crossDissolve() {
        for (from, to) in [(1.0, -1.0), (-1.0, 1.0)] {
            var piece = WeatherPlaceDissolve(side: from)
            piece.retarget(to: to, at: Self.t0, animated: true)
            #expect(piece.isMoving(at: Self.t0) && piece.isMoving(at: Self.at(Self.duration - 0.001)))
            #expect(!piece.isMoving(at: Self.at(Self.duration)))
            #expect(piece.blend(at: Self.t0) == from, "begins exactly where it was")
            #expect(piece.blend(at: Self.at(Self.duration)) == to && piece.blend(at: Self.at(9)) == to)
            #expect(isApproximatelyEqual(piece.blend(at: Self.at(Self.duration / 2)), 0, tolerance: 1e-8))
            #expect(isApproximatelyEqual(piece.share(at: Self.at(Self.duration / 2)), 0.5, tolerance: 1e-8), "half and half at the middle")
            var last = piece.share(at: Self.t0)
            for step in 1...200 {
                let share = piece.share(at: Self.at(Self.duration * Double(step) / 200))
                #expect((share - last) * (to - from) >= 0, "never turns back")
                #expect(abs(share - last) < 0.03, "no step above 3 % of the paint between 200 samples")
                #expect(share >= 0 && share <= 1)
                last = share
            }
        }
    }

    @Test("A change that turns back part-way goes on from where the piece is: no jump, and the rest of the way takes its share of the time")
    func turningBack() {
        var piece = WeatherPlaceDissolve(side: 1)
        piece.retarget(to: -1, at: Self.t0, animated: true)
        let turn = Self.at(Self.duration * 0.3)
        let here = piece.blend(at: turn)
        piece.retarget(to: 1, at: turn, animated: true)
        #expect(piece.blend(at: turn) == here)
        let expectedLength = Self.duration * abs(1 - here) / 2
        #expect(isApproximatelyEqual(piece.end!.timeIntervalSince(turn), expectedLength, tolerance: 1e-9))
        #expect(piece.end!.timeIntervalSince(turn) < Self.duration)
        #expect(piece.blend(at: piece.end!) == 1)
        // From one sample to the next the paint never steps.
        var last = piece.share(at: turn)
        for step in 1...100 {
            let share = piece.share(at: turn.addingTimeInterval(expectedLength * Double(step) / 100))
            #expect(share >= last - 1e-12 && share - last < 0.05)
            last = share
        }
    }

    @Test("Not animated (a widget, Reduce Motion, critical heat, a paused host), the piece is at its new place at once, even from mid-dissolve")
    func notAnimated() {
        var piece = WeatherPlaceDissolve(side: 1)
        piece.retarget(to: -1, at: Self.t0, animated: false)
        #expect(piece.blend(at: Self.t0) == -1 && !piece.isMoving(at: Self.t0) && piece.end == nil)
        piece.retarget(to: 1, at: Self.t0, animated: true)
        piece.retarget(to: -1, at: Self.at(0.2), animated: false)
        #expect(piece.blend(at: Self.at(0.2)) == -1 && piece.end == nil)
    }

    @Test("Frames come at the picture's rate at most: 30 a second, 15 when reduced; the last is the end itself; none after it, none at rest")
    func frames() {
        let full = 1.0 / 30, reduced = 2.0 / 30
        for interval in [full, reduced] {
            var piece = WeatherPlaceDissolve(side: 1)
            piece.retarget(to: -1, at: Self.t0, animated: true)
            let dates = piece.frames(from: Self.t0, interval: interval)
            #expect(dates.first == Self.t0 && dates.last == piece.end)
            #expect(zip(dates, dates.dropFirst()).allSatisfy { $1 > $0 }, "in order")
            let gaps = zip(dates, dates.dropFirst()).map { $1.timeIntervalSince($0) }
            #expect(gaps.dropLast().allSatisfy { isApproximatelyEqual($0, interval, tolerance: 1e-9) })
            #expect(gaps.allSatisfy { $0 <= interval + 1e-9 }, "never faster than the rate")
            // A second's worth of frames in the middle of the dissolve: no more than the rate.
            let inSecond = dates.filter { $0 >= Self.at(0.2) && $0 < Self.at(1.2) }.count
            #expect(inSecond <= Int((1 / interval).rounded()) + 1, "\(inSecond) frames in a second at interval \(interval)")
            #expect(dates.count <= Int(Self.duration / interval) + 2)
            // A clock that starts late takes only the frames still to come; one that starts after the end takes none.
            let late = piece.frames(from: Self.at(1.0), interval: interval)
            #expect(late.first! >= Self.at(1.0) && late.last == piece.end)
            #expect(piece.frames(from: piece.end!, interval: interval).isEmpty)
            #expect(piece.frames(from: Self.t0, interval: 0).isEmpty && piece.frames(from: Self.t0, interval: .nan).isEmpty)
        }
        #expect(WeatherPlaceDissolve(side: 1).frames(from: Self.t0, interval: full).isEmpty)
    }
}
