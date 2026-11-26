import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// Where the figure's frames reach round its ground point (`FigureReach`, 26 November 2026): the table's rows, the bands it gives
/// in points, and the geometry that carries them (`SceneGeometry.figureZones`). The table itself is held to the frames Release draws
/// by `tools/figure-rig/app-probe/run.sh check` (`checkFigureReach`); these tests hold its shape.
@Suite("Figure reach")
struct FigureReachTests {

    @Test("The postures fall into two groups: upright and seated")
    func groups() {
        #expect(FigureReach.Group(.standing) == .upright && FigureReach.Group(.walking) == .upright)
        #expect(FigureReach.Group(.running) == .upright)
        #expect(FigureReach.Group(.resting) == .seated && FigureReach.Group(.reading) == .seated)
    }

    @Test("A height falls in its band: under the ground point in the first, then one band each 0.1, over 1.2 in the last")
    func bands() {
        #expect(FigureReach.bandCount == 14 && FigureReach.bandHeight == 0.1)
        #expect(FigureReach.band(at: -0.08) == 0 && FigureReach.band(at: -0.0001) == 0 && FigureReach.band(at: .nan) == 0)
        #expect(FigureReach.band(at: 0) == 1 && FigureReach.band(at: 0.0999) == 1 && FigureReach.band(at: 0.1) == 2)
        #expect(FigureReach.band(at: 0.88) == 9 && FigureReach.band(at: 1.19) == 12)
        #expect(FigureReach.band(at: 1.2) == 13 && FigureReach.band(at: 3) == 13)
        // A short list of sides goes on with its last value.
        let short = FigureReach(up: 1, down: 0, ahead: [0.3, 0.2], behind: [0.1])
        #expect(short.ahead.count == 14 && short.ahead[13] == 0.2 && short.behind.allSatisfy { $0 == 0.1 })
    }

    @Test("Every body the app draws has a row for each group and slope tier, and every row holds a whole figure")
    func rows() {
        for body in [FigureReach.reference, "middle", "old"] {
            for group in FigureReach.Group.allCases {
              for slope in SlopeTier.allCases {
                guard let row = FigureReach.measured[body]?[group]?[slope] else {
                    Issue.record("no row for \(body), \(group), \(slope)")
                    continue
                }
                // Up past the standing height (the hair at the top of a step); a little under the ground point; in every band up
                // to the top some paint, never further out than the composition leaves room for.
                #expect((1...1.4).contains(row.up), "\(body) \(group) up \(row.up)")
                #expect((0...0.15).contains(row.down), "\(body) \(group) down \(row.down)")
                for band in 0...FigureReach.band(at: row.up) {
                    #expect(row.ahead[band] + row.behind[band] > 0.05, "\(body) \(group) \(slope) band \(band)")
                    #expect(row.ahead[band] <= 0.8 && row.behind[band] <= 0.8, "\(body) \(group) \(slope) band \(band)")
                }
              }
            }
        }
    }

    @Test("A body the table does not hold gets the widest row of its group and slope in every band")
    func unknownBody() {
        for group in FigureReach.Group.allCases {
            for slope in SlopeTier.allCases {
                let posture: Posture = group == .seated ? .resting : .walking
                let unknown = FigureReach.of(bodyID: "someone-new", posture: posture, slope: slope)
                for row in FigureReach.measured.values.compactMap({ $0[group]?[slope] }) {
                    #expect(unknown.up >= row.up && unknown.down >= row.down)
                    for band in 0..<FigureReach.bandCount {
                        #expect(unknown.ahead[band] >= row.ahead[band] && unknown.behind[band] >= row.behind[band])
                    }
                }
            }
        }
        #expect(FigureReach.of(bodyID: nil, posture: .walking, slope: .gentle) == FigureReach.measured[FigureReach.reference]?[.upright]?[.gentle])
        #expect(FigureReach.of(bodyID: "middle", posture: .reading, slope: .steep) == FigureReach.measured["middle"]?[.seated]?[.steep])
    }

    @Test("The zones in points: one a band, from the top of the paint down to under the feet")
    func zones() {
        let reach = FigureReach(
            up: 1.15, down: 0.05, ahead: [0.10, 0.30, 0.25, 0.25, 0.30, 0.45, 0.45, 0.40, 0.30, 0.20, 0.15, 0.12, 0.10],
            behind: [0.30, 0.25, 0.20, 0.20, 0.20, 0.35, 0.35, 0.30, 0.20, 0.15, 0.12, 0.10, 0.10]
        )
        let zones = reach.zones(ground: CGPoint(x: 200, y: 600), height: 200)
        #expect(zones.count == 13, "bands 0 to 12: 1.15 lies in band 12")
        // The top zone: from the paint's top (1.15 of 200 over the ground) to 1.1.
        #expect(abs(zones[0].minY - 370) < 1e-9 && abs(zones[0].maxY - 380) < 1e-9)
        #expect(abs(zones[0].minX - 180) < 1e-9 && abs(zones[0].maxX - 220) < 1e-9)
        // The lowest over the ground point, from 0.1 down to it; and band 0, from it to under the feet, with its own sides.
        let low = zones[zones.count - 2]
        #expect(abs(low.minY - 580) < 1e-9 && abs(low.maxY - 600) < 1e-9)
        #expect(abs(low.minX - 150) < 1e-9 && abs(low.maxX - 260) < 1e-9)
        let under = zones[zones.count - 1]
        #expect(abs(under.minY - 600) < 1e-9 && abs(under.maxY - 610) < 1e-9)
        #expect(abs(under.minX - 140) < 1e-9 && abs(under.maxX - 220) < 1e-9)
        // The bands meet: each starts where the one above it ends.
        for (upper, lower) in zip(zones, zones.dropFirst()) {
            #expect(abs(upper.maxY - lower.minY) < 1e-9)
        }
        #expect(reach.zones(ground: CGPoint(x: 100, y: 500), height: 0).isEmpty)
        #expect(reach.zones(ground: CGPoint(x: CGFloat.nan, y: 500), height: 100).isEmpty)
    }

    private static func parameters(posture: Posture, position: Double = 0.4) -> SceneParameters {
        SceneParameters(
            slopeTier: .uphill, position: position, projectedPosition: nil, weather: .clear, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: posture, keyframePhase: 0, sketch: [],
            figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    @Test("The geometry carries the posture's reach, for the body's own height, round its ground point")
    func geometry() {
        let size = CGSize(width: 402, height: 874)
        let walking = SceneGeometry(size: size, parameters: Self.parameters(posture: .walking), context: .appFullScreen())
        #expect(walking.figureReach == FigureReach.of(bodyID: nil, posture: .walking, slope: .uphill))
        #expect(walking.figureZones == walking.figureReach.zones(ground: walking.figureGround, height: walking.figureHeight))
        let middle = FigureReach.of(bodyID: "middle", posture: .reading, slope: .uphill)
        let grownUp = SceneGeometry(
            size: size, parameters: Self.parameters(posture: .reading), context: .appFullScreen(), figureHeightRatio: 1.189,
            figureReach: middle
        )
        #expect(grownUp.figureReach == middle)
        let bounds = grownUp.figureBounds
        #expect(abs(bounds.minY - (grownUp.figureGround.y - CGFloat(middle.up) * grownUp.figureHeight)) < 1e-6)
        #expect(abs(bounds.maxY - (grownUp.figureGround.y + CGFloat(middle.down) * grownUp.figureHeight)) < 1e-6)
        // The standing figure's rect (the tap on it) lies inside the reach's bounds.
        #expect(walking.figureBounds.contains(walking.figureRect.insetBy(dx: 0.5, dy: 0.5)))
    }
}
