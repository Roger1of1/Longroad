import Foundation

/// A JSON value, parsed strictly by RFC 8259 (TS-5, the export schema tests).
///
/// The schema tests read the bytes the production encoders write, so the parser keeps what Foundation's `JSONSerialization`
/// loses or blurs: an object's member order and its duplicate names (rejected, RFC 8259 §4 leaves them undefined), a number's
/// text (so an integer keeps its precision above 2⁵³ and `1` can be told from `1.0`), and the difference between `true` and
/// the number 1 (which `NSNumber` bridging on Linux confuses). Foundation only, so it runs on Linux and on the Mac.
public indirect enum JSONValue: Sendable, Equatable {
    case null
    case bool(Bool)
    case number(JSONNumber)
    case string(String)
    case array([JSONValue])
    case object(JSONObject)

    /// Parses one JSON text (`JSONParser.parse`).
    public init(parsing data: Data) throws {
        self = try JSONParser.parse(data)
    }

    /// The JSON Schema type name of this value ("integer" for a number with no fractional part).
    public var typeName: String {
        switch self {
        case .null: "null"
        case .bool: "boolean"
        case .number(let number): number.isIntegral ? "integer" : "number"
        case .string: "string"
        case .array: "array"
        case .object: "object"
        }
    }

    public var stringValue: String? {
        if case .string(let text) = self { return text }
        return nil
    }

    public var objectValue: JSONObject? {
        if case .object(let object) = self { return object }
        return nil
    }

    public var arrayValue: [JSONValue]? {
        if case .array(let items) = self { return items }
        return nil
    }

    public var numberValue: JSONNumber? {
        if case .number(let number) = self { return number }
        return nil
    }

    /// Equality as JSON Schema defines it for `enum` and `const` (draft 2020-12, core §4.2.2): numbers by mathematical value,
    /// objects by their members regardless of order, arrays item by item, strings by code points.
    public func isSchemaEqual(to other: JSONValue) -> Bool {
        switch (self, other) {
        case (.null, .null): return true
        case (.bool(let lhs), .bool(let rhs)): return lhs == rhs
        case (.number(let lhs), .number(let rhs)): return lhs.isEqualInValue(to: rhs)
        case (.string(let lhs), .string(let rhs)): return Array(lhs.unicodeScalars) == Array(rhs.unicodeScalars)
        case (.array(let lhs), .array(let rhs)):
            return lhs.count == rhs.count && zip(lhs, rhs).allSatisfy { $0.isSchemaEqual(to: $1) }
        case (.object(let lhs), .object(let rhs)):
            guard lhs.members.count == rhs.members.count else { return false }
            return lhs.members.allSatisfy { member in rhs[member.key].map { member.value.isSchemaEqual(to: $0) } ?? false }
        default:
            return false
        }
    }

    /// A short rendering for failure messages (compact, members in their order, long strings cut).
    public var brief: String {
        switch self {
        case .null: return "null"
        case .bool(let value): return value ? "true" : "false"
        case .number(let number): return number.text
        case .string(let text): return text.count > 40 ? "\"\(text.prefix(40))…\"" : "\"\(text)\""
        case .array(let items): return "[" + items.prefix(4).map(\.brief).joined(separator: ",") + (items.count > 4 ? ",…]" : "]")
        case .object(let object):
            let shown = object.members.prefix(4).map { "\"\($0.key)\":\($0.value.brief)" }
            return "{" + shown.joined(separator: ",") + (object.members.count > 4 ? ",…}" : "}")
        }
    }
}

/// A JSON number: its text as written, and its value as a `Double`.
public struct JSONNumber: Sendable, Equatable {
    public let text: String
    public let value: Double

    public init(text: String, value: Double) {
        self.text = text
        self.value = value
    }

    /// An integer, as the encoders write one.
    public init(_ integer: Int) {
        self.init(text: String(integer), value: Double(integer))
    }

    /// Whether the number has no fractional part: plain integer text, or a fraction or exponent whose value is integral
    /// (JSON Schema's "integer", draft 2020-12 validation §6.1.1: 1.0 is an integer).
    public var isIntegral: Bool {
        if isPlainInteger { return true }
        return value.isFinite && value.rounded(.towardZero) == value
    }

    /// Text with neither a fraction nor an exponent.
    var isPlainInteger: Bool {
        !text.contains(".") && !text.contains("e") && !text.contains("E")
    }

    /// Mathematical equality. Two plain integers compare by their text (no precision is lost above 2⁵³); otherwise by value.
    public func isEqualInValue(to other: JSONNumber) -> Bool {
        if isPlainInteger && other.isPlainInteger {
            return Self.normalizedInteger(text) == Self.normalizedInteger(other.text)
        }
        return value == other.value
    }

    private static func normalizedInteger(_ text: String) -> String {
        text == "-0" ? "0" : text
    }
}

/// A JSON object with its members in their written order (names are unique: the parser rejects duplicates).
public struct JSONObject: Sendable, Equatable {
    public struct Member: Sendable, Equatable {
        public let key: String
        public let value: JSONValue

        public init(key: String, value: JSONValue) {
            self.key = key
            self.value = value
        }
    }

    public let members: [Member]

    public init(members: [Member]) {
        self.members = members
    }

    public subscript(key: String) -> JSONValue? {
        members.first { $0.key == key }?.value
    }

    public var keys: [String] {
        members.map(\.key)
    }
}

/// Why a text is not JSON. The offset counts bytes from the start of the text.
public struct JSONParseError: Error, Sendable, Equatable, CustomStringConvertible {
    public let offset: Int
    public let reason: String

    public init(offset: Int, reason: String) {
        self.offset = offset
        self.reason = reason
    }

    public var description: String {
        "not JSON at byte \(offset): \(reason)"
    }
}

/// A strict RFC 8259 parser: one value, optional whitespace around it, nothing else. Rejects a byte-order mark, invalid UTF-8,
/// control characters and invalid escapes in strings, lone surrogates, numbers outside the grammar (leading zeros, `+1`, `.5`,
/// `NaN`), duplicate member names, trailing commas and nesting deeper than `maximumDepth`.
public enum JSONParser {
    public static let maximumDepth = 256

    public static func parse(_ data: Data) throws -> JSONValue {
        var parser = Cursor(bytes: [UInt8](data))
        guard String(bytes: parser.bytes, encoding: .utf8) != nil else {
            throw JSONParseError(offset: 0, reason: "the text is not valid UTF-8")
        }
        if parser.bytes.starts(with: [0xEF, 0xBB, 0xBF]) {
            throw JSONParseError(offset: 0, reason: "a byte-order mark")
        }
        parser.skipWhitespace()
        let value = try parser.value(depth: 0)
        parser.skipWhitespace()
        guard parser.index == parser.bytes.count else {
            throw JSONParseError(offset: parser.index, reason: "data after the value")
        }
        return value
    }

    private struct Cursor {
        let bytes: [UInt8]
        var index = 0

        init(bytes: [UInt8]) {
            self.bytes = bytes
        }

        func fail(_ reason: String) -> JSONParseError {
            JSONParseError(offset: index, reason: reason)
        }

        var current: UInt8? {
            index < bytes.count ? bytes[index] : nil
        }

        mutating func skipWhitespace() {
            while let byte = current, byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D {
                index += 1
            }
        }

        mutating func expect(_ literal: String) throws {
            let expected = Array(literal.utf8)
            guard index + expected.count <= bytes.count, Array(bytes[index..<index + expected.count]) == expected else {
                throw fail("expected \(literal)")
            }
            index += expected.count
        }

        mutating func value(depth: Int) throws -> JSONValue {
            guard depth < JSONParser.maximumDepth else { throw fail("nesting deeper than \(JSONParser.maximumDepth)") }
            guard let byte = current else { throw fail("unexpected end of text") }
            switch byte {
            case UInt8(ascii: "{"): return try object(depth: depth)
            case UInt8(ascii: "["): return try array(depth: depth)
            case UInt8(ascii: "\""): return .string(try string())
            case UInt8(ascii: "t"):
                try expect("true")
                return .bool(true)
            case UInt8(ascii: "f"):
                try expect("false")
                return .bool(false)
            case UInt8(ascii: "n"):
                try expect("null")
                return .null
            case UInt8(ascii: "-"), UInt8(ascii: "0")...UInt8(ascii: "9"):
                return .number(try number())
            default:
                throw fail("unexpected character")
            }
        }

        mutating func object(depth: Int) throws -> JSONValue {
            index += 1
            var members: [JSONObject.Member] = []
            var seen: Set<String> = []
            skipWhitespace()
            if current == UInt8(ascii: "}") {
                index += 1
                return .object(JSONObject(members: []))
            }
            while true {
                skipWhitespace()
                guard current == UInt8(ascii: "\"") else { throw fail("expected a member name") }
                let nameOffset = index
                let key = try string()
                guard seen.insert(key).inserted else {
                    throw JSONParseError(offset: nameOffset, reason: "duplicate member name \"\(key)\"")
                }
                skipWhitespace()
                guard current == UInt8(ascii: ":") else { throw fail("expected ':'") }
                index += 1
                skipWhitespace()
                members.append(JSONObject.Member(key: key, value: try value(depth: depth + 1)))
                skipWhitespace()
                switch current {
                case UInt8(ascii: ","): index += 1
                case UInt8(ascii: "}"):
                    index += 1
                    return .object(JSONObject(members: members))
                default: throw fail("expected ',' or '}'")
                }
            }
        }

        mutating func array(depth: Int) throws -> JSONValue {
            index += 1
            var items: [JSONValue] = []
            skipWhitespace()
            if current == UInt8(ascii: "]") {
                index += 1
                return .array([])
            }
            while true {
                skipWhitespace()
                items.append(try value(depth: depth + 1))
                skipWhitespace()
                switch current {
                case UInt8(ascii: ","): index += 1
                case UInt8(ascii: "]"):
                    index += 1
                    return .array(items)
                default: throw fail("expected ',' or ']'")
                }
            }
        }

        mutating func string() throws -> String {
            index += 1
            var scalars = String.UnicodeScalarView()
            var run: [UInt8] = []
            func flush() {
                if !run.isEmpty {
                    scalars.append(contentsOf: String(decoding: run, as: UTF8.self).unicodeScalars)
                    run.removeAll()
                }
            }
            while true {
                guard let byte = current else { throw fail("unterminated string") }
                switch byte {
                case UInt8(ascii: "\""):
                    index += 1
                    flush()
                    return String(scalars)
                case UInt8(ascii: "\\"):
                    flush()
                    index += 1
                    scalars.append(try escape())
                case 0x00..<0x20:
                    throw fail("a control character in a string")
                default:
                    run.append(byte)
                    index += 1
                }
            }
        }

        mutating func escape() throws -> Unicode.Scalar {
            guard let byte = current else { throw fail("unterminated escape") }
            index += 1
            switch byte {
            case UInt8(ascii: "\""): return "\""
            case UInt8(ascii: "\\"): return "\\"
            case UInt8(ascii: "/"): return "/"
            case UInt8(ascii: "b"): return "\u{08}"
            case UInt8(ascii: "f"): return "\u{0C}"
            case UInt8(ascii: "n"): return "\n"
            case UInt8(ascii: "r"): return "\r"
            case UInt8(ascii: "t"): return "\t"
            case UInt8(ascii: "u"):
                let unit = try hexUnit()
                switch unit {
                case 0xD800...0xDBFF:
                    guard current == UInt8(ascii: "\\") else { throw fail("a lone high surrogate") }
                    index += 1
                    guard current == UInt8(ascii: "u") else { throw fail("a lone high surrogate") }
                    index += 1
                    let low = try hexUnit()
                    guard (0xDC00...0xDFFF).contains(low) else { throw fail("a high surrogate without its low half") }
                    let code = 0x10000 + ((UInt32(unit) - 0xD800) << 10) + (UInt32(low) - 0xDC00)
                    guard let scalar = Unicode.Scalar(code) else { throw fail("an invalid surrogate pair") }
                    return scalar
                case 0xDC00...0xDFFF:
                    throw fail("a lone low surrogate")
                default:
                    guard let scalar = Unicode.Scalar(UInt32(unit)) else { throw fail("an invalid \\u escape") }
                    return scalar
                }
            default:
                throw fail("an invalid escape")
            }
        }

        /// Four hex digits (`UInt16(_:radix:)` alone would also take a sign).
        mutating func hexUnit() throws -> UInt16 {
            guard index + 4 <= bytes.count else { throw fail("expected four hex digits") }
            var unit: UInt16 = 0
            for byte in bytes[index..<index + 4] {
                let digit: UInt8
                switch byte {
                case UInt8(ascii: "0")...UInt8(ascii: "9"): digit = byte - UInt8(ascii: "0")
                case UInt8(ascii: "a")...UInt8(ascii: "f"): digit = byte - UInt8(ascii: "a") + 10
                case UInt8(ascii: "A")...UInt8(ascii: "F"): digit = byte - UInt8(ascii: "A") + 10
                default: throw fail("expected four hex digits")
                }
                unit = unit << 4 | UInt16(digit)
            }
            index += 4
            return unit
        }

        /// `-? (0 | [1-9][0-9]*) (. [0-9]+)? ([eE] [+-]? [0-9]+)?`
        mutating func number() throws -> JSONNumber {
            let start = index
            func isDigit(_ byte: UInt8?) -> Bool {
                byte.map { $0 >= UInt8(ascii: "0") && $0 <= UInt8(ascii: "9") } ?? false
            }
            if current == UInt8(ascii: "-") { index += 1 }
            guard isDigit(current) else { throw fail("a number without digits") }
            if current == UInt8(ascii: "0") {
                index += 1
                if isDigit(current) { throw fail("a number with a leading zero") }
            } else {
                while isDigit(current) { index += 1 }
            }
            if current == UInt8(ascii: ".") {
                index += 1
                guard isDigit(current) else { throw fail("a fraction without digits") }
                while isDigit(current) { index += 1 }
            }
            if current == UInt8(ascii: "e") || current == UInt8(ascii: "E") {
                index += 1
                if current == UInt8(ascii: "+") || current == UInt8(ascii: "-") { index += 1 }
                guard isDigit(current) else { throw fail("an exponent without digits") }
                while isDigit(current) { index += 1 }
            }
            let text = String(decoding: bytes[start..<index], as: UTF8.self)
            guard let value = Double(text) else { throw JSONParseError(offset: start, reason: "an unreadable number") }
            return JSONNumber(text: text, value: value)
        }
    }
}
