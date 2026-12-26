import Foundation

/// How wide words are in one of the app's own faces, read from the font file itself (the advance of each glyph, `cmap` and `hmtx`),
/// so that a test of a line with little room measures what the phone draws, on any platform (D-UI-29, 25 December 2026: the line
/// under the scene Home's grabber). Kerning is left out: Alegreya Sans mostly pulls letters together, so the sum errs on the wide side
/// by about a point.
///
/// A character the face does not have is taken as one em wide, as the system's Chinese face draws every character.
public struct FaceWidths {
    private let data: [UInt8]
    private let unitsPerEm: Double
    private let longMetrics: Int
    private let metrics: Int
    /// The `cmap` subtable of format 4 (the basic plane).
    private let characters: Int

    /// `file`: a TrueType file of the repository; nil where a table is missing.
    public init?(contentsOf file: URL) {
        guard let contents = try? Data(contentsOf: file) else { return nil }
        let bytes = [UInt8](contents)
        func u16(_ offset: Int) -> Int { Int(bytes[offset]) << 8 | Int(bytes[offset + 1]) }
        func u32(_ offset: Int) -> Int { u16(offset) << 16 | u16(offset + 2) }
        var tables: [String: Int] = [:]
        for index in 0..<u16(4) {
            let record = 12 + 16 * index
            tables[String(decoding: bytes[record..<record + 4], as: UTF8.self)] = u32(record + 8)
        }
        guard let head = tables["head"], let hhea = tables["hhea"], let hmtx = tables["hmtx"], let cmap = tables["cmap"] else { return nil }
        let subtables: [Int] = (0..<u16(cmap + 2)).map { cmap + u32(cmap + 4 + 8 * $0 + 4) }
        guard let basic = subtables.first(where: { u16($0) == 4 }) else { return nil }
        data = bytes
        unitsPerEm = Double(u16(head + 18))
        longMetrics = u16(hhea + 34)
        metrics = hmtx
        characters = basic
    }

    /// The width of `text` on one line at `size` points.
    public func width(of text: String, size: Double) -> Double {
        text.unicodeScalars.reduce(0) { $0 + advance(of: $1) } * size
    }

    /// One scalar's advance, in ems.
    private func advance(of scalar: Unicode.Scalar) -> Double {
        guard let glyph = glyph(of: scalar) else { return 1 }
        return Double(u16(metrics + 4 * min(glyph, longMetrics - 1))) / unitsPerEm
    }

    private func glyph(of scalar: Unicode.Scalar) -> Int? {
        guard scalar.value < 0xFFFF else { return nil }
        let code = Int(scalar.value)
        let segments: Int = u16(characters + 6) / 2
        let ends = characters + 14
        let starts = ends + 2 * segments + 2
        let deltas = starts + 2 * segments
        let offsets = deltas + 2 * segments
        guard let segment = (0..<segments).first(where: { u16(ends + 2 * $0) >= code }), u16(starts + 2 * segment) <= code else { return nil }
        let offset: Int = u16(offsets + 2 * segment)
        let delta: Int = u16(deltas + 2 * segment)
        guard offset != 0 else { return found((code + delta) & 0xFFFF) }
        let glyph: Int = u16(offsets + 2 * segment + offset + 2 * (code - u16(starts + 2 * segment)))
        return glyph == 0 ? nil : found((glyph + delta) & 0xFFFF)
    }

    private func found(_ glyph: Int) -> Int? { glyph == 0 ? nil : glyph }

    private func u16(_ offset: Int) -> Int { Int(data[offset]) << 8 | Int(data[offset + 1]) }
}
