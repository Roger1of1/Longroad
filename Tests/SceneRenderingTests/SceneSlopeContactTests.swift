import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The drawn figure on sloped ground (3 December 2026; Roger: "人在坐着和走路的时候跟地面的接触要自然一点"): a clip's ground as the
/// packer measured it (`SceneSlopeContact`, read from the frames' table) and the arguments of the Metal function `standOnSlope`
/// for a slope, a scale and a place. The function itself runs on the GPU; its twin is checked on the real frames by
/// tools/drawn-home/tests/test_ground_contact.py. Here: the repository's table gives every clip a ground that covers every
/// slope tier; level ground asks for nothing; a sole the function lifts lands on the slope line, and past the slope's ends on the
/// level plateau; a seat moves its contact onto the line; a malformed ground leaves its clip as drawn. Foundation only, so it
/// runs on Linux (tools/linux-check/Package.swift.linux).
@Suite("The drawn figure on sloped ground: each clip's ground and the shader's arguments")
struct SceneSlopeContactTests {

    /// The repository's table of the drawn Home's frames.
    private static let table: SceneFrameTable? = {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        guard let data = try? Data(contentsOf: root.appendingPathComponent("App/DrawnHome/drawn-home.json")) else { return nil }
        return try? SceneFrameTable.read(data)
    }()

    /// A walk's ground: the knee ramp, the lean into the climb.
    private static let walk = SceneSlopeContact(
        anchorX: 0, rampTop: 435, rampBottom: 31.25, rampLinear: false, legs: nil, leanPerDegree: 0.3,
        padding: .init(top: 1, bottom: 91, behind: 29, ahead: 55), maxSampleOffset: 139, slopes: (-6, 18)
    )!
    /// A seat's ground: its contact 55 units behind the origin, its legs box.
    private static let seat = SceneSlopeContact(
        anchorX: -55, rampTop: 221.4, rampBottom: 31.25, rampLinear: false,
        legs: .init(x0: 0, x1: 141.5, top: 628.1, bottom: 433.3), leanPerDegree: 0,
        padding: .init(top: 1, bottom: 101, behind: 1, ahead: 1), maxSampleOffset: 156, slopes: (-6, 18)
    )!

    /// Where a point of the drawing at full weight (a sole: on the drawn ground, `x` points from the anchor in the drawing's x)
    /// is drawn, relative to the anchor: the shear lifts it (`lift`), then the lean turns it about the anchor. The map
    /// `standOnSlope` inverts (ground_contact.py's `forward`).
    private func sole(at x: Double, _ a: SceneSlopeContact.Arguments) -> (x: Double, y: Double) {
        let clamped: Double = min(max(x, a.slopeBehind), a.slopeAhead)
        let lift: Double = a.tanSlope * clamped + tan(a.lean) * (x - clamped)
        let dy: Double = -lift
        return (x * cos(a.lean) - dy * sin(a.lean), x * sin(a.lean) + dy * cos(a.lean))
    }

    @Test("the repository's table: every clip has a ground that covers every slope tier, each seat's anchor at its contact")
    func repositoryGrounds() throws {
        let table = try #require(Self.table, "App/DrawnHome/drawn-home.json cannot be read")
        #expect(table.unreadableGrounds.isEmpty)
        for (name, clip) in table.clips {
            let ground = try #require(clip.ground, "\(name) has no ground")
            for tier in SlopeTier.allCases {
                #expect(ground.slopes.contains(tier.degrees), "\(name): \(tier) at \(tier.degrees)° is outside \(ground.slopes)")
            }
            #expect((ground.legs != nil) == name.lowercased().contains("seat"), "\(name)")
            #expect(ground.anchorX == (ground.legs != nil ? -55 : 0), "\(name)")
            #expect(ground.leanPerDegree == ((name.contains("walk") || name.contains("run")) && !name.hasPrefix("old.") ? 0.3 : 0), "\(name)")
            #expect(ground.rampLinear == (name.hasPrefix("old.") && ground.legs == nil), "\(name)")
        }
    }

    @Test("level ground asks for nothing: every frame is drawn as it is")
    func levelGround() {
        #expect(Self.walk.arguments(slopeDegrees: 0, pointsPerUnit: 0.17, origin: CGPoint(x: 30, y: 120), ends: nil) == nil)
        #expect(Self.seat.arguments(slopeDegrees: 0, pointsPerUnit: 0.17, origin: CGPoint(x: 30, y: 120), ends: -40...60) == nil)
        #expect(Self.walk.arguments(slopeDegrees: .nan, pointsPerUnit: 0.17, origin: .zero, ends: nil) == nil)
        #expect(Self.walk.arguments(slopeDegrees: 11, pointsPerUnit: 0, origin: .zero, ends: nil) == nil)
    }

    @Test("a sole the function lifts lands on the slope line, leaning or not, at every tier")
    func solesOnTheSlope() throws {
        for ground in [Self.walk, Self.seat] {
            for degrees in [-6.0, 11, 18] {
                let a = try #require(ground.arguments(slopeDegrees: degrees, pointsPerUnit: 0.168, origin: CGPoint(x: 40, y: 200), ends: nil))
                for x in [-60.0, -10, 25, 80] {
                    let drawn = sole(at: x, a)
                    // On the line through the anchor: y = -tan(θ) x (y down), the anchor moved onto the ground by `move`.
                    #expect(abs(drawn.y + tan(degrees * .pi / 180) * drawn.x) < 1e-9, "\(degrees)° at \(x): \(drawn)")
                }
            }
        }
    }

    @Test("past the slope's ends a sole lands on the level plateau, the body leaning still")
    func solesPastTheEnds() throws {
        let k: Double = 0.168
        let ends: ClosedRange<Double> = -22...51
        let a = try #require(Self.walk.arguments(slopeDegrees: 18, pointsPerUnit: k, origin: CGPoint(x: 40, y: 200), ends: ends))
        let t: Double = tan(18 * .pi / 180)
        for x in [-70.0, -40, -25, 55, 80, 120] {
            let drawn = sole(at: x, a)
            let groundX: Double = min(max(drawn.x, ends.lowerBound), ends.upperBound)
            #expect(abs(drawn.y + t * groundX) < 1e-9, "at \(x): \(drawn), the plateau at \(-t * groundX)")
        }
        #expect(a.lean > 0, "the walk leans into the climb")
    }

    @Test("a seat: the anchor at its contact in the padded view, moved down onto the line, its legs in points")
    func seat() throws {
        let k: Double = 0.168
        let a = try #require(Self.seat.arguments(slopeDegrees: 18, pointsPerUnit: k, origin: CGPoint(x: 40, y: 70), ends: nil))
        #expect(abs(Double(a.anchor.x) - (1 * k + 40 - 55 * k)) < 1e-12)
        #expect(abs(Double(a.anchor.y) - (1 * k + 70)) < 1e-12)
        #expect(abs(a.move - tan(18 * .pi / 180) * 55 * k) < 1e-12, "the contact behind the origin is lower on an uphill")
        #expect(a.lean == 0 && abs(a.tanSlope - tan(18 * .pi / 180)) < 1e-12)
        #expect(a.legs == SceneSlopeContact.Legs(x0: 0, x1: 141.5 * k, top: 628.1 * k, bottom: 433.3 * k))
        #expect(a.rampTop == 221.4 * k && a.rampBottom == 31.25 * k && !a.rampLinear)
        let downhill = try #require(Self.seat.arguments(slopeDegrees: -6, pointsPerUnit: k, origin: CGPoint(x: 40, y: 70), ends: nil))
        #expect(downhill.move < 0, "the contact behind the origin is higher on a downhill")
        // A seat whose contact lies past the slope's end sits on the plateau's height.
        let corner = try #require(Self.seat.arguments(slopeDegrees: 18, pointsPerUnit: k, origin: CGPoint(x: 40, y: 70), ends: -4...60))
        #expect(abs(corner.move - tan(18 * .pi / 180) * 4) < 1e-12)
    }

    @Test("the padding and the largest offset in points, grown past the measured slopes by the tangents' ratio")
    func room() throws {
        let k: Double = 0.2
        let a = try #require(Self.walk.arguments(slopeDegrees: 11, pointsPerUnit: k, origin: .zero, ends: nil))
        #expect(a.padding == SceneSlopeContact.Padding(top: 1 * k, bottom: 91 * k, behind: 29 * k, ahead: 55 * k))
        #expect(a.maxSampleOffset == 139 * k)
        let steeper = try #require(Self.walk.arguments(slopeDegrees: 24, pointsPerUnit: k, origin: .zero, ends: nil))
        let growth: Double = tan(24 * .pi / 180) / tan(18 * .pi / 180)
        #expect(abs(steeper.maxSampleOffset - 139 * k * growth) < 1e-9)
        #expect(SceneSlopeContact.growth(slopeDegrees: -6, measured: -6...18) == 1)
        #expect(SceneSlopeContact.growth(slopeDegrees: -8, measured: 0...18) == 2)
    }

    @Test("a table's ground: read with its clip; a malformed one leaves the clip as drawn and is named; none, as drawn")
    func reading() throws {
        func table(_ ground: String?) -> Data {
            let key: String = ground.map { ", \"ground\": \($0)" } ?? ""
            let json = """
            {"format": "longroad-drawn-home", "version": 1, "pixelsPerUnit": 0.48, "clips": {"middle.walk": {"file": "a.frames",
             "fps": 15, "size": [10, 20], "originPx": [5, 19], "frames": [[0, 4], [4, 5]]\(key)}}}
            """
            return Data(json.utf8)
        }
        let good = """
        {"rule": "walk", "height": 1450, "anchorX": 0, "ramp": [435, 31.25], "rampLinear": false, "legs": null,
         "leanPerDegree": 0.3, "padding": {"top": 1, "bottom": 91, "behind": 29, "ahead": 55}, "maxSampleOffset": 139,
         "slopes": [-6, 18]}
        """
        let read = try SceneFrameTable.read(table(good))
        #expect(read.clips["middle.walk"]?.ground == Self.walk)
        #expect(read.unreadableGrounds.isEmpty)
        for bad in [good.replacingOccurrences(of: "[435, 31.25]", with: "[31.25, 435]"),
                    good.replacingOccurrences(of: "\"legs\": null", with: "\"legs\": [0, 1]"),
                    good.replacingOccurrences(of: "\"maxSampleOffset\": 139", with: "\"maxSampleOffset\": -1"),
                    "\"a ground\""] {
            let other = try SceneFrameTable.read(table(bad))
            #expect(other.clips["middle.walk"] != nil, "a bad ground does not refuse the table")
            #expect(other.clips["middle.walk"]?.ground == nil)
            #expect(other.unreadableGrounds == ["middle.walk"], "\(bad)")
        }
        let none = try SceneFrameTable.read(table(nil))
        #expect(none.clips["middle.walk"]?.ground == nil && none.unreadableGrounds.isEmpty)
    }

    @Test("the slope's ends from the figure's ground point: the line's corners, none without ground")
    func slopeEnds() throws {
        let layout = PlaceholderLayout(size: CGSize(width: 402, height: 874), canvas: .appScreen, slope: .recover, composition: .fullScreen)
        let point: CGPoint = layout.groundPoint(at: 0)
        let ends = try #require(layout.slopeEnds(from: point))
        #expect(abs(ends.lowerBound - Double(layout.groundStart.x - point.x)) < 1e-9)
        #expect(abs(ends.upperBound - Double(layout.groundEnd.x - point.x)) < 1e-9)
        #expect(ends.lowerBound < 0, "the road starts behind the figure's first place")
        let circular = PlaceholderLayout(size: CGSize(width: 76, height: 76), canvas: .accessoryCircular, slope: .recover)
        #expect(circular.slopeEnds(from: .zero) == nil)
    }
}
