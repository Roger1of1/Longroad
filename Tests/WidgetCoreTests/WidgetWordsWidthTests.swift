import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import SceneRendering
@testable import WidgetCore

/// The widget's words and the room they have (25 December 2026, D-UI-25): the line from edge to edge of the picture (`SceneLineBand`),
/// and after a touch the word by the sky's piece and the word in the hill (`SceneLinePlaces`). Each is set smaller where it is too long
/// and never cut. Widths are read from the app's own font file, so this runs off the Mac, where nothing draws text.
@Suite("The Home Screen widget's words fit their line")
struct WidgetWordsWidthTests {

    /// Every line along the top with the widest numbers it can carry, in one language: those that stand at rest, and those a touch can
    /// turn them into.
    private static func lines(_ language: CopyLanguage, _ face: FontWidths) -> (rest: [String], numbers: [String]) {
        func widest(_ values: [String]) -> String {
            values.max { face.width(of: $0, size: 14) < face.width(of: $1, size: 14) } ?? ""
        }
        // A quarter hour of the day for the energy's end, any minute for a focus stretch's; three to twelve hours of sleep; hundreds
        // of steps under the larger goal.
        let quarter: String = widest((0..<96).map { ClockText.text(minuteOfDay: $0 * 15, language: language) })
        let minute: String = widest((0..<1_440).map { ClockText.text(minuteOfDay: $0, language: language) })
        let asleep: String = widest((180...720).map { WidgetFacts.hours($0, language) })
        let usual: String = widest((300...599).map { WidgetFacts.hours($0, language) })
        let numbers: [String: String] = [
            WidgetFacts.Name.clock: quarter, WidgetFacts.Name.asleep: asleep, WidgetFacts.Name.usual: usual,
            WidgetFacts.Name.typical: widest((1...79).map { WidgetFacts.grouped($0 * 100) }), WidgetFacts.Name.goal: "8,000",
            WidgetFacts.Name.minutes: widest((3...9).map { String($0 * 5) }),
        ]
        let session: [String: String] = numbers.merging([WidgetFacts.Name.clock: minute]) { _, new in new }
        func text(_ entry: CopyEntry) -> String {
            entry.copy.text(language, entry.key.hasPrefix("widget.focus.") ? session : numbers)
        }
        let after: Set<String> = ["widget.number.night", "widget.number.recovery.low", "widget.number.recovery.veryLow", "widget.number.steps"]
        // The pair of hours stands at rest too, on the second morning of one age.
        let rest: [CopyEntry] = WidgetFacts.lineCatalog.filter { !after.contains($0.key) || $0.key == "widget.number.night" }
        return (rest.map(text), WidgetFacts.lineCatalog.filter { after.contains($0.key) }.map(text))
    }

    /// Home's own sentence stands there too: the longest there is in English (`ActionConstants+Copy.swift`), and in Chinese as long as one
    /// may be.
    private static func daySentence(_ language: CopyLanguage) -> String {
        language == .en ? "Get outside for a brisk walk or run" : String(repeating: "字", count: SceneConstants.Scene.Subtitle.maxSmall(language))
    }

    @Test("With the widest numbers an English line stands at 12 pt or more of the small widget's 14, three of four at all 14; on a medium one all are at their full 16")
    func atTheDefaultTextSize() throws {
        let face = try FontWidths(named: "AlegreyaSans-Medium")
        for language in CopyLanguage.allCases {
            let (rest, numbers) = Self.lines(language, face)
            for line in rest + numbers {
                let small: Double = Self.shown(line, canvas: .systemSmall, size: CGSize(width: 170, height: 170), scale: 1, face: face)
                // "Medium energy until 10:00 AM" is the longest. Chinese sets the pair of hours smaller still: its units are words.
                #expect(small >= (language == .en ? 12 : 11), "\(line): \(small) pt")
                let medium: Double = Self.shown(line, canvas: .systemMedium, size: CGSize(width: 364, height: 170), scale: 1, face: face)
                #expect(medium == 16, "\(line): \(medium) pt")
            }
        }
        // English is written to that room; many a Chinese line is eleven characters, one more than it holds.
        let (rest, numbers) = Self.lines(.en, face)
        let lines: [String] = rest + numbers
        let widths: [Double] = lines.map { (line: String) -> Double in face.width(of: line, size: 14) }
        let full: Int = widths.filter { (width: Double) -> Bool in width <= 150 }.count
        #expect(full * 4 >= lines.count * 3, "\(full) of \(lines.count) lines need no smaller size")
    }

    @Test("No line is cut on any iPhone's widget at any text size: it never has to be set smaller than the line allows")
    func neverCut() throws {
        let face = try FontWidths(named: "AlegreyaSans-Medium")
        let least = Double(SceneLineBand.smallestScale)
        for language in CopyLanguage.allCases {
            let (rest, numbers) = Self.lines(language, face)
            for (canvas, size) in Self.sizes {
                let band = try #require(SceneLineBand(canvas: canvas, size: size))
                for scale in [1.0, 1.35, 3] {
                    let asked = Double(band.wordsSize(scale: scale))
                    for line in rest + numbers + [Self.daySentence(language)] {
                        let shown: Double = Self.shown(line, canvas: canvas, size: size, scale: scale, face: face)
                        #expect(shown >= asked * least, "\(line) on \(canvas) \(size) at \(scale): \(shown) of \(asked) pt")
                    }
                }
            }
        }
    }

    @Test("\"Tap for more\" fits the room kept for it, and beside the medium widget's line there is room for both")
    func theHint() throws {
        let regular = try FontWidths(named: "AlegreyaSans-Regular")
        let medium = try FontWidths(named: "AlegreyaSans-Medium")
        for language in CopyLanguage.allCases {
            let hint: String = WidgetFacts.tapHint.text(language)
            for (canvas, size) in Self.sizes {
                let band = try #require(SceneLineBand(canvas: canvas, size: size))
                let largest = Double(band.hintSize(scale: 3))
                #expect(regular.width(of: hint, size: largest) <= Double(SceneLineBand.hintWidth), "\(hint) on \(canvas) \(size)")
                guard canvas == .systemMedium else { continue }
                for scale in [1.0, 1.35, 3] {
                    let second: Double = regular.width(of: hint, size: Double(band.hintSize(scale: scale)))
                    let room: Double = Self.room(canvas, size) - second - Double(SceneLinePlaces.hintGap)
                    let asked = Double(band.wordsSize(scale: scale))
                    // The hint stands beside a line at rest only.
                    for line in Self.lines(language, medium).rest + [Self.daySentence(language)] {
                        let scaled: Double = min(1, room / medium.width(of: line, size: asked))
                        #expect(scaled >= Double(SceneLineBand.smallestScale), "\(line) beside \(hint) on \(size) at \(scale): \(scaled)")
                    }
                }
            }
        }
    }

    // MARK: - After a touch

    /// `SceneLinePlaces` keeps rooms as wide as the longest word in either language, so the places need not know the words. The line that
    /// shares its band with a word has a little less than its longest text asks for, so that the word stays by the sky's piece.
    @Test("The rooms by the sky's piece and in the hill are as wide as their longest text; beside a word in its band a line keeps 0.94 of its size")
    func theLongestWords() throws {
        let face = try FontWidths(named: "AlegreyaSans-Medium")
        for language in CopyLanguage.allCases {
            for entry in WidgetFacts.energyCatalog {
                let text: String = entry.copy.text(language)
                #expect(face.width(of: text, size: 1) <= Double(SceneLineBand.longestEnergyWord), "\(text)")
            }
            for entry in WidgetFacts.recoveryCatalog {
                let text: String = entry.copy.text(language, [WidgetFacts.Name.nights: String(WidgetFacts.hillNights)])
                #expect(face.width(of: text, size: 1) <= Double(SceneLineBand.longestRecoveryWord), "\(text)")
            }
        }
        let answerRoom = Double(SceneLineBand.answerRoom)
        for line in Self.lines(.en, face).numbers {
            #expect(face.width(of: line, size: 1) * 0.94 <= answerRoom, "\(line)")
        }
        #expect(face.width(of: "Slept 5h 50m, usually 7h 36m", size: 1) <= answerRoom)
        // None of the three is wider than its longest text needs.
        #expect(face.width(of: "Medium energy", size: 1) > Double(SceneLineBand.longestEnergyWord) - 0.2)
        #expect(face.width(of: "7-night recovery: very low", size: 1) > Double(SceneLineBand.longestRecoveryWord) - 0.3)
        #expect(face.width(of: "5,800 steps a day, goal 8,000", size: 1) > answerRoom - 0.3)
    }

    /// Every picture's own rooms: what a person reads after a touch, on every widget, slope and sky, at every place on the road, walking
    /// or in a run.
    @Test("After a touch no text has to be set smaller than its line allows: each of the three fits the room of its picture")
    func afterATouch() throws {
        let face = try FontWidths(named: "AlegreyaSans-Medium")
        let least = Double(SceneLineBand.smallestScale)
        var narrow: [String] = []
        for language in CopyLanguage.allCases {
            let numbers: [String] = Self.lines(language, face).numbers
            for (canvas, size) in Self.sizes {
                let band = try #require(SceneLineBand(canvas: canvas, size: size))
                for slope in SlopeTier.allCases {
                    for index in 0...41 {
                        for weather in Weather.allCases {
                            let step: Int = index / 2
                            let posture: Posture = index % 2 == 0 ? .walking : .running
                            let picture: SceneParameters = Self.picture(slope: slope, position: Double(step) / 20, weather: weather, posture: posture)
                            let places = try #require(SceneLinePlaces(parameters: picture, canvas: canvas, size: size))
                            let answer: WidgetFacts.Words = try #require(WidgetFacts.saying(
                                picture, isMorning: false, energyUntil: nil, at: Fixture.at(hour: 12), calendar: Fixture.calendar, language: language
                            ).answer)
                            let texts: [(String, CGFloat, CGFloat)] = numbers.map { ($0, places.answer.width, band.wordsSize(scale: 1)) } + [
                                (answer.energy ?? "", places.energy?.room.width ?? 0, band.wordSize(scale: 1, roomHeight: places.energy?.room.height ?? 0)),
                                (answer.recovery ?? "", places.recovery.room.width, band.wordSize(scale: 1, roomHeight: places.recovery.room.height)),
                            ]
                            for (text, room, asked) in texts {
                                let scaled: Double = Double(room) / max(face.width(of: text, size: Double(asked)), 1)
                                if scaled < least || text.isEmpty {
                                    narrow.append("\(text) on \(canvas) \(size) \(slope) \(step) \(weather) \(posture): \(scaled)")
                                }
                            }
                        }
                    }
                }
            }
        }
        #expect(narrow.isEmpty, "\(narrow.count), the first: \(narrow.prefix(3))")
    }

    private static func picture(slope: SlopeTier, position: Double, weather: Weather, posture: Posture) -> SceneParameters {
        SceneParameters(
            slopeTier: slope, position: position, projectedPosition: nil, weather: weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: posture, keyframePhase: 0, sketch: [], figureOpacity: 1,
            subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    /// The narrowest the line's room gets on a widget (pt): on the steepest road, whose grass ends the medium one's before the edge.
    private static func room(_ canvas: SceneCanvas, _ size: CGSize) -> Double {
        let steepest: SceneParameters = picture(slope: .recover, position: 0, weather: .clear, posture: .walking)
        return Double(SceneLinePlaces(parameters: steepest, canvas: canvas, size: size)?.words.width ?? 0)
    }

    /// The size `line` is drawn at (pt): the one asked for, or the smaller one that fits the room.
    private static func shown(_ line: String, canvas: SceneCanvas, size: CGSize, scale: CGFloat, face: FontWidths) -> Double {
        guard let band = SceneLineBand(canvas: canvas, size: size) else { return 0 }
        let asked = Double(band.wordsSize(scale: scale))
        let room: Double = Self.room(canvas, size)
        let width: Double = face.width(of: line, size: asked)
        return width <= room ? asked : asked * room / width
    }

    /// The Home Screen widgets' sizes on every iPhone Longroad runs on (`SceneLineBandTests.sizes`).
    private static let sizes: [(canvas: SceneCanvas, size: CGSize)] = {
        let small: [CGFloat] = [170, 169, 159, 158, 155, 148, 141]
        let medium: [(CGFloat, CGFloat)] = [(364, 170), (360, 169), (348, 157), (338, 158), (329, 155), (321, 148), (292, 141)]
        return small.map { (.systemSmall, CGSize(width: $0, height: $0)) }
            + medium.map { (.systemMedium, CGSize(width: $0.0, height: $0.1)) }
    }()
}

/// How wide a face of the app sets a text, from its file: each character's advance (`cmap`, `hmtx`), a Chinese character as wide as
/// it is high (the system's face draws those). Without kerning and with the face's default digits, which is within one part in a
/// hundred of the text as drawn (measured on the longest lines with a shaping engine: 167.9 against 167.9, 149.1 against 147.7).
private struct FontWidths {
    private let font: Data
    private let unitsPerEm: Double
    /// The character map's table of sixteen-bit characters (format 4), where it starts in the file.
    private let map: Int
    private let metrics: Int
    private let metricCount: Int

    struct Unreadable: Error {}

    init(named name: String) throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("Shared/Fonts/\(name).ttf"))
        font = data
        var tables: [String: Int] = [:]
        for index in 0..<Self.short(data, 4) {
            let record: Int = 12 + 16 * index
            tables[String(decoding: data[record..<(record + 4)], as: UTF8.self)] = Self.long(data, record + 8)
        }
        guard let head = tables["head"], let hhea = tables["hhea"], let hmtx = tables["hmtx"], let cmap = tables["cmap"] else {
            throw Unreadable()
        }
        unitsPerEm = Double(Self.short(data, head + 18))
        metrics = hmtx
        metricCount = Self.short(data, hhea + 34)
        let maps: [Int] = (0..<Self.short(data, cmap + 2)).map { cmap + Self.long(data, cmap + 4 + 8 * $0 + 4) }
        guard let found = maps.first(where: { Self.short(data, $0) == 4 }), unitsPerEm > 0, metricCount > 0 else { throw Unreadable() }
        map = found
    }

    func width(of text: String, size: Double) -> Double {
        text.unicodeScalars.reduce(0) { $0 + advance(of: $1) } * size
    }

    /// The advance of `scalar` as a share of the size.
    private func advance(of scalar: Unicode.Scalar) -> Double {
        guard scalar.value < 0x2E80 else { return 1 }
        let glyph: Int = self.glyph(of: Int(scalar.value))
        return Double(Self.short(font, metrics + 4 * min(glyph, metricCount - 1))) / unitsPerEm
    }

    private func glyph(of character: Int) -> Int {
        let segments: Int = Self.short(font, map + 6) / 2
        let ends: Int = map + 14
        let starts: Int = ends + 2 * segments + 2
        let deltas: Int = starts + 2 * segments
        let offsets: Int = deltas + 2 * segments
        for segment in 0..<segments where character <= Self.short(font, ends + 2 * segment) {
            let start: Int = Self.short(font, starts + 2 * segment)
            guard character >= start else { return 0 }
            let delta: Int = Self.short(font, deltas + 2 * segment)
            let offset: Int = Self.short(font, offsets + 2 * segment)
            guard offset > 0 else { return (character + delta) & 0xFFFF }
            let glyph: Int = Self.short(font, offsets + 2 * segment + offset + 2 * (character - start))
            return glyph == 0 ? 0 : (glyph + delta) & 0xFFFF
        }
        return 0
    }

    private static func short(_ data: Data, _ at: Int) -> Int {
        Int(data[at]) << 8 | Int(data[at + 1])
    }

    private static func long(_ data: Data, _ at: Int) -> Int {
        short(data, at) << 16 | short(data, at + 2)
    }
}
