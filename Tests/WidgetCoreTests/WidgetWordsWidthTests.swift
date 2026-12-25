import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import SceneRendering
@testable import WidgetCore

/// The widget's words and the room they have (25 December 2026, D-UI-25): one line from edge to edge of the picture
/// (`SceneLineBand`), which is set smaller where it is too long and never cut. Widths are read from the app's own font file, so this
/// runs off the Mac, where nothing draws text.
@Suite("The Home Screen widget's words fit their line")
struct WidgetWordsWidthTests {

    /// Every line with the widest numbers it can carry, in one language.
    private static func lines(_ language: CopyLanguage, _ face: FontWidths) -> (rest: [String], answers: [String]) {
        func widest(_ values: [String]) -> String {
            values.max { face.width(of: $0, size: 14) < face.width(of: $1, size: 14) } ?? ""
        }
        // A quarter hour of the day for an end, a bedtime to its five minutes, a walk of 15 to 45 minutes.
        let quarter: String = widest((0..<96).map { ClockText.text(minuteOfDay: $0 * 15, language: language) })
        let bedtime: String = widest((0..<288).map { ClockText.text(minuteOfDay: $0 * 5, language: language) })
        let walk: String = widest((3...9).map { String($0 * 5) })
        let rest: [String] = WidgetFacts.restCatalog.compactMap { entry in
            guard entry.copy != WidgetFacts.why, entry.copy != WidgetFacts.tapHint else { return nil }
            let clock: String = entry.copy == WidgetFacts.Rest.lowBedtime ? bedtime : quarter
            return entry.copy.text(language, [WidgetFacts.Rest.minutes: walk, WidgetFacts.Rest.clock: clock])
        }
        return (rest, WidgetFacts.answerCatalog.map { $0.copy.text(language) })
    }

    /// The day's own sentence stands there too, where it is about the system or there is no sky: as long as one may be.
    private static func daySentence(_ language: CopyLanguage) -> String {
        String(repeating: language == .en ? "n" : "字", count: SceneConstants.Scene.Subtitle.maxSmall(language))
    }

    @Test("On the largest small widget every line stands at 12 pt or more, most at their full 14; on a medium one at its full 16")
    func atTheDefaultTextSize() throws {
        let face = try FontWidths(named: "AlegreyaSans-Medium")
        for language in CopyLanguage.allCases {
            let (rest, answers) = Self.lines(language, face)
            for line in rest + answers {
                let small: Double = Self.shown(line, canvas: .systemSmall, size: CGSize(width: 170, height: 170), scale: 1, face: face)
                #expect(small >= 12, "\(line): \(small) pt")
                let medium: Double = Self.shown(line, canvas: .systemMedium, size: CGSize(width: 364, height: 170), scale: 1, face: face)
                #expect(medium == 16, "\(line): \(medium) pt")
            }
            let full: Int = (rest + answers).filter { face.width(of: $0, size: 14) <= 150 }.count
            #expect(full * 10 >= (rest + answers).count * 8, "\(language): \(full) of \((rest + answers).count) lines need no smaller size")
        }
    }

    @Test("No line is cut on any iPhone's widget at any text size: it never has to be set smaller than the line allows")
    func neverCut() throws {
        let face = try FontWidths(named: "AlegreyaSans-Medium")
        let least = Double(SceneLineBand.smallestScale)
        for language in CopyLanguage.allCases {
            let (rest, answers) = Self.lines(language, face)
            for (canvas, size) in Self.sizes {
                let band = try #require(SceneLineBand(canvas: canvas, size: size))
                for scale in [1.0, 1.35, 3] {
                    let asked = Double(band.wordsSize(scale: scale))
                    for line in rest + answers + [Self.daySentence(language)] {
                        let shown: Double = Self.shown(line, canvas: canvas, size: size, scale: scale, face: face)
                        #expect(shown >= asked * least, "\(line) on \(canvas) \(size) at \(scale): \(shown) of \(asked) pt")
                    }
                }
            }
        }
    }

    @Test("\"Tap for why\" fits the room kept for it, and beside the medium widget's line there is room for both")
    func theHint() throws {
        let regular = try FontWidths(named: "AlegreyaSans-Regular")
        let medium = try FontWidths(named: "AlegreyaSans-Medium")
        for language in CopyLanguage.allCases {
            let hint: String = WidgetFacts.tapHint.text(language)
            let largest = Double(SceneLineBand.hintSize(scale: 3))
            #expect(regular.width(of: hint, size: largest) <= Double(SceneLineBand.hintWidth), "\(hint)")
            for (canvas, size) in Self.sizes where canvas == .systemMedium {
                let band = try #require(SceneLineBand(canvas: canvas, size: size))
                for scale in [1.0, 1.35, 3] {
                    let second: Double = regular.width(of: hint, size: Double(SceneLineBand.hintSize(scale: scale)))
                    let room: Double = Double(size.width - 2 * band.inset) - second - Self.gap
                    let asked = Double(band.wordsSize(scale: scale))
                    // The hint stands beside the day's line only.
                    for line in Self.lines(language, medium).rest {
                        let scaled: Double = min(1, room / medium.width(of: line, size: asked))
                        #expect(scaled >= Double(SceneLineBand.smallestScale), "\(line) beside \(hint) on \(size) at \(scale): \(scaled)")
                    }
                }
            }
        }
    }

    /// The room between the medium widget's line and the hint at its end (pt).
    private static let gap = 8.0

    /// The size `line` is drawn at (pt): the one asked for, or the smaller one that fits the room.
    private static func shown(_ line: String, canvas: SceneCanvas, size: CGSize, scale: CGFloat, face: FontWidths) -> Double {
        guard let band = SceneLineBand(canvas: canvas, size: size) else { return 0 }
        let asked = Double(band.wordsSize(scale: scale))
        let room = Double(size.width - 2 * band.inset)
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
