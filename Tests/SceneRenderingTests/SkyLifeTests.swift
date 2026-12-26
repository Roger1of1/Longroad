import Foundation
import Testing
@testable import SceneRendering

/// The living sky's motion (picture 2, 11 November 2026; since 26 December 2026, D-UI-32, the sun has no rays to turn: its light breathes).
/// Foundation only: this file also runs on Linux.
@Suite("The living sky")
struct SkyLifeTests {

    private static let frame = 1.0 / 30

    @Test("At rest (elapsed 0) the sky is as painted: one coat of the sun's light, clouds where they are painted, rain unmoved, stars full")
    func rest() {
        #expect(SkyLife.light(elapsed: 0) == 0)
        #expect(SkyLife.cloud(elapsed: 0, period: SkyLife.cloudySwayPeriod) == 0)
        #expect(SkyLife.cloud(elapsed: 0, period: SkyLife.rainSwayPeriod) == 0)
        #expect(SkyLife.rainPhase(elapsed: 0) == 0)
        for index in SkyLife.stars.indices { #expect(SkyLife.starOpacity(index, elapsed: 0) == 1) }
        // Anything that is not a time is the rest.
        #expect(SkyLife.light(elapsed: .nan) == 0 && SkyLife.light(elapsed: -5) == 0)
        #expect(SkyLife.rainPhase(elapsed: .infinity) == 0)
    }

    @Test("The sun's light grows fuller and thins again over 16 s: a second coat under it, a third as strong at most, never a pulse")
    func light() {
        var coats: [Double] = []
        for step in 0...(32 * 30) { coats.append(SkyLife.light(elapsed: Double(step) * Self.frame)) }
        #expect(coats.allSatisfy { $0 >= 0 && $0 <= SkyLife.lightDepth + 1e-9 })
        #expect(isApproximatelyEqual(coats.max()!, SkyLife.lightDepth, tolerance: 1e-9) && SkyLife.lightDepth <= 1.0 / 3)
        for (a, b) in zip(coats, coats.dropFirst()) { #expect(abs(b - a) < 0.0025, "no step above a quarter of a percent a frame") }
        #expect(isApproximatelyEqual(SkyLife.light(elapsed: 8), SkyLife.lightDepth, tolerance: 1e-9), "fullest half a breath in")
        #expect(isApproximatelyEqual(SkyLife.light(elapsed: 16), 0, tolerance: 1e-9), "one breath is 16 s")
    }

    @Test("A cloud sways about its own place, 6 pt either way over its period, eased: never further, never a step")
    func clouds() {
        for period in [SkyLife.cloudySwayPeriod, SkyLife.rainSwayPeriod] {
            var most = 0.0, least = 0.0, last = 0.0
            for step in 1...(Int(period) * 3 * 30) {
                let now = SkyLife.cloud(elapsed: Double(step) * Self.frame, period: period)
                most = max(most, now)
                least = min(least, now)
                #expect(abs(now) <= SkyLife.cloudSway + 1e-9, "never off its place by more than 6 pt")
                #expect(abs(now - last) < 0.035, "at most 0.035 pt a frame: about 1 pt/s at the fastest")
                last = now
            }
            #expect(isApproximatelyEqual(most, 6, tolerance: 1e-3) && isApproximatelyEqual(least, -6, tolerance: 1e-3))
            #expect(isApproximatelyEqual(SkyLife.cloud(elapsed: period, period: period), 0, tolerance: 1e-9), "back to its place each period")
            #expect(isApproximatelyEqual(SkyLife.cloud(elapsed: period / 4, period: period), 6, tolerance: 1e-9))
        }
        #expect(SkyLife.cloud(elapsed: 9, period: 40) == SkyLife.cloud(elapsed: 9, period: 40), "the same time, the same place")
        #expect(SkyLife.cloud(elapsed: 9, period: 0) == 0 && SkyLife.cloud(elapsed: .nan, period: 40) == 0)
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

    @Test("Every star stands over the cloud of a cloudy night and inside the moon's light, on either side of the sky")
    func starsOverTheCloud() {
        for side: CGFloat in [-1, 1] {
            let place = WeatherPlace(center: .zero, side: side)
            let layout = PlaceholderLayout(size: CGSize(width: 402, height: 874), canvas: .appScreen, slope: .steady, composition: .fullScreen)
            let pieces: [SkyPiece] = WatercolorSky.pieces(.cloudy, in: layout, at: place)
            guard let moon = pieces.first(where: { $0.art == .moon }), let cloud = pieces.first(where: { $0.art == .cloud }) else {
                Issue.record("a cloudy night has a moon and a cloud")
                return
            }
            for star in SkyLife.stars {
                let radius: CGFloat = CGFloat(star.radius) * moon.rect.width
                let center = CGPoint(x: moon.rect.minX + CGFloat(star.x) * moon.rect.width, y: moon.rect.minY + CGFloat(star.y) * moon.rect.height)
                #expect(center.y + radius <= cloud.paintRect.minY, "\(star) sits on the cloud's head")
                #expect(moon.paintRect.contains(CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius)))
            }
        }
    }
}
