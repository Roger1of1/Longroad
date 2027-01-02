import Foundation
import Testing
@testable import SceneRendering

/// The view that holds somebody's picture and the pool of shadow under it, for the widget's shutters to be laid over (1 January 2027,
/// docs/plans/2027-01-01-widget-film.md, 3.5).
@Suite("Somebody on the road of the light picture: one view for the picture and the pool under it")
struct SceneDrawnPersonBoxTests {
    /// The grown-up's tile (185 by 312 pixels, 3 a point, the point she stands on 103 and 309 into it) with its corner on a whole pixel, and a pool
    /// wider than it.
    private static let tile = CGRect(x: 41 + 1.0 / 3, y: 22, width: 185.0 / 3, height: 104)
    private static let stand = CGPoint(x: 41 + 1.0 / 3 + 103.0 / 3, y: 125)
    private static let shadow = FigureGroundShadow(center: -3, length: 330, depth: 40, strength: 0.9)

    /// Where a part of the view is seen, which is laid out smaller.
    private static func seen(_ rect: CGRect, _ box: SceneDrawnPersonBox) -> CGRect {
        CGRect(
            x: box.corner.x + rect.minX * box.growth, y: box.corner.y + rect.minY * box.growth, width: rect.width * box.growth,
            height: rect.height * box.growth
        )
    }

    private static func isNear(_ one: CGRect, _ other: CGRect) -> Bool {
        abs(one.minX - other.minX) < 1e-9 && abs(one.minY - other.minY) < 1e-9 && abs(one.width - other.width) < 1e-9
            && abs(one.height - other.height) < 1e-9
    }

    @Test("it holds both wherever they are seen, and the picture's corner lies on a whole pixel of the screen and of the view's own", arguments: [1, 1.5, 2], [2, 3])
    func holdsBoth(growth: Double, displayScale: Double) throws {
        let pool: CGRect = Self.shadow.laid(under: Self.stand, scale: 0.21)
        let box: SceneDrawnPersonBox = try #require(
            SceneDrawnPersonBox(tile: Self.tile, pool: pool, stand: Self.stand, growth: growth, displayScale: displayScale)
        )
        let tile: CGRect = try #require(box.tile)
        let under: CGRect = try #require(box.pool)
        #expect(Self.isNear(Self.seen(tile, box), Self.tile) && Self.isNear(Self.seen(under, box), pool))
        #expect(tile.minX >= 0 && tile.minY >= 0 && under.minX >= 0 && under.minY >= 0)
        #expect(max(tile.maxX, under.maxX) <= box.size.width + 1e-9 && max(tile.maxY, under.maxY) <= box.size.height + 1e-9)
        #expect(abs(box.corner.x + box.foot.x - Self.stand.x) < 1e-9 && abs(box.corner.y + box.foot.y - Self.stand.y) < 1e-9)
        for inside in [tile.minX, tile.minY] {
            let own: Double = Double(inside) * displayScale
            #expect(abs(own - own.rounded()) < 1e-6, "\(own) of its own pixels into the view")
        }
        for (corner, picture) in [(box.corner.x, Self.tile.minX), (box.corner.y, Self.tile.minY)] {
            let away: Double = Double(picture - corner) * displayScale
            #expect(abs(away - away.rounded()) < 1e-6 && away < 2 * growth + 30 * displayScale, "\(away) pixels before the picture")
        }
    }

    @Test("the picture alone fills it, the pool alone too, and without either there is none")
    func oneOfTheTwo() throws {
        let alone: SceneDrawnPersonBox = try #require(
            SceneDrawnPersonBox(tile: Self.tile, pool: nil, stand: Self.stand, growth: 1.5, displayScale: 3)
        )
        let drawn: CGRect = try #require(alone.tile)
        #expect(alone.corner == Self.tile.origin && alone.pool == nil && Self.isNear(Self.seen(drawn, alone), Self.tile))
        #expect(abs(alone.size.width * 1.5 - Self.tile.width) < 1e-9 && abs(alone.size.height * 1.5 - Self.tile.height) < 1e-9)
        let pool: CGRect = Self.shadow.laid(under: Self.stand, scale: 0.21)
        let under: SceneDrawnPersonBox = try #require(
            SceneDrawnPersonBox(tile: nil, pool: pool, stand: Self.stand, growth: 1, displayScale: 3)
        )
        let whole: CGRect = try #require(under.pool)
        #expect(under.corner == pool.origin && under.tile == nil && Self.isNear(Self.seen(whole, under), pool))
        #expect(Self.isNear(CGRect(origin: .zero, size: under.size), whole))
        #expect(SceneDrawnPersonBox(tile: nil, pool: nil, stand: Self.stand, growth: 1, displayScale: 3) == nil)
        // A screen or a growth that is no number: as large as it is, and not moved.
        let odd: SceneDrawnPersonBox = try #require(
            SceneDrawnPersonBox(tile: Self.tile, pool: nil, stand: Self.stand, growth: .nan, displayScale: 0)
        )
        #expect(odd.growth == 1 && odd.corner == Self.tile.origin && odd.size == Self.tile.size)
    }

    @Test("a pool on a path lies on both sides of the line somebody walks on, by half, its middle where the light has moved it")
    func laidUnderSomebody() {
        let pool: CGRect = Self.shadow.laid(under: CGPoint(x: 100, y: 50), scale: 0.2)
        #expect(abs(pool.midX - 99.4) < 1e-9 && abs(pool.midY - 50) < 1e-9 && abs(pool.width - 66) < 1e-9 && abs(pool.height - 8) < 1e-9)
    }
}
