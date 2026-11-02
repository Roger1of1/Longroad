import Foundation
import Testing
import TestSupport

/// The strict JSON parser and the JSON Schema subset validator in TestSupport (TS-5). The export schema tests are only as good
/// as these two, so each keyword is tested for what it accepts and what it rejects, and the document check for refusing what it
/// does not implement. Runs on Linux and on the Mac.
@Suite("Export schemas: the JSON parser and the schema validator")
struct JSONSchemaValidatorTests {

    private static func parse(_ text: String) throws -> JSONValue {
        try JSONValue(parsing: Data(text.utf8))
    }

    private static func document(_ schemaBody: String, definitions: String = "{}") throws -> JSONSchemaDocument {
        let text = """
            {"$schema": "https://json-schema.org/draft/2020-12/schema", "$id": "urn:longroad:test", "title": "t", "description": "d",
             "$defs": \(definitions), "type": "object", "additionalProperties": false, "required": ["value"],
             "properties": {"value": \(schemaBody)}}
            """
        return try JSONSchemaDocument(data: Data(text.utf8))
    }

    /// Whether `{"value": <instance>}` is valid against a document whose `value` member has `schemaBody`.
    private static func accepts(_ schemaBody: String, _ instance: String, definitions: String = "{}") throws -> Bool {
        try document(schemaBody, definitions: definitions).validate(parse(#"{"value": \#(instance)}"#)).isEmpty
    }

    // MARK: - Parser

    @Test("The parser reads RFC 8259 JSON and keeps member order, number text and escapes")
    func parserReadsJSON() throws {
        let value = try Self.parse(#" {"b": [1, -0.5, 2e3, 9007199254740993], "a": "xé😀\n\"", "c": null, "d": true} "#)
        let object = try #require(value.objectValue)
        #expect(object.keys == ["b", "a", "c", "d"])
        #expect(object["a"] == .string("xé😀\n\""))
        let items = object["b"]?.arrayValue?.compactMap(\.numberValue)
        let numbers = try #require(items)
        #expect(numbers.map(\.text) == ["1", "-0.5", "2e3", "9007199254740993"])
        #expect(numbers.map(\.isIntegral) == [true, false, true, true])
        // Above 2^53 two different integers stay different, though their doubles are equal.
        #expect(!numbers[3].isEqualInValue(to: JSONNumber(text: "9007199254740992", value: 9_007_199_254_740_992)))
        #expect(object["c"] == .null && object["d"] == .bool(true))
    }

    @Test("The parser rejects what RFC 8259 does not allow, and duplicate member names", arguments: [
        #"{"a": 1, "a": 2}"#, #"[1, 2,]"#, #"{"a": 1,}"#, "01", "+1", ".5", "1.", "1e", "NaN", "Infinity", "-", #""\x""#,
        #""\ud83d""#, #""\ude00""#, "\"a\u{01}b\"", "\"unterminated", "[1] 2", "", " ", "tru", "nul", "{'a': 1}", #"{"a" 1}"#,
        "\u{FEFF}{}",
    ])
    func parserRejects(_ text: String) {
        #expect(throws: JSONParseError.self) { try Self.parse(text) }
    }

    @Test("The parser rejects invalid UTF-8 and nesting deeper than its limit")
    func parserRejectsBytes() {
        #expect(throws: JSONParseError.self) { try JSONValue(parsing: Data([0x22, 0xFF, 0x22])) }
        let deep = String(repeating: "[", count: JSONParser.maximumDepth + 1) + String(repeating: "]", count: JSONParser.maximumDepth + 1)
        #expect(throws: JSONParseError.self) { try Self.parse(deep) }
    }

    @Test("Schema equality: numbers by value, objects regardless of member order")
    func schemaEquality() throws {
        #expect(try Self.parse("1").isSchemaEqual(to: Self.parse("1.0")))
        #expect(try Self.parse(#"{"a":1,"b":[true]}"#).isSchemaEqual(to: Self.parse(#"{"b":[true],"a":1}"#)))
        #expect(try !Self.parse(#"{"a":1}"#).isSchemaEqual(to: Self.parse(#"{"a":1,"b":2}"#)))
        #expect(try !Self.parse("[1,2]").isSchemaEqual(to: Self.parse("[2,1]")))
        #expect(try !Self.parse("true").isSchemaEqual(to: Self.parse("1")))
    }

    // MARK: - The document check

    @Test("A document with a keyword the validator does not implement is refused, so it can never go unchecked", arguments: [
        #"{"type": "string", "format": "date-time"}"#, #"{"oneOf": [{"type": "string"}]}"#, #"{"type": "object", "additionalProperties": false, "minProperties": 1}"#,
        #"{"type": "string", "maxLength": 3}"#, #"{"type": "number", "exclusiveMinimum": 0}"#, #"{"if": {"type": "string"}}"#,
        #"{"type": "array", "uniqueItems": true}"#, #"{"type": "object", "additionalProperties": false, "require": []}"#,
        #"{"type": "string", "contentMediaType": "application/json"}"#, #"{"type": "array", "contains": {}}"#,
    ])
    func unknownKeywordsAreRefused(_ schemaBody: String) {
        #expect(throws: JSONSchemaError.self) { try Self.document(schemaBody) }
    }

    @Test("Malformed documents are refused: unresolved $ref, required without a property, undecided objects, misplaced $defs, bad values", arguments: [
        ##"{"$ref": "#/$defs/missing"}"##,
        #"{"$ref": "other.json#/x"}"#,
        #"{"type": "object", "additionalProperties": false, "properties": {}, "required": ["a"]}"#,
        #"{"type": "object", "properties": {"a": {"description": "a"}}}"#,
        #"{"$defs": {}}"#,
        #"{"type": "text"}"#,
        #"{"type": ["string", "string"]}"#,
        #"{"enum": []}"#,
        #"{"enum": [1, 1.0]}"#,
        #"{"minimum": 2, "maximum": 1}"#,
        #"{"minItems": -1}"#,
        #"{"minLength": 1.5}"#,
        #"{"pattern": "("}"#,
        #"{"contentEncoding": "base32"}"#,
        #"{"description": ""}"#,
        #"{"anyOf": []}"#,
        "3",
    ])
    func malformedDocumentsAreRefused(_ schemaBody: String) {
        #expect(throws: JSONSchemaError.self) { try Self.document(schemaBody) }
    }

    @Test("The root must name draft 2020-12 and carry an absolute $id, a title and a description")
    func rootRequirements() {
        let bodies = [
            #"{"$schema": "http://json-schema.org/draft-07/schema#", "$id": "urn:x", "title": "t", "description": "d"}"#,
            #"{"$schema": "https://json-schema.org/draft/2020-12/schema", "title": "t", "description": "d"}"#,
            #"{"$schema": "https://json-schema.org/draft/2020-12/schema", "$id": "relative", "title": "t", "description": "d"}"#,
            #"{"$schema": "https://json-schema.org/draft/2020-12/schema", "$id": "urn:x#frag", "title": "t", "description": "d"}"#,
            #"{"$schema": "https://json-schema.org/draft/2020-12/schema", "$id": "urn:x", "description": "d"}"#,
            #"{"$schema": "https://json-schema.org/draft/2020-12/schema", "$id": "urn:x", "title": "t"}"#,
        ]
        for body in bodies {
            #expect(throws: JSONSchemaError.self, "\(body)") { try JSONSchemaDocument(data: Data(body.utf8)) }
        }
    }

    // MARK: - Keywords

    @Test("type: integer is a number without a fractional part (1.0 included), number takes integers")
    func typeKeyword() throws {
        #expect(try Self.accepts(#"{"type": "integer"}"#, "3"))
        #expect(try Self.accepts(#"{"type": "integer"}"#, "3.0"))
        #expect(try !Self.accepts(#"{"type": "integer"}"#, "3.5"))
        #expect(try Self.accepts(#"{"type": "number"}"#, "3"))
        #expect(try !Self.accepts(#"{"type": "number"}"#, #""3""#))
        #expect(try !Self.accepts(#"{"type": "boolean"}"#, "1"))
        #expect(try Self.accepts(#"{"type": ["string", "null"]}"#, "null"))
        #expect(try !Self.accepts(#"{"type": "string"}"#, "null"))
    }

    @Test("enum and const compare by JSON Schema equality")
    func enumAndConst() throws {
        #expect(try Self.accepts(#"{"enum": [0, 1, "a"]}"#, "1.0"))
        #expect(try !Self.accepts(#"{"enum": [0, 1, "a"]}"#, #""1""#))
        #expect(try Self.accepts(#"{"const": {"a": 1, "b": 2}}"#, #"{"b": 2, "a": 1}"#))
        #expect(try !Self.accepts(#"{"const": 1}"#, "true"))
    }

    @Test("anyOf passes when one branch passes")
    func anyOfKeyword() throws {
        let body = #"{"anyOf": [{"type": "number"}, {"enum": ["nan"]}]}"#
        #expect(try Self.accepts(body, "1.5"))
        #expect(try Self.accepts(body, #""nan""#))
        #expect(try !Self.accepts(body, #""NaN""#))
    }

    @Test("Objects: properties, required, additionalProperties false or a schema, propertyNames")
    func objectKeywords() throws {
        let closed = #"{"type": "object", "additionalProperties": false, "required": ["a"], "properties": {"a": {"type": "integer"}, "b": {"type": "string"}}}"#
        #expect(try Self.accepts(closed, #"{"a": 1}"#))
        #expect(try Self.accepts(closed, #"{"a": 1, "b": "x"}"#))
        #expect(try !Self.accepts(closed, #"{"b": "x"}"#))
        #expect(try !Self.accepts(closed, #"{"a": 1, "c": 2}"#))
        #expect(try !Self.accepts(closed, #"{"a": "1"}"#))
        let map = #"{"type": "object", "propertyNames": {"enum": ["x", "y"]}, "additionalProperties": {"type": "number"}}"#
        #expect(try Self.accepts(map, #"{"x": 1, "y": 2.5}"#))
        #expect(try !Self.accepts(map, #"{"z": 1}"#))
        #expect(try !Self.accepts(map, #"{"x": "1"}"#))
        let open = #"{"type": "object", "additionalProperties": true, "properties": {"a": {"type": "integer"}}}"#
        #expect(try Self.accepts(open, #"{"a": 1, "anything": [null]}"#))
    }

    @Test("Arrays: prefixItems with items false, items, minItems and maxItems")
    func arrayKeywords() throws {
        let pair = #"{"type": "array", "prefixItems": [{"type": "integer"}, {"type": "string"}], "items": false, "minItems": 2}"#
        #expect(try Self.accepts(pair, #"[1, "a"]"#))
        #expect(try !Self.accepts(pair, "[1]"))
        #expect(try !Self.accepts(pair, #"[1, "a", 2]"#))
        #expect(try !Self.accepts(pair, #"["a", 1]"#))
        let list = #"{"type": "array", "items": {"type": "integer", "minimum": 0}, "maxItems": 2}"#
        #expect(try Self.accepts(list, "[]"))
        #expect(try Self.accepts(list, "[0, 7]"))
        #expect(try !Self.accepts(list, "[0, 1, 2]"))
        #expect(try !Self.accepts(list, "[-1]"))
    }

    @Test("Numbers and strings: minimum, maximum, minLength in code points, an unanchored pattern")
    func scalarKeywords() throws {
        #expect(try Self.accepts(#"{"minimum": 1, "maximum": 5}"#, "5"))
        #expect(try !Self.accepts(#"{"minimum": 1, "maximum": 5}"#, "5.5"))
        #expect(try !Self.accepts(#"{"minimum": 1, "maximum": 5}"#, "0"))
        #expect(try Self.accepts(#"{"minimum": 1}"#, #""not a number""#), "minimum applies to numbers only")
        #expect(try Self.accepts(#"{"minLength": 2}"#, #""😀😀""#))
        #expect(try !Self.accepts(#"{"minLength": 2}"#, #""😀""#))
        #expect(try Self.accepts(#"{"pattern": "b"}"#, #""abc""#), "a pattern is not anchored")
        #expect(try !Self.accepts(#"{"pattern": "^b"}"#, #""abc""#))
        #expect(try Self.accepts(#"{"pattern": "^(0|[1-9][0-9]{0,19})$"}"#, #""18446744073709551615""#))
        #expect(try !Self.accepts(#"{"pattern": "^(0|[1-9][0-9]{0,19})$"}"#, #""007""#))
    }

    @Test("contentEncoding base64 asserts canonical padded base64, as Foundation writes it")
    func base64Keyword() throws {
        let body = #"{"type": "string", "contentEncoding": "base64"}"#
        for valid in [#""""#, #""AQID""#, #""AQ==""#, #""3q2+7w==""#] {
            #expect(try Self.accepts(body, valid), "\(valid)")
        }
        for invalid in [#""AQ""#, #""AQI""#, #""AQ=""#, #""A Q==""#, #""AQ==\n""#, #""3q2-7w==""#, #""{}""#] {
            #expect(try !Self.accepts(body, invalid), "\(invalid)")
        }
    }

    @Test("$ref resolves into $defs, and its siblings apply as well")
    func refKeyword() throws {
        let definitions = #"{"small": {"type": "integer", "maximum": 9}}"#
        #expect(try Self.accepts(##"{"$ref": "#/$defs/small", "description": "a digit"}"##, "7", definitions: definitions))
        #expect(try !Self.accepts(##"{"$ref": "#/$defs/small"}"##, "10", definitions: definitions))
        #expect(try !Self.accepts(##"{"$ref": "#/$defs/small", "minimum": 5}"##, "3", definitions: definitions))
        #expect(try !Self.accepts("false", "1"))
        #expect(try Self.accepts("true", "1"))
    }

    // MARK: - Coverage and documentation

    @Test("Coverage records properties present and absent and enum values matched; uncovered lists the rest")
    func coverage() throws {
        let document = try Self.document(
            #"{"type": "object", "additionalProperties": false, "required": ["kind"], "properties": {"kind": {"description": "k", "enum": ["a", "b"]}, "note": {"description": "n", "type": "string"}}}"#
        )
        var coverage = JSONSchemaCoverage()
        _ = try document.validate(Self.parse(#"{"value": {"kind": "a", "note": "x"}}"#), coverage: &coverage)
        let after = document.uncovered(by: coverage)
        #expect(after.contains("never absent: #/properties/value/properties/note"))
        #expect(after.contains("enum value never matched: #/properties/value/properties/kind \"b\""))
        #expect(!after.contains { $0.contains("never present") })
        _ = try document.validate(Self.parse(#"{"value": {"kind": "b"}}"#), coverage: &coverage)
        #expect(document.uncovered(by: coverage).isEmpty)
        #expect(document.undocumentedProperties() == ["#/properties/value"])
    }

    @Test("A failure names the instance path and the keyword")
    func failureMessages() throws {
        let document = try Self.document(#"{"type": "object", "additionalProperties": false, "properties": {"n": {"description": "n", "type": "integer"}}}"#)
        let failures = try document.validate(Self.parse(#"{"value": {"n": "1", "extra": 2}}"#))
        #expect(failures.count == 2)
        #expect(failures.contains { $0.instancePath == "/value/n" && $0.schemaPath.hasSuffix("/type") })
        #expect(failures.contains { $0.description.contains("\"extra\" is not allowed") })
    }

    @Test("The committed export schemas use only implemented keywords and document every member")
    func committedSchemasLoad() throws {
        for name in [ExportSchemaFiles.backupEnvelope, ExportSchemaFiles.wellnessExport] {
            let schema = try ExportSchemaFiles.schema(name)
            #expect(schema.undocumentedProperties().isEmpty, "\(name): \(schema.undocumentedProperties())")
        }
    }
}
