import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The two words a touch writes on the Home Screen widgets' picture (25 December 2026, D-UI-25,
/// `docs/plans/2026-12-24-clear-first-minute.md`, section 3.13 (b)): on every slope and size, at every place on the road and whoever is
/// drawn, their rooms are free. No word meets him, the sky's piece, the ground line, the line along the top or the picture's edge,
/// and each stands by what it names. That every word fits its room is `WidgetWordsWidthTests`. Foundation only: this file also runs on
/// Linux (`tools/linux-check/Package.swift.linux`).
@Suite("The words a touch writes on the Home Screen widgets' picture")
struct SceneLinePlacesTests {

    // MARK: - He

    /// How high his ink reaches over his foot, in columns of 0.04 of his height across him from `left` on, over every frame of every clip
    /// the widgets play: measured on 25 December 2026 from the drawn frames (`clips()` and `outline(_:)` of
    /// tools/widget-bake/tests/test_drawn_clear_of_sky.py), rounded up. Without the child's long stretch, which reaches further to the
    /// right: standing still he walks on the widget (`SceneParameters.walkingByDay(focusActive:)`).
    private struct Outline {
        let left: CGFloat
        let tops: [CGFloat]

        static let column: CGFloat = 0.04
        /// The three ages walking, standing and seated.
        static let walker = Outline(left: -0.52, tops: [
            0.38, 0.42, 0.42, 0.42, 0.41, 0.64, 0.75, 0.99, 1.05, 1.07, 1.16, 1.23, 1.25, 1.26, 1.26, 1.26, 1.23, 1.04, 1.02, 0.8, 0.71, 0.58, 0.06,
        ])
        /// The child and the grown-up in a run.
        static let runner = Outline(left: -0.4, tops: [
            0.37, 0.81, 0.82, 1.14, 1.17, 1.18, 1.18, 1.13, 1.13, 1.31, 1.35, 1.36, 1.36, 1.36, 1.35, 1.31, 0.97, 1.01, 1.01, 1.0,
        ])

        /// The columns on the picture, each from its ink's top down to the ground under it: the widgets bend him to the slope
        /// (`PlaceholderLayout.figureShear`).
        func columns(on layout: PlaceholderLayout, at u: Double) -> [CGRect] {
            let foot: CGPoint = layout.groundPoint(at: u)
            let height: CGFloat = layout.figureHeight
            let width: CGFloat = Self.column * height
            return tops.enumerated().map { index, top in
                let x: CGFloat = foot.x + (left + CGFloat(index) * Self.column) * height
                let ground: CGFloat = min(layout.groundY(at: x), layout.groundY(at: x + width))
                return CGRect(x: x, y: ground - top * height, width: width, height: top * height)
            }
        }
    }

    // MARK: - Every picture

    /// One picture and its places.
    private struct Seen: CustomStringConvertible {
        let canvas: SceneCanvas
        let size: CGSize
        let slope: SlopeTier
        let u: Double
        let weather: Weather?
        let isRunning: Bool
        let layout: PlaceholderLayout
        let band: SceneLineBand
        let places: SceneLinePlaces

        /// The narrowest small widget: the word over its sky's piece has the least room.
        var isNarrowest: Bool { size.width <= 141 }
        /// Every piece of the sky's paint, the sun where it stands by day.
        var sky: [CGRect] {
            weather.map { WatercolorSky.pieces($0, in: layout, figureAt: u).map(\.paint) } ?? []
        }
        var him: [CGRect] { (isRunning ? Outline.runner : .walker).columns(on: layout, at: u) }
        var description: String {
            "\(canvas) \(size) \(slope) u = \(u) \(weather.map { "\($0)" } ?? "no sky")\(isRunning ? ", running" : "")"
        }
    }

    /// Every size, slope and sky, forty steps of the road, he on his feet or in a run.
    private static func every(_ canvas: SceneCanvas) throws -> [Seen] {
        var all: [Seen] = []
        for (family, size) in SceneLineBandTests.sizes where family == canvas {
            let band = try #require(SceneLineBand(canvas: canvas, size: size))
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope)
                for step in 0...40 {
                    let u = Double(step) / 40
                    for weather in [Weather.clear, .cloudy, .rain, nil] {
                        for isRunning in [false, true] {
                            let parameters = picture(slope: slope, position: u, weather: weather, posture: isRunning ? .running : .walking)
                            let places = try #require(SceneLinePlaces(parameters: parameters, canvas: canvas, size: size))
                            all.append(Seen(
                                canvas: canvas, size: size, slope: slope, u: u, weather: weather, isRunning: isRunning, layout: layout,
                                band: band, places: places
                            ))
                        }
                    }
                }
            }
        }
        return all
    }

    static func picture(
        slope: SlopeTier, position: Double, weather: Weather? = .clear, posture: Posture = .walking, sketch: SketchFlags = []
    ) -> SceneParameters {
        SceneParameters(
            slopeTier: slope, position: position, projectedPosition: nil, weather: weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: posture, keyframePhase: 0, sketch: sketch, figureOpacity: 1,
            subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    // MARK: - The rooms are free

    @Test("The word by the sky's piece meets neither him, the piece, the ground, the line nor the edge", arguments: [SceneCanvas.systemSmall, .systemMedium])
    func theSkysWord(canvas: SceneCanvas) throws {
        for seen in try Self.every(canvas) {
            guard let word = seen.places.energy else {
                #expect(seen.weather == nil, "\(seen): a sky without its word")
                continue
            }
            #expect(seen.weather != nil, "\(seen): a word without a reading")
            let room: CGRect = word.room
            #expect(room.minX >= 10 && room.maxX <= seen.size.width - 10 && room.minY >= seen.band.top, "\(seen): \(room) at the edge")
            for column in seen.him {
                #expect(!column.insetBy(dx: -0.5, dy: -0.5).intersects(room), "\(seen): \(room) and his ink at \(column)")
            }
            for paint in seen.sky {
                #expect(!paint.insetBy(dx: -0.9, dy: -0.9).intersects(room), "\(seen): \(room) and the sky's piece \(paint)")
            }
            let ground: CGFloat = min(seen.layout.groundY(at: room.minX), seen.layout.groundY(at: room.maxX))
            #expect(room.maxY + 2 <= ground, "\(seen): \(room), the ground at \(ground)")
            // A room may begin 1 pt inside the band: a line's ink is a little lower than its box.
            #expect(room.minY >= seen.band.bottom - 1 || room.minX >= seen.places.answer.maxX + 8 - 1e-9, "\(seen): \(room) and the line")
        }
    }

    @Test("The hill's word stands in the hill, where there is more of it: right uphill, left otherwise", arguments: [SceneCanvas.systemSmall, .systemMedium])
    func theHillsWord(canvas: SceneCanvas) throws {
        for seen in try Self.every(canvas) {
            let word: SceneLinePlaces.Word = seen.places.recovery
            let isUphill: Bool = seen.slope == .care || seen.slope == .recover
            #expect(word.edge == (isUphill ? .right : .left), "\(seen)")
            let side: CGFloat = canvas == .systemMedium ? 16 : 12
            let bottom: CGFloat = canvas == .systemMedium ? 7 : 6
            #expect(word.room.minX >= side - 1e-9 && word.room.maxX <= seen.size.width - side + 1e-9, "\(seen): \(word.room)")
            #expect(abs((isUphill ? seen.size.width - word.room.maxX : word.room.minX) - side) < 1e-9, "\(seen): at its margin")
            #expect(abs(seen.size.height - word.room.maxY - bottom) < 1e-9, "\(seen)")
            let ground: CGFloat = max(seen.layout.groundY(at: word.room.minX), seen.layout.groundY(at: word.room.maxX))
            #expect(word.room.minY >= ground + 3 - 1e-9, "\(seen): \(word.room), the ground at \(ground)")
            #expect(word.room.height >= seen.band.wordSize * SceneLineBand.inkHeight, "\(seen): \(word.room.height) pt high")
        }
    }

    @Test("The line along the top ends before his hair and before the word that shares its band", arguments: [SceneCanvas.systemSmall, .systemMedium])
    func theLine(canvas: SceneCanvas) throws {
        for seen in try Self.every(canvas) {
            for line in [seen.places.words, seen.places.answer] {
                #expect(line.minY == seen.band.top && line.minX >= 10 && line.maxX <= seen.size.width - 10, "\(seen): \(line)")
                #expect(!seen.him.contains { $0.insetBy(dx: -0.5, dy: 0).intersects(line) }, "\(seen): \(line) and his hair")
                if let word = seen.places.energy, word.room.minY < seen.band.top + 1, line == seen.places.answer {
                    #expect(line.maxX <= word.room.minX - 8 + 1e-9, "\(seen): \(line) and \(word.room)")
                }
            }
            // Only a runner's hair comes up into the band, high on a steep road.
            let whole = CGRect(x: 10, y: seen.band.top, width: seen.size.width - 20, height: seen.band.height)
            if !seen.isRunning || seen.slope == .go || seen.slope == .steady {
                #expect(seen.places.words == whole, "\(seen): \(seen.places.words)")
            }
            #expect(seen.places.words.width >= (canvas == .systemMedium ? 96 : 78), "\(seen): \(seen.places.words.width) pt for the line")
        }
    }

    // MARK: - How large, and where

    /// The two words are 12.5 pt on the small widget and 14 on the medium one, with 0.85 of it as the least before a word would have to
    /// move (section 3.13 (b)). One case goes under it, on purpose: a run on the steepest hill, for the few steps in which the flying
    /// hair of the grown-up passes the small widget's word.
    @Test("Every room holds its longest word at 0.85 of its size or more, but for a run on the steepest hill of a small widget")
    func largeEnough() throws {
        for canvas in [SceneCanvas.systemSmall, .systemMedium] {
            for seen in try Self.every(canvas) {
                let size: CGFloat = seen.band.wordSize
                func scale(_ room: CGRect, _ longest: CGFloat) -> CGFloat {
                    min(1, room.width / (longest * size), room.height / (SceneLineBand.inkHeight * size))
                }
                if let word = seen.places.energy {
                    let held: CGFloat = scale(word.room, SceneLineBand.longestEnergyWord)
                    let least: CGFloat = canvas == .systemMedium ? 1 : seen.isRunning && seen.slope == .recover ? 0.6 : seen.isNarrowest ? 0.8 : 0.85
                    #expect(held >= least - 1e-9, "\(seen): \(held)")
                }
                let held: CGFloat = scale(seen.places.recovery.room, SceneLineBand.longestRecoveryWord)
                #expect(held >= (canvas == .systemMedium ? 0.95 : 0.85), "\(seen): \(held)")
            }
        }
    }

    @Test("The word by the sky's piece is by it: right over it on the small widget; on the medium one beside, under or over it")
    func nextToThePiece() throws {
        for seen in try Self.every(.systemSmall) {
            guard let word = seen.places.energy, let paint = seen.sky.first else { continue }
            let isRight: Bool = seen.layout.weatherPlace(figureAt: seen.u).side > 0
            #expect(word.edge == (isRight ? .right : .left), "\(seen)")
            #expect((isRight ? word.room.maxX : word.room.minX) == (isRight ? seen.size.width - 10 : 10), "\(seen): at its margin")
            // Even "Low energy", the shortest, at the smallest it is set, reaches over the piece's middle.
            let shortest: CGFloat = 4.4 * seen.band.wordSize * SceneLineBand.smallestScale
            let reach: ClosedRange<CGFloat> = isRight ? (word.room.maxX - shortest)...word.room.maxX : word.room.minX...(word.room.minX + shortest)
            #expect(reach.contains(paint.midX), "\(seen): \(reach), the piece at \(paint.midX)")
        }
        for seen in try Self.every(.systemMedium) {
            guard let word = seen.places.energy else { continue }
            let paint: CGRect = seen.sky.reduce(CGRect.null) { $0.union($1) }
            let across: CGFloat = max(word.room.minX - paint.maxX, paint.minX - word.room.maxX, 0)
            let down: CGFloat = max(word.room.minY - paint.maxY, paint.minY - word.room.maxY, 0)
            #expect(across <= 17 && down <= 14, "\(seen): \(across) and \(down) pt from the piece")
        }
    }

    @Test("Under the sun a word leaves room for it to sink at dusk wherever there is any")
    func theSunSinks() throws {
        for seen in try Self.every(.systemMedium) where seen.weather == .clear {
            guard let word = seen.places.energy, word.edge == .middle, let sun = seen.sky.first else { continue }
            let sunk: CGFloat = sun.maxY + SceneGeometry.sunDrop * seen.layout.weatherSize
            guard word.room.minY < sunk else { continue }
            // Closer than that only at the left, where the line begins and no other place is free.
            #expect(seen.layout.weatherPlace(figureAt: seen.u).side < 0, "\(seen): \(word.room), the sun sinks to \(sunk)")
            let lower: CGFloat = sunk + 1 + word.room.height + 3
            let ground: CGFloat = min(seen.layout.groundY(at: word.room.minX), seen.layout.groundY(at: word.room.maxX))
            #expect(lower > ground, "\(seen): there is room under it")
        }
    }
}
