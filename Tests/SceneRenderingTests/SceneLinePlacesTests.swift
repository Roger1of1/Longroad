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

    /// His ink on the picture, whichever frame is shown: the measured outline (`SceneFigureRoom.Outline`), each column from its top down
    /// to the ground under it, which bends him to the slope.
    static func ink(_ outline: SceneFigureRoom.Outline, on layout: PlaceholderLayout, at u: Double) -> [CGRect] {
        let foot: CGPoint = layout.groundPoint(at: u)
        let height: CGFloat = layout.figureHeight
        let width: CGFloat = SceneFigureRoom.Outline.column * height
        return outline.tops.enumerated().map { index, top in
            let x: CGFloat = foot.x + (outline.start + CGFloat(index) * SceneFigureRoom.Outline.column) * height
            let ground: CGFloat = min(layout.groundY(at: x), layout.groundY(at: x + width))
            return CGRect(x: x, y: ground - top * height, width: width, height: top * height)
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

        /// Every piece of the sky's paint, the sun where it stands by day.
        var sky: [CGRect] {
            weather.map { WatercolorSky.pieces($0, in: layout, figureAt: u).map(\.paint) } ?? []
        }
        var him: [CGRect] { SceneLinePlacesTests.ink(isRunning ? .runner : .walker, on: layout, at: u) }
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
            let isInside: Bool = room.minX >= 10 - 1e-9 && room.maxX <= seen.size.width - 10 + 1e-9
            #expect(isInside && room.minY >= seen.places.words.minY, "\(seen): \(room) at the edge")
            // Under the small widget's word the end of its own room is the air: the ink ends 1.5 pt over it.
            let air: CGFloat = canvas == .systemMedium ? 1.9 : 0
            for column in seen.him {
                #expect(!column.insetBy(dx: -1.9, dy: -air).intersects(room), "\(seen): \(room) and his ink at \(column)")
            }
            // 0.9 pt of a picture 170 pt high, in proportion on every size, as the picture is.
            let between: CGFloat = 0.9 * seen.size.height / 170
            for paint in seen.sky {
                #expect(!paint.insetBy(dx: -between, dy: -between).intersects(room), "\(seen): \(room) and the sky's piece \(paint)")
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
            let bottom: CGFloat = (canvas == .systemMedium ? 7 : 6) * seen.size.height / 170
            #expect(word.room.minX >= side - 1e-9 && word.room.maxX <= seen.size.width - side + 1e-9, "\(seen): \(word.room)")
            #expect(abs((isUphill ? seen.size.width - word.room.maxX : word.room.minX) - side) < 1e-9, "\(seen): at its margin")
            #expect(abs(seen.size.height - word.room.maxY - bottom) < 1e-9, "\(seen)")
            let ground: CGFloat = max(seen.layout.groundY(at: word.room.minX), seen.layout.groundY(at: word.room.maxX))
            // Under the path and the grass's light edge (3 pt under the line until the coast, 25 December 2026).
            #expect(word.room.minY >= ground + 0.06 * seen.layout.figureHeight - 1e-9, "\(seen): \(word.room), the ground at \(ground)")
            // High enough for the word at its size; 97 % of it on the smallest small widgets, whose hill is the flattest.
            #expect(word.room.height >= 0.97 * seen.band.wordSize * SceneLineBand.inkHeight, "\(seen): \(word.room.height) pt high")
        }
    }

    @Test("The line keeps its whole width over his hair, and after a touch ends before the word that shares its band", arguments: [SceneCanvas.systemSmall, .systemMedium])
    func theLine(canvas: SceneCanvas) throws {
        for seen in try Self.every(canvas) {
            let line: CGRect = seen.places.words
            #expect(line.minX == 10 && line.maxX == seen.size.width - 10 && line.height == seen.band.height, "\(seen): \(line)")
            #expect(!seen.him.contains { $0.minY < line.maxY - 1e-9 }, "\(seen): \(line) and his hair")
            // Only a runner's hair comes up into the band, high on a steep road; the line then stands a few points higher.
            let rise: CGFloat = seen.band.top - line.minY
            let mayRise: Bool = seen.isRunning && (seen.slope == .recover || seen.slope == .care)
            #expect(rise == 0 || (mayRise && rise > 0 && line.minY >= 3 && seen.u > 0.75), "\(seen): \(rise) pt higher")
            let answer: CGRect = seen.places.answer
            #expect(answer.minX == line.minX && answer.minY == line.minY && answer.height == line.height, "\(seen): \(answer)")
            if let word = seen.places.energy, word.room.minY == line.minY {
                #expect(abs(word.room.minX - 8 - answer.maxX) < 1e-9, "\(seen): \(answer) and \(word.room)")
            } else {
                #expect(answer == line, "\(seen): \(answer)")
            }
        }
    }

    // MARK: - How large, and where

    /// The two words are 12.5 pt on the small widget and 14 on the medium one, with 0.85 of it as the least before a word would have to
    /// move (section 3.13 (b)); the smallest iPhone's widget is just there. One case goes under it, on purpose: a run on the steepest
    /// hill, for the few steps in which the flying hair passes the small widget's word.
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
                    let least: CGFloat = canvas == .systemMedium ? 1 : seen.isRunning && seen.slope == .recover ? 0.58 : 0.85
                    #expect(held >= least - 1e-3, "\(seen): \(held)")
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
            let margin: CGFloat = isRight ? seen.size.width - word.room.maxX : word.room.minX
            #expect(abs(margin - 10) < 1e-9, "\(seen): at its margin")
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
            // 14 pt under or over it at the most, but for the rain and a runner at the end of a steep road (17).
            #expect(across <= 17 && down <= (seen.isRunning ? 17 : 14), "\(seen): \(across) and \(down) pt from the piece")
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
