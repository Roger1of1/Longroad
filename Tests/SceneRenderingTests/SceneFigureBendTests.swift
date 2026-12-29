import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// How a drawing made on level ground stands on a hill in the widget in which he lives (`SceneFigureBend`, D-UI-33): his soles on the road, his
/// uprights upright, his face in its own shape.
@Suite("Him on a hill")
struct SceneFigureBendTests {

    /// The four roads on the wide picture, the child's and the grown-up's height on it.
    private static let roads: [(SlopeTier, PlaceholderLayout)] = SlopeTier.allCases.map { slope in
        (slope, PlaceholderLayout(size: CGSize(width: 364, height: 170), canvas: .systemMedium, slope: slope, composition: .living))
    }

    private static func bends() throws -> [(name: String, layout: PlaceholderLayout, bend: SceneFigureBend, tall: CGFloat, pixel: CGFloat)] {
        let clips = try #require(HomeScreenWidgets.clips)
        let pixel: CGFloat = 1 / CGFloat(clips.scale)
        return try Self.roads.flatMap { slope, layout in
            try ["child", "middle", "old"].map { age in
                let tall: CGFloat = CGFloat(try #require(clips.tall(age + ".stand"))) * pixel
                return ("\(age) \(slope)", layout, SceneFigureBend(gradient: layout.figureShear, tall: tall), tall, pixel)
            }
        }
    }

    @Test("What touches level ground touches the road, wherever it is; what is upright stays upright; the point he stands on stays")
    func hisSoles() throws {
        for (name, layout, bend, tall, _) in try Self.bends() {
            #expect(bend.place(.zero) == .zero, "\(name)")
            #expect(bend.isLevel == (layout.figureShear == 0), "\(name)")
            for x in stride(from: CGFloat(-40), through: 40, by: 5) {
                let sole: CGPoint = bend.place(CGPoint(x: x, y: 0))
                #expect(abs(sole.y - layout.figureShear * sole.x) < 1e-9, "\(name) at \(x)")
                let hair: CGPoint = bend.place(CGPoint(x: x, y: -tall))
                #expect(abs(hair.x - sole.x) < 1e-9, "\(name) at \(x)")
                #expect(hair.y < sole.y, "\(name) at \(x)")
            }
        }
    }

    @Test("His face keeps its shape: level within 3.5 degrees where he stands, within 7 where he sits, on a road of 18; the slope runs out evenly on the way up")
    func hisFace() throws {
        /// How far a level line of the drawing `height` over the ground stands askew, across a head 20 pt wide.
        func askew(_ bend: SceneFigureBend, at height: CGFloat) -> CGFloat {
            let left: CGPoint = bend.place(CGPoint(x: -5, y: -height))
            let right: CGPoint = bend.place(CGPoint(x: 15, y: -height))
            return abs(atan2(right.y - left.y, right.x - left.x)) * 180 / .pi
        }
        for (name, layout, bend, tall, _) in try Self.bends() {
            // The eyes, measured in the drawings: 0.86 to 0.94 of his height where he stands, 0.53 to 0.61 where he sits.
            for share in [CGFloat(0.86), 0.94] { #expect(askew(bend, at: share * tall) < 3.5, "\(name) standing: \(askew(bend, at: share * tall))") }
            for share in [CGFloat(0.53), 0.61] { #expect(askew(bend, at: share * tall) < 7, "\(name) seated: \(askew(bend, at: share * tall))") }
            #expect(askew(bend, at: CGFloat(SceneFigureBend.share) * tall) < 1e-6, "\(name)")
            let road: CGFloat = abs(CGFloat(layout.slopeRadians)) * 180 / .pi
            #expect(abs(askew(bend, at: 0) - road) < 1e-6, "\(name)")
            let halfWay: CGPoint = bend.place(CGPoint(x: 10, y: -CGFloat(SceneFigureBend.share) * tall / 2))
            let depth: CGFloat = 1 - bend.gradient * 10 / (CGFloat(SceneFigureBend.share) * tall)
            #expect(abs(halfWay.y - (10 * bend.gradient - CGFloat(SceneFigureBend.share) * tall / 2) / depth) < 1e-9, "\(name)")
            // Until 28 December 2026 the whole slope went through his face.
            let before = SceneFigureBend(gradient: layout.figureShear, tall: nil)
            #expect(abs(askew(before, at: 0.88 * tall) - road) < 1e-6, "\(name)")
        }
    }

    @Test("He keeps his size: no part of any drawing in the widget's table grows or shrinks by more than a quarter on the steepest road (the seated child's hand behind him), a head by more than a twentieth")
    func hisSize() throws {
        let clips = try #require(HomeScreenWidgets.clips)
        for (name, _, bend, _, pixel) in try Self.bends() {
            let age: Substring = name.prefix { $0 != " " }
            for (clip, drawn) in clips.clips where clip.hasPrefix(age + ".") {
                let ends: [Int] = [drawn.tops.from, drawn.tops.from + drawn.tops.column * drawn.tops.heights.count]
                for end in ends {
                    let x: CGFloat = CGFloat(end) * pixel
                    let taller: CGFloat = bend.place(CGPoint(x: x, y: 0)).y - bend.place(CGPoint(x: x, y: -1)).y
                    #expect(taller > 0.8 && taller < 1.25, "\(name) \(clip) at \(x): \(taller)")
                }
            }
            for x in [CGFloat(-5), 0, 10] {
                let taller: CGFloat = bend.place(CGPoint(x: x, y: 0)).y - bend.place(CGPoint(x: x, y: -1)).y
                #expect(abs(taller - 1) < 0.05, "\(name): \(taller)")
            }
        }
    }

    @Test("The rows handed to SwiftUI put every point where the bend does; without his height they are the plain shear")
    func theRows() throws {
        let foot = CGPoint(x: 31, y: 97)
        for (name, layout, bend, _, _) in try Self.bends() {
            for made in [bend, SceneFigureBend(gradient: layout.figureShear, tall: nil)] {
                let rows: [[CGFloat]] = made.rows(about: foot)
                for x in stride(from: CGFloat(0), through: 70, by: 10) {
                    for y in stride(from: CGFloat(0), through: 110, by: 10) {
                        let sums: [CGFloat] = (0..<3).map { x * rows[0][$0] + y * rows[1][$0] + rows[2][$0] }
                        let place: CGPoint = made.place(CGPoint(x: x - foot.x, y: y - foot.y))
                        #expect(sums[2] > 0.5, "\(name): the picture folds over")
                        #expect(abs(sums[0] / sums[2] - (foot.x + place.x)) < 1e-9 && abs(sums[1] / sums[2] - (foot.y + place.y)) < 1e-9, "\(name)")
                    }
                }
            }
            let plain: [[CGFloat]] = SceneFigureBend(gradient: layout.figureShear, tall: nil).rows(about: foot)
            #expect(plain == [[1, layout.figureShear, 0], [0, 1, 0], [0, -layout.figureShear * foot.x, 1]], "\(name)")
        }
        for tall in [CGFloat(0), -3, .nan, .infinity] { #expect(SceneFigureBend(gradient: -0.3, tall: tall).upright == nil, "\(tall)") }
    }

    @Test("The bounds of a tile on the hill hold every point of it")
    func theBounds() throws {
        let tile = CGRect(x: -30, y: -110, width: 78, height: 112)
        for (name, _, bend, _, _) in try Self.bends() {
            let bounds: CGRect = bend.bounds(of: tile).insetBy(dx: -1e-9, dy: -1e-9)
            for across in 0...6 {
                for down in 0...6 {
                    let point = CGPoint(x: tile.minX + tile.width * CGFloat(across) / 6, y: tile.minY + tile.height * CGFloat(down) / 6)
                    #expect(bounds.contains(bend.place(point)), "\(name): \(point)")
                }
            }
        }
    }

    @Test("The room he takes is worked out for the smallest and the tallest of the three as the widget's table has them")
    func theOutlinesHeights() throws {
        let clips = try #require(HomeScreenWidgets.clips)
        let shares: [Double] = try ["child", "middle", "old"].map { try #require(clips.tall($0 + ".stand")) / clips.pxPerUnit / SceneTouchPlace.childUnits }
        #expect(abs(Double(SceneFigureRoom.smallest) - (shares.min() ?? 0)) < 0.01, "\(shares)")
        #expect(abs(Double(SceneFigureRoom.tallest) - (shares.max() ?? 0)) < 0.01, "\(shares)")
    }
}
