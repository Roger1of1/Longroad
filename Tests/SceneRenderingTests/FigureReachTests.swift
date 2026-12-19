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
        #expect(FigureReach.of(bodyID: "middle", posture: .reading, slope: .recover) == FigureReach.measured["middle"]?[.seated]?[.recover])
    }

    // MARK: - The scene Home's drawn frames

    private static let root: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    /// The repository's table of the drawn Home's frames.
    private static let table: SceneFrameTable? = {
        guard let data = try? Data(contentsOf: root.appendingPathComponent("App/DrawnHome/drawn-home.json")) else { return nil }
        return try? SceneFrameTable.read(data)
    }()

    /// The reference's standing height in figure units (`FigurePartArt.figureHeight`), which the drawn frames are scaled by
    /// whatever the body (`FigurePlacement.scene`).
    private static let referenceHeight: Double = 1168
    /// The body each age's frames are drawn for (`SceneFrameAge`), and its height over the reference's (`FigureBodyFit.measured`).
    private static let bodies: [SceneFrameAge: (key: String, id: String?, ratio: Double)] = [
        .child: (FigureReach.reference, nil, 1), .middle: ("middle", "middle", 1.189), .old: ("old", "old", 0.992),
    ]
    /// The actions (a clip's name after its age) that show while the seated row is in force: the seats, and what shows before
    /// one (`FigureReach.drawnUp`). Every clip counts for the upright row.
    private static let seatedActions: Set<String> = ["seat", "seatYawn", "seatBlink", "sit", "stop", "stand", "standBlink", "walk"]

    /// The highest paint of the repository's drawn frames over the ground point, by body and group, as shares of the body's
    /// standing height: a clip is cropped to its ink (tools/drawn-home/pack.py), so its origin's row is its top.
    private static func drawnTops(_ table: SceneFrameTable) -> [String: [FigureReach.Group: Double]] {
        var tops: [String: [FigureReach.Group: Double]] = [:]
        for (name, clip) in table.clips {
            let parts: [Substring] = name.split(separator: ".")
            guard parts.count == 2, let age = SceneFrameAge(rawValue: String(parts[0])), let body = bodies[age] else {
                Issue.record("\(name): not a clip of an age")
                continue
            }
            let top: Double = clip.originY / table.pixelsPerUnit / (referenceHeight * body.ratio)
            var groups: [FigureReach.Group] = [.upright]
            if seatedActions.contains(String(parts[1])) { groups.append(.seated) }
            for group in groups {
                tops[body.key, default: [:]][group] = max(tops[body.key]?[group] ?? 0, top)
            }
        }
        return tops
    }

    @Test("A row's top is raised to the drawn frames where they rise higher, and nothing else of it moves")
    func raised() throws {
        let row = try #require(FigureReach.measured["old"]?[.upright]?[.steady])
        #expect(row.raised(to: nil) == row && row.raised(to: row.up) == row && row.raised(to: 0.9) == row && row.raised(to: .nan) == row)
        let higher = row.raised(to: 1.22)
        #expect(higher.up == 1.22 && higher.down == row.down && higher.ahead == row.ahead && higher.behind == row.behind)
        // The zones go up to the new top: the row's twelve (under the ground point, then up to 1.1), one from 1.1 to 1.2 and one
        // from 1.2 to 1.22, both with the sides of the row's highest band, so neither is empty.
        let ground = CGPoint(x: 200, y: 600)
        let zones = higher.zones(ground: ground, height: 100)
        #expect(row.zones(ground: ground, height: 100).count == 12 && zones.count == 14)
        #expect(abs(zones[0].minY - 478) < 1e-9 && abs(zones[0].maxY - 480) < 1e-9)
        #expect(abs(zones[1].minY - 480) < 1e-9 && abs(zones[1].maxY - 490) < 1e-9)
        #expect(zones[0].width > 10 && abs(zones[0].width - zones[2].width) < 1e-9 && abs(zones[1].width - zones[2].width) < 1e-9)
        // What the app asks for: the older man's rows at his drawn height, the child's standing row at his stretch, and the
        // grown-up's seated row as measured (the drawn seat and what shows before it lie under it).
        for slope in SlopeTier.allCases {
            #expect(FigureReach.of(bodyID: "old", posture: .walking, slope: slope).up == 1.22)
            #expect(FigureReach.of(bodyID: "old", posture: .resting, slope: slope).up == 1.22)
            #expect(FigureReach.of(bodyID: nil, posture: .standing, slope: slope).up == 1.285)
            #expect(FigureReach.of(bodyID: "middle", posture: .reading, slope: slope) == FigureReach.measured["middle"]?[.seated]?[slope])
        }
        let child = try #require(FigureReach.measured[FigureReach.reference]?[.upright]?[.steady])
        #expect(FigureReach.of(bodyID: nil, posture: .walking, slope: .steady) == child.raised(to: 1.285))
    }

    @Test("The reach holds the scene Home's drawn frames: no clip's paint rises over its body's row, and the drawn tops are the bundled frames'")
    func drawnFrames() throws {
        let table = try #require(Self.table, "the repository's table of the drawn Home's frames")
        let tops = Self.drawnTops(table)
        #expect(Set(tops.keys) == Set(FigureReach.drawnUp.keys), "the bodies drawn: \(tops.keys.sorted())")
        for body in Self.bodies.values {
            for group in FigureReach.Group.allCases {
                let top: Double = try #require(tops[body.key]?[group], "\(body.key) \(group): no drawn clip")
                let written: Double = try #require(FigureReach.drawnUp[body.key]?[group], "\(body.key) \(group): no drawn top")
                // Rounded up to the next 0.005: over the frames, by less than one step.
                let rounded: Double = (top / 0.005 - 1e-9).rounded(.up) * 0.005
                #expect(
                    written >= top - 1e-9 && written - top < 0.005 + 1e-9,
                    "\(body.key) \(group): the drawn frames rise to \(top) of the height; FigureReach.drawnUp says \(written), write \(rounded)"
                )
                let posture: Posture = group == .seated ? .resting : .walking
                for slope in SlopeTier.allCases {
                    let row = FigureReach.of(bodyID: body.id, posture: posture, slope: slope)
                    #expect(row.up >= top - 1e-9, "\(body.key) \(group) \(slope): a drawn frame at \(top) rises over the row's \(row.up)")
                }
            }
        }
    }

    /// `HomeTests.testSceneWordsNeverCoverTheFigure` launches the walking days only, because a seat reaches no higher than its
    /// day's walk at the same place. That holds while this does.
    @Test("A seat's row is never higher than its body's upright row, so words that clear a walk clear the seat")
    func seatsNoHigherThanWalks() {
        for body in Self.bodies.values {
            for slope in SlopeTier.allCases {
                let seated = FigureReach.of(bodyID: body.id, posture: .resting, slope: slope)
                let upright = FigureReach.of(bodyID: body.id, posture: .walking, slope: slope)
                #expect(seated.up <= upright.up, "\(body.key) \(slope): the seat's row rises to \(seated.up), the walk's to \(upright.up)")
            }
        }
    }

    @Test("On every screen the older man's drawn stand and the grown-up's drawn run lie under the zones the words keep off")
    func drawnHeadsUnderTheZones() throws {
        let table = try #require(Self.table, "the repository's table of the drawn Home's frames")
        let screens: [CGSize] = [CGSize(width: 402, height: 874), CGSize(width: 375, height: 667), CGSize(width: 440, height: 956)]
        for size in screens {
            for (clip, age) in [("old.stand", SceneFrameAge.old), ("old.walk", .old), ("middle.run", .middle), ("child.walkStopStretch", .child)] {
                let body = try #require(Self.bodies[age])
                let drawn = try #require(table.clips[clip], "\(clip) is drawn")
                // `parameters(posture:)` stands the figure on Care's slope; the top is the same on every slope.
                let reach = FigureReach.of(bodyID: body.id, posture: .walking, slope: .care)
                let geometry = SceneGeometry(
                    size: size, parameters: Self.parameters(posture: .walking), context: .appFullScreen(),
                    figureHeightRatio: body.ratio, figureReach: reach
                )
                // The frame's top on the screen: its box's top in figure units at the reference's scale (the child's height
                // over 1168 units), over the ground point.
                let child = SceneGeometry(size: size, parameters: Self.parameters(posture: .walking), context: .appFullScreen())
                let pointsPerUnit: CGFloat = child.figureHeight / CGFloat(Self.referenceHeight)
                let head: CGFloat = geometry.figureGround.y - CGFloat(drawn.originY / table.pixelsPerUnit) * pointsPerUnit
                #expect(geometry.figureBounds.minY <= head + 1e-6, "\(clip) on \(size): its top at \(head), the zones' at \(geometry.figureBounds.minY)")
            }
        }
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
            slopeTier: .care, position: position, projectedPosition: nil, weather: .clear, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: posture, keyframePhase: 0, sketch: [],
            figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    @Test("The geometry carries the posture's reach, for the body's own height, round its ground point")
    func geometry() {
        let size = CGSize(width: 402, height: 874)
        let walking = SceneGeometry(size: size, parameters: Self.parameters(posture: .walking), context: .appFullScreen())
        #expect(walking.figureReach == FigureReach.of(bodyID: nil, posture: .walking, slope: .care))
        #expect(walking.figureZones == walking.figureReach.zones(ground: walking.figureGround, height: walking.figureHeight))
        let middle = FigureReach.of(bodyID: "middle", posture: .reading, slope: .care)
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
