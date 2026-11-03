import Foundation

/// A small JSON reader for clip files that keeps what `JSONDecoder` drops: the order of an object's keys. The clip format
/// gives it meaning in one place (FORMAT.md, "IK targets": hands are solved in the order the clip lists them), so the reader
/// records the key order of every object one level below the top (`ik`, `swaps`, `bones`, …). Strict RFC 8259 JSON;
/// numbers become `Double` (correctly rounded, as `JSON.parse` and `JSONDecoder` read them).
struct ClipJSON {
    /// The parsed tree.
    let tree: FigureClip.Value
    /// The key order of each top-level member that is an object, by that member's key.
    let listing: [String: [String]]

    struct SyntaxError: Error, CustomStringConvertible {
        let offset: Int
        let reason: String

        var description: String { "JSON: \(reason) at byte \(offset)" }
    }

    init(_ data: Data) throws {
        var parser = Parser(bytes: [UInt8](data))
        parser.skipSpace()
        var listing: [String: [String]] = [:]
        tree = try parser.value(depth: 0, listing: &listing)
        parser.skipSpace()
        guard parser.at == parser.bytes.count else { throw SyntaxError(offset: parser.at, reason: "text after the value") }
        self.listing = listing
    }

    private struct Parser {
        let bytes: [UInt8]
        var at = 0

        mutating func skipSpace() {
            while at < bytes.count, [0x20, 0x09, 0x0A, 0x0D].contains(bytes[at]) { at += 1 }
        }

        func fail(_ reason: String) -> SyntaxError { SyntaxError(offset: at, reason: reason) }

        mutating func expect(_ byte: UInt8) throws {
            guard at < bytes.count, bytes[at] == byte else { throw fail("expected \"\(Character(Unicode.Scalar(byte)))\"") }
            at += 1
        }

        /// A value; at depth 1 an object's keys are recorded under `key` in `listing`.
        mutating func value(depth: Int, listing: inout [String: [String]], key: String? = nil) throws -> FigureClip.Value {
            guard at < bytes.count else { throw fail("unexpected end") }
            switch bytes[at] {
            case UInt8(ascii: "{"):
                at += 1
                var object: [String: FigureClip.Value] = [:]
                var order: [String] = []
                skipSpace()
                if at < bytes.count, bytes[at] == UInt8(ascii: "}") {
                    at += 1
                } else {
                    while true {
                        skipSpace()
                        let name = try string()
                        skipSpace()
                        try expect(UInt8(ascii: ":"))
                        skipSpace()
                        let member = try value(depth: depth + 1, listing: &listing, key: name)
                        if object.updateValue(member, forKey: name) == nil { order.append(name) }
                        skipSpace()
                        guard at < bytes.count else { throw fail("unexpected end in an object") }
                        if bytes[at] == UInt8(ascii: ",") { at += 1; continue }
                        try expect(UInt8(ascii: "}"))
                        break
                    }
                }
                if depth == 1, let key { listing[key] = order }
                return .object(object)
            case UInt8(ascii: "["):
                at += 1
                var items: [FigureClip.Value] = []
                skipSpace()
                if at < bytes.count, bytes[at] == UInt8(ascii: "]") {
                    at += 1
                } else {
                    while true {
                        skipSpace()
                        items.append(try value(depth: depth + 1, listing: &listing))
                        skipSpace()
                        guard at < bytes.count else { throw fail("unexpected end in a list") }
                        if bytes[at] == UInt8(ascii: ",") { at += 1; continue }
                        try expect(UInt8(ascii: "]"))
                        break
                    }
                }
                return .array(items)
            case UInt8(ascii: "\""):
                return .string(try string())
            case UInt8(ascii: "t"):
                try literal("true")
                return .bool(true)
            case UInt8(ascii: "f"):
                try literal("false")
                return .bool(false)
            case UInt8(ascii: "n"):
                try literal("null")
                return .null
            default:
                return .number(try number())
            }
        }

        mutating func literal(_ word: String) throws {
            for byte in word.utf8 { try expect(byte) }
        }

        mutating func number() throws -> Double {
            let start = at
            func digits() { while at < bytes.count, (0x30...0x39).contains(bytes[at]) { at += 1 } }
            if at < bytes.count, bytes[at] == UInt8(ascii: "-") { at += 1 }
            guard at < bytes.count, (0x30...0x39).contains(bytes[at]) else { throw fail("not a value") }
            if bytes[at] == 0x30 { at += 1 } else { digits() }
            if at < bytes.count, bytes[at] == UInt8(ascii: ".") {
                at += 1
                guard at < bytes.count, (0x30...0x39).contains(bytes[at]) else { throw fail("a digit after the point") }
                digits()
            }
            if at < bytes.count, bytes[at] == UInt8(ascii: "e") || bytes[at] == UInt8(ascii: "E") {
                at += 1
                if at < bytes.count, bytes[at] == UInt8(ascii: "+") || bytes[at] == UInt8(ascii: "-") { at += 1 }
                guard at < bytes.count, (0x30...0x39).contains(bytes[at]) else { throw fail("a digit in the exponent") }
                digits()
            }
            guard let n = Double(String(decoding: bytes[start..<at], as: UTF8.self)), n.isFinite else { throw fail("a number out of range") }
            return n
        }

        mutating func string() throws -> String {
            try expect(UInt8(ascii: "\""))
            var out: [UInt8] = []
            while true {
                guard at < bytes.count else { throw fail("unexpected end in a string") }
                let byte = bytes[at]
                at += 1
                switch byte {
                case UInt8(ascii: "\""):
                    return String(decoding: out, as: UTF8.self)
                case UInt8(ascii: "\\"):
                    guard at < bytes.count else { throw fail("unexpected end in a string") }
                    let escape = bytes[at]
                    at += 1
                    switch escape {
                    case UInt8(ascii: "\""), UInt8(ascii: "\\"), UInt8(ascii: "/"): out.append(escape)
                    case UInt8(ascii: "b"): out.append(0x08)
                    case UInt8(ascii: "f"): out.append(0x0C)
                    case UInt8(ascii: "n"): out.append(0x0A)
                    case UInt8(ascii: "r"): out.append(0x0D)
                    case UInt8(ascii: "t"): out.append(0x09)
                    case UInt8(ascii: "u"):
                        var scalar = try hex4()
                        if (0xD800...0xDBFF).contains(scalar) {
                            try expect(UInt8(ascii: "\\"))
                            try expect(UInt8(ascii: "u"))
                            let low = try hex4()
                            guard (0xDC00...0xDFFF).contains(low) else { throw fail("a lone surrogate") }
                            scalar = 0x10000 + ((scalar - 0xD800) << 10) + (low - 0xDC00)
                        }
                        guard let u = Unicode.Scalar(scalar) else { throw fail("a lone surrogate") }
                        out.append(contentsOf: Array(String(Character(u)).utf8))
                    default:
                        throw fail("an unknown escape")
                    }
                default:
                    guard byte >= 0x20 else { throw fail("a control character in a string") }
                    out.append(byte)
                }
            }
        }

        mutating func hex4() throws -> UInt32 {
            guard at + 4 <= bytes.count, let v = UInt32(String(decoding: bytes[at..<at + 4], as: UTF8.self), radix: 16) else {
                throw fail("four hex digits after \\u")
            }
            at += 4
            return v
        }
    }
}
