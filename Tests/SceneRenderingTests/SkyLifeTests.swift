import Foundation
import Testing
@testable import SceneRendering

/// The living sky's motion (picture 2, 11 November 2026). Foundation only: this file also runs on Linux.
@Suite("The living sky")
struct SkyLifeTests {

    private static let frame = 1.0 / 30

    @Test("At rest (elapsed 0) the sky is as painted: rays unscaled and unturned, clouds where they lie, rain unmoved, stars full")
    func rest() {
        let rays = SkyLife.rays(elapsed: 0)
        #expect(rays.scale == 1 && rays.degrees == 0)
        let cloud = SkyLife.cloud(elapsed: 0, speed: SkyLife.cloudySpeed, restCenter: 336, width: 106, frameWidth: 386)
        #expect(cloud.dx == 0 && cloud.opacity == 1)
        let left = SkyLife.cloud(elapsed: 0, speed: SkyLife.rainSpeed, restCenter: 50, width: 127, frameWidth: 386)
        #expect(left.dx == 0 && left.opacity == 1, "the mirrored place's cloud too")
        #expect(SkyLife.rainPhase(elapsed: 0) == 0)
        for index in SkyLife.stars.indices { #expect(SkyLife.starOpacity(index, elapsed: 0) == 1) }
        // Anything that is not a time is the rest.
        #expect(SkyLife.rays(elapsed: .nan).scale == 1 && SkyLife.rays(elapsed: -5).degrees == 0)
        #expect(SkyLife.rainPhase(elapsed: .infinity) == 0)
    }

    @Test("The rays breathe plus and minus 6 % over 6 s and turn plus and minus 2 degrees over 20 s, smoothly")
    func rays() {
        var scales: [Double] = [], turns: [Double] = []
        for step in 0...(20 * 30) {
            let r = SkyLife.rays(elapsed: Double(step) * Self.frame)
            scales.append(r.scale)
            turns.append(r.degrees)
        }
        #expect(isApproximatelyEqual(scales.max()!, 1.06, tolerance: 1e-3) && isApproximatelyEqual(scales.min()!, 0.94, tolerance: 1e-3))
        #expect(isApproximatelyEqual(turns.max()!, 2, tolerance: 1e-3) && isApproximatelyEqual(turns.min()!, -2, tolerance: 1e-3))
        for (a, b) in zip(scales, scales.dropFirst()) { #expect(abs(b - a) < 0.003, "no step above 0.3 % of the rays' length a frame") }
        for (a, b) in zip(turns, turns.dropFirst()) { #expect(abs(b - a) < 0.025, "no step above 0.025 degrees a frame") }
        #expect(isApproximatelyEqual(SkyLife.rays(elapsed: 6).scale, 1, tolerance: 1e-9), "one breath is 6 s")
        #expect(isApproximatelyEqual(SkyLife.rays(elapsed: 20).degrees, 0, tolerance: 1e-9), "one turn is 20 s")
    }

    @Test("A cloud drifts 1 to 1.4 pt/s to the right, fades out at the wash's right edge and comes in at the left; nothing jumps")
    func clouds() {
        for (speed, center, width) in [(SkyLife.cloudySpeed, 336.0, 106.0), (SkyLife.rainSpeed, 306.0, 127.0)] {
            #expect(speed >= 1 && speed <= 2)
            let frameWidth = 386.0
            var last = SkyLife.cloud(elapsed: 0, speed: speed, restCenter: center, width: width, frameWidth: frameWidth)
            var wrapped = false
            var shown = 0.0
            for step in 1...(400 * 30) {
                let now = SkyLife.cloud(elapsed: Double(step) * Self.frame, speed: speed, restCenter: center, width: width, frameWidth: frameWidth)
                #expect(now.opacity >= 0 && now.opacity <= 1)
                let moved = now.dx - last.dx
                if moved < 0 {
                    // The wrap: both sides of it are faded out entirely.
                    wrapped = true
                    #expect(last.opacity < 0.001 && now.opacity < 0.001, "the wrap is never seen")
                } else {
                    #expect(isApproximatelyEqual(moved, speed * Self.frame, tolerance: 1e-6), "a steady drift")
                    #expect(abs(now.opacity - last.opacity) < 0.02, "fades softly")
                }
                shown = max(shown, now.opacity)
                last = now
            }
            #expect(wrapped && shown == 1)
        }
        // Still on its way a little later: the same time gives the same place.
        let a = SkyLife.cloud(elapsed: 17.3, speed: 1.4, restCenter: 336, width: 106, frameWidth: 386)
        let b = SkyLife.cloud(elapsed: 17.3, speed: 1.4, restCenter: 336, width: 106, frameWidth: 386)
        #expect(a.dx == b.dx && a.opacity == b.opacity)
        // Degenerate frames draw the cloud where it lies.
        #expect(SkyLife.cloud(elapsed: 9, speed: 1, restCenter: 10, width: 0, frameWidth: 100).dx == 0)
    }

    @Test("The rain's phase runs 0 up to 1 every 1.2 s and wraps; a copy's slide is a fifth of the sheet a period")
    func rain() {
        var last = SkyLife.rainPhase(elapsed: 0)
        var wraps = 0
        for step in 1...(12 * 30) {
            let now = SkyLife.rainPhase(elapsed: Double(step) * Self.frame)
            #expect(now >= 0 && now < 1)
            if now < last { wraps += 1 } else { #expect(now - last < Self.frame / SkyLife.rainPeriod + 1e-9) }
            last = now
        }
        #expect(wraps == 10, "12 s hold ten periods of 1.2 s")
        #expect(SkyLife.rainStep > 0 && SkyLife.rainStep < 0.3)
    }

    @Test("Each star twinkles softly: never dimmer than 55 %, each at its own period, no step above 2 % a frame, back to full each period")
    func stars() {
        #expect(SkyLife.stars.count == 3)
        for (index, star) in SkyLife.stars.enumerated() {
            var least = 1.0, last = 1.0
            for step in 1...(30 * 30) {
                let now = SkyLife.starOpacity(index, elapsed: Double(step) * Self.frame)
                least = min(least, now)
                #expect(now >= SkyLife.starDimmest - 1e-9 && now <= 1 + 1e-9)
                #expect(abs(now - last) < 0.02, "star \(index): a soft change, never a sparkle")
                last = now
            }
            #expect(isApproximatelyEqual(least, SkyLife.starDimmest, tolerance: 0.01))
            #expect(isApproximatelyEqual(SkyLife.starOpacity(index, elapsed: star.period), 1, tolerance: 1e-9))
        }
        #expect(Set(SkyLife.stars.map(\.period)).count == 3, "the stars do not twinkle together")
        #expect(SkyLife.starOpacity(7, elapsed: 3) == 1)
    }
}
