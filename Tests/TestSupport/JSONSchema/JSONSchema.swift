import Foundation

/// A JSON Schema document (draft 2020-12) checked and evaluated by a small, strict subset validator (TS-5, the export schema
/// tests; no third-party package, owner decision of 8 October 2026).
///
/// **Strict.** `init` walks the whole document and throws on any keyword outside `supportedKeywords`, so a schema can never
/// carry a keyword this validator would silently skip. It also throws on a keyword whose value is malformed, a `$ref` that
/// does not resolve, a `required` name that `properties` does not list, a `pattern` that does not compile, and an object
/// schema that leaves `additionalProperties` undecided (the choice must be deliberate, `docs/schemas/README.md`).
///
/// **The subset** (draft 2020-12 semantics for each): `$schema` (the 2020-12 meta-schema URI, at the root), `$id` (the root's,
/// an absolute URI), `$defs` (at the root), `$ref` (same-document JSON pointers, `#/$defs/…`; siblings apply as well),
/// `$comment`, `title`, `description` (annotations); `type`, `enum`, `const`, `anyOf`; `properties`, `required`,
/// `additionalProperties`, `propertyNames`; `prefixItems`, `items`, `minItems`, `maxItems`; `minimum`, `maximum`; `minLength`
/// (in code points), `pattern` (unanchored, `NSRegularExpression`; the schemas use only syntax ECMA-262 and ICU share); and
/// `contentEncoding`, of which only `base64` is known, and which is asserted: the string must be the canonical padded
/// base64 that Foundation writes (the 2020-12 content vocabulary leaves assertion to the implementation).
///
/// **Coverage.** `validate(_:at:coverage:)` records which properties were seen present and absent and which `enum` values
/// were matched; `uncovered(by:from:)` lists what a set of instances never exercised, so a test can prove its representative
/// values reach every field and every closed-set value of the schema.
public struct JSONSchemaDocument: Sendable {
    public static let draft202012 = "https://json-schema.org/draft/2020-12/schema"

    /// Every keyword this validator implements; any other keyword in a schema is an error at `init`.
    public static let supportedKeywords: Set<String> = [
        "$schema", "$id", "$defs", "$ref", "$comment", "title", "description",
        "type", "enum", "const", "anyOf",
        "properties", "required", "additionalProperties", "propertyNames",
        "prefixItems", "items", "minItems", "maxItems",
        "minimum", "maximum", "minLength", "pattern", "contentEncoding",
    ]

    static let typeNames: Set<String> = ["null", "boolean", "object", "array", "number", "integer", "string"]

    public let root: JSONValue
    /// The root's `$id`.
    public let id: String

    public init(data: Data) throws {
        try self.init(JSONValue(parsing: data))
    }

    public init(_ root: JSONValue) throws {
        guard let object = root.objectValue else { throw JSONSchemaError(path: "#", reason: "the document is not an object") }
        guard object["$schema"]?.stringValue == Self.draft202012 else {
            throw JSONSchemaError(path: "#", reason: "$schema must be \(Self.draft202012)")
        }
        guard let id = object["$id"]?.stringValue else { throw JSONSchemaError(path: "#", reason: "the root has no $id") }
        for keyword in ["title", "description"] where object[keyword]?.stringValue?.isEmpty ?? true {
            throw JSONSchemaError(path: "#", reason: "the root has no \(keyword)")
        }
        self.root = root
        self.id = id
        var references: [(path: String, target: String)] = []
        try Self.check(root, path: "#", isRoot: true, references: &references)
        for reference in references where resolve(reference.target) == nil {
            throw JSONSchemaError(path: reference.path, reason: "$ref \(reference.target) does not resolve")
        }
    }

    // MARK: - Validation

    /// The failures of `instance` against the schema at `pointer` (`#` = the root, `#/$defs/name` = a definition); empty = valid.
    public func validate(_ instance: JSONValue, at pointer: String = "#") throws -> [JSONSchemaFailure] {
        var coverage = JSONSchemaCoverage()
        return try validate(instance, at: pointer, coverage: &coverage)
    }

    /// As `validate(_:at:)`, recording into `coverage` what the instance exercised.
    public func validate(_ instance: JSONValue, at pointer: String = "#", coverage: inout JSONSchemaCoverage) throws -> [JSONSchemaFailure] {
        guard let schema = resolve(pointer) else { throw JSONSchemaError(path: pointer, reason: "the pointer does not resolve") }
        return evaluate(schema, schemaPath: pointer, instance: instance, instancePath: "", coverage: &coverage)
    }

    // MARK: - Documentation and coverage

    /// The properties (schema pointers) whose schema has no non-empty `description`.
    public func undocumentedProperties() -> [String] {
        var result: [String] = []
        Self.walk(root, path: "#") { schema, path in
            guard let properties = schema.objectValue?["properties"]?.objectValue else { return }
            for member in properties.members {
                let description = member.value.objectValue?["description"]?.stringValue ?? ""
                if description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    result.append(path + "/properties/" + Self.escape(member.key))
                }
            }
        }
        return result
    }

    /// What the instances recorded in `coverage` never exercised among the schemas reachable from `pointer` (through `$ref`,
    /// `properties`, `items`, `prefixItems`, `additionalProperties`, `propertyNames` and `anyOf`): properties never present,
    /// optional properties never absent, `enum` values never matched.
    public func uncovered(by coverage: JSONSchemaCoverage, from pointer: String = "#") -> [String] {
        var visited: Set<String> = []
        var pending = [pointer]
        var result: [String] = []
        while let path = pending.popLast() {
            guard visited.insert(path).inserted, let schema = resolve(path)?.objectValue else { continue }
            if let target = schema["$ref"]?.stringValue { pending.append(target) }
            if let properties = schema["properties"]?.objectValue {
                let required = Set(schema["required"]?.arrayValue?.compactMap(\.stringValue) ?? [])
                for member in properties.members {
                    let memberPath = path + "/properties/" + Self.escape(member.key)
                    if !coverage.present.contains(memberPath) { result.append("never present: \(memberPath)") }
                    if !required.contains(member.key), !coverage.absent.contains(memberPath) {
                        result.append("never absent: \(memberPath)")
                    }
                    pending.append(memberPath)
                }
            }
            if let values = schema["enum"]?.arrayValue {
                let seen = coverage.enumValues[path] ?? []
                for (index, value) in values.enumerated() where !seen.contains(index) {
                    result.append("enum value never matched: \(path) \(value.brief)")
                }
            }
            for keyword in ["items", "additionalProperties", "propertyNames"] where schema[keyword]?.objectValue != nil {
                pending.append(path + "/" + keyword)
            }
            for keyword in ["prefixItems", "anyOf"] {
                for index in (schema[keyword]?.arrayValue ?? []).indices { pending.append(path + "/\(keyword)/\(index)") }
            }
        }
        return result.sorted()
    }

    /// The schema at a same-document JSON pointer (`#`, `#/$defs/x/properties/y`, RFC 6901 escapes), or nil.
    public func resolve(_ pointer: String) -> JSONValue? {
        guard pointer.hasPrefix("#") else { return nil }
        let path = pointer.dropFirst()
        guard !path.isEmpty else { return root }
        guard path.hasPrefix("/") else { return nil }
        var node = root
        for rawToken in path.dropFirst().split(separator: "/", omittingEmptySubsequences: false) {
            let token = rawToken.replacingOccurrences(of: "~1", with: "/").replacingOccurrences(of: "~0", with: "~")
            switch node {
            case .object(let object):
                guard let next = object[token] else { return nil }
                node = next
            case .array(let items):
                guard let index = Int(token), items.indices.contains(index) else { return nil }
                node = items[index]
            default:
                return nil
            }
        }
        return node
    }

    // MARK: - Evaluation

    private func evaluate(
        _ schema: JSONValue, schemaPath: String, instance: JSONValue, instancePath: String, coverage: inout JSONSchemaCoverage
    ) -> [JSONSchemaFailure] {
        if case .bool(let accepts) = schema {
            return accepts ? [] : [failure(instancePath, schemaPath, "no value is allowed here (false schema)")]
        }
        guard let keywords = schema.objectValue else { return [failure(instancePath, schemaPath, "not a schema")] }
        var failures: [JSONSchemaFailure] = []

        if let target = keywords["$ref"]?.stringValue, let referenced = resolve(target) {
            failures += evaluate(referenced, schemaPath: target, instance: instance, instancePath: instancePath, coverage: &coverage)
        }
        if let type = keywords["type"] {
            let allowed = type.stringValue.map { [$0] } ?? (type.arrayValue ?? []).compactMap(\.stringValue)
            let actual = instance.typeName
            let matches = allowed.contains(actual) || (actual == "integer" && allowed.contains("number"))
            if !matches {
                failures.append(failure(instancePath, schemaPath + "/type", "expected \(allowed.joined(separator: " or ")), found \(actual) \(instance.brief)"))
            }
        }
        if let values = keywords["enum"]?.arrayValue {
            if let index = values.firstIndex(where: { $0.isSchemaEqual(to: instance) }) {
                coverage.enumValues[schemaPath, default: []].insert(index)
            } else {
                failures.append(failure(instancePath, schemaPath + "/enum", "\(instance.brief) is not one of \(values.map(\.brief).joined(separator: ", "))"))
            }
        }
        if let constant = keywords["const"], !constant.isSchemaEqual(to: instance) {
            failures.append(failure(instancePath, schemaPath + "/const", "expected \(constant.brief), found \(instance.brief)"))
        }
        if let branches = keywords["anyOf"]?.arrayValue {
            var reasons: [String] = []
            var matched = false
            for (index, branch) in branches.enumerated() {
                var branchCoverage = JSONSchemaCoverage()
                let branchFailures = evaluate(
                    branch, schemaPath: schemaPath + "/anyOf/\(index)", instance: instance, instancePath: instancePath,
                    coverage: &branchCoverage
                )
                if branchFailures.isEmpty {
                    coverage.merge(branchCoverage)
                    matched = true
                    break
                }
                reasons.append("[\(index)] " + (branchFailures.first?.message ?? ""))
            }
            if !matched {
                failures.append(failure(instancePath, schemaPath + "/anyOf", "matches no branch: " + reasons.joined(separator: "; ")))
            }
        }
        switch instance {
        case .object(let object):
            failures += evaluateObject(keywords, schemaPath: schemaPath, object: object, instancePath: instancePath, coverage: &coverage)
        case .array(let items):
            failures += evaluateArray(keywords, schemaPath: schemaPath, items: items, instancePath: instancePath, coverage: &coverage)
        case .number(let number):
            if let minimum = keywords["minimum"]?.numberValue, number.value < minimum.value {
                failures.append(failure(instancePath, schemaPath + "/minimum", "\(number.text) is below \(minimum.text)"))
            }
            if let maximum = keywords["maximum"]?.numberValue, number.value > maximum.value {
                failures.append(failure(instancePath, schemaPath + "/maximum", "\(number.text) is above \(maximum.text)"))
            }
        case .string(let text):
            failures += evaluateString(keywords, schemaPath: schemaPath, text: text, instancePath: instancePath)
        case .null, .bool:
            break
        }
        return failures
    }

    private func evaluateObject(
        _ keywords: JSONObject, schemaPath: String, object: JSONObject, instancePath: String, coverage: inout JSONSchemaCoverage
    ) -> [JSONSchemaFailure] {
        var failures: [JSONSchemaFailure] = []
        let properties = keywords["properties"]?.objectValue
        for member in properties?.members ?? [] {
            let memberPath = schemaPath + "/properties/" + Self.escape(member.key)
            if let value = object[member.key] {
                coverage.present.insert(memberPath)
                failures += evaluate(
                    member.value, schemaPath: memberPath, instance: value, instancePath: instancePath + "/" + Self.escape(member.key),
                    coverage: &coverage
                )
            } else {
                coverage.absent.insert(memberPath)
            }
        }
        for name in keywords["required"]?.arrayValue?.compactMap(\.stringValue) ?? [] where object[name] == nil {
            failures.append(failure(instancePath, schemaPath + "/required", "the required member \"\(name)\" is missing"))
        }
        if let additional = keywords["additionalProperties"] {
            for member in object.members where properties?[member.key] == nil {
                failures += evaluate(
                    additional, schemaPath: schemaPath + "/additionalProperties", instance: member.value,
                    instancePath: instancePath + "/" + Self.escape(member.key), coverage: &coverage
                ).map { failure in
                    additional == .bool(false)
                        ? JSONSchemaFailure(instancePath: failure.instancePath, schemaPath: failure.schemaPath, message: "the member \"\(member.key)\" is not allowed")
                        : failure
                }
            }
        }
        if let names = keywords["propertyNames"] {
            for member in object.members {
                failures += evaluate(
                    names, schemaPath: schemaPath + "/propertyNames", instance: .string(member.key),
                    instancePath: instancePath + "/" + Self.escape(member.key) + " (its name)", coverage: &coverage
                )
            }
        }
        return failures
    }

    private func evaluateArray(
        _ keywords: JSONObject, schemaPath: String, items: [JSONValue], instancePath: String, coverage: inout JSONSchemaCoverage
    ) -> [JSONSchemaFailure] {
        var failures: [JSONSchemaFailure] = []
        let prefix = keywords["prefixItems"]?.arrayValue ?? []
        for (index, item) in items.enumerated() {
            if index < prefix.count {
                failures += evaluate(
                    prefix[index], schemaPath: schemaPath + "/prefixItems/\(index)", instance: item, instancePath: instancePath + "/\(index)",
                    coverage: &coverage
                )
            } else if let rest = keywords["items"] {
                failures += evaluate(rest, schemaPath: schemaPath + "/items", instance: item, instancePath: instancePath + "/\(index)", coverage: &coverage)
            }
        }
        if let minimum = keywords["minItems"]?.numberValue, Double(items.count) < minimum.value {
            failures.append(failure(instancePath, schemaPath + "/minItems", "\(items.count) items, fewer than \(minimum.text)"))
        }
        if let maximum = keywords["maxItems"]?.numberValue, Double(items.count) > maximum.value {
            failures.append(failure(instancePath, schemaPath + "/maxItems", "\(items.count) items, more than \(maximum.text)"))
        }
        return failures
    }

    private func evaluateString(_ keywords: JSONObject, schemaPath: String, text: String, instancePath: String) -> [JSONSchemaFailure] {
        var failures: [JSONSchemaFailure] = []
        if let minimum = keywords["minLength"]?.numberValue, Double(text.unicodeScalars.count) < minimum.value {
            failures.append(failure(instancePath, schemaPath + "/minLength", "\"\(text)\" is shorter than \(minimum.text)"))
        }
        if let pattern = keywords["pattern"]?.stringValue, let expression = try? NSRegularExpression(pattern: pattern) {
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            if expression.firstMatch(in: text, range: range) == nil {
                failures.append(failure(instancePath, schemaPath + "/pattern", "\"\(text)\" does not match \(pattern)"))
            }
        }
        if keywords["contentEncoding"]?.stringValue == "base64" {
            let canonical = Data(base64Encoded: text).map { $0.base64EncodedString() == text } ?? false
            if !canonical {
                failures.append(failure(instancePath, schemaPath + "/contentEncoding", "\(JSONValue.string(text).brief) is not canonical base64"))
            }
        }
        return failures
    }

    private func failure(_ instancePath: String, _ schemaPath: String, _ message: String) -> JSONSchemaFailure {
        JSONSchemaFailure(instancePath: instancePath, schemaPath: schemaPath, message: message)
    }

    // MARK: - Checking the document

    /// Checks one schema and everything under it; collects the `$ref`s for resolution once the walk is done.
    private static func check(_ schema: JSONValue, path: String, isRoot: Bool, references: inout [(path: String, target: String)]) throws {
        if case .bool = schema { return }
        guard let keywords = schema.objectValue else { throw JSONSchemaError(path: path, reason: "a schema must be an object or a boolean") }
        func error(_ reason: String) -> JSONSchemaError { JSONSchemaError(path: path, reason: reason) }
        func isNonNegativeInteger(_ value: JSONValue?) -> Bool {
            guard let number = value?.numberValue else { return false }
            return number.isIntegral && number.value >= 0
        }

        for member in keywords.members {
            let value = member.value
            switch member.key {
            case let keyword where !supportedKeywords.contains(keyword):
                throw error("the keyword \(keyword) is not implemented by this validator, so it would go unchecked")
            case "$schema", "$id", "$defs":
                guard isRoot else { throw error("\(member.key) is allowed only at the root") }
                if member.key == "$id", let id = value.stringValue, !(id.contains(":") && !id.contains("#")) {
                    throw error("$id must be an absolute URI without a fragment")
                }
                if member.key == "$defs" {
                    guard let definitions = value.objectValue else { throw error("$defs must be an object") }
                    for definition in definitions.members {
                        try check(definition.value, path: path + "/$defs/" + escape(definition.key), isRoot: false, references: &references)
                    }
                } else if value.stringValue == nil {
                    throw error("\(member.key) must be a string")
                }
            case "$ref":
                guard let target = value.stringValue, target.hasPrefix("#") else { throw error("$ref must be a same-document pointer (#…)") }
                references.append((path, target))
            case "$comment", "title":
                guard value.stringValue != nil else { throw error("\(member.key) must be a string") }
            case "description":
                guard let text = value.stringValue, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    throw error("description must be a non-empty string")
                }
            case "type":
                let names = value.stringValue.map { [$0] } ?? value.arrayValue?.compactMap(\.stringValue)
                guard let names, !names.isEmpty, Set(names).count == names.count,
                      names.count == (value.arrayValue?.count ?? 1), names.allSatisfy(typeNames.contains) else {
                    throw error("type must name one or more of \(typeNames.sorted())")
                }
            case "enum":
                guard let values = value.arrayValue, !values.isEmpty else { throw error("enum must be a non-empty array") }
                for (index, item) in values.enumerated() where values[..<index].contains(where: { $0.isSchemaEqual(to: item) }) {
                    throw error("enum lists \(item.brief) twice")
                }
            case "const":
                break
            case "anyOf", "prefixItems":
                guard let branches = value.arrayValue, !branches.isEmpty else { throw error("\(member.key) must be a non-empty array") }
                for (index, branch) in branches.enumerated() {
                    try check(branch, path: path + "/\(member.key)/\(index)", isRoot: false, references: &references)
                }
            case "properties":
                guard let properties = value.objectValue else { throw error("properties must be an object") }
                for property in properties.members {
                    try check(property.value, path: path + "/properties/" + escape(property.key), isRoot: false, references: &references)
                }
            case "required":
                guard let names = value.arrayValue?.compactMap(\.stringValue), names.count == value.arrayValue?.count,
                      Set(names).count == names.count else {
                    throw error("required must be an array of distinct strings")
                }
                let declared = keywords["properties"]?.objectValue
                for name in names where declared?[name] == nil {
                    throw error("required names \"\(name)\", which properties does not list")
                }
            case "additionalProperties", "propertyNames", "items":
                try check(value, path: path + "/" + member.key, isRoot: false, references: &references)
            case "minItems", "maxItems", "minLength":
                guard isNonNegativeInteger(value) else { throw error("\(member.key) must be a non-negative integer") }
            case "minimum", "maximum":
                guard value.numberValue != nil else { throw error("\(member.key) must be a number") }
            case "pattern":
                guard let pattern = value.stringValue, (try? NSRegularExpression(pattern: pattern)) != nil else {
                    throw error("pattern must be a regular expression that compiles")
                }
            case "contentEncoding":
                guard value.stringValue == "base64" else { throw error("contentEncoding: only base64 is implemented") }
            default:
                throw error("the keyword \(member.key) is listed but has no check")
            }
        }
        if let minimum = keywords["minimum"]?.numberValue, let maximum = keywords["maximum"]?.numberValue, minimum.value > maximum.value {
            throw error("minimum is above maximum")
        }
        if let minimum = keywords["minItems"]?.numberValue, let maximum = keywords["maxItems"]?.numberValue, minimum.value > maximum.value {
            throw error("minItems is above maxItems")
        }
        let declaresObject = keywords["properties"] != nil
            || keywords["type"]?.stringValue == "object"
            || (keywords["type"]?.arrayValue?.contains(.string("object")) ?? false)
        if declaresObject, keywords["additionalProperties"] == nil {
            throw error("an object schema must decide additionalProperties explicitly")
        }
    }

    /// Visits every schema in the document (the root, definitions and every subschema), with its pointer.
    private static func walk(_ schema: JSONValue, path: String, _ visit: (JSONValue, String) -> Void) {
        guard let keywords = schema.objectValue else { return }
        visit(schema, path)
        for member in keywords.members {
            switch member.key {
            case "$defs", "properties":
                for child in member.value.objectValue?.members ?? [] {
                    walk(child.value, path: path + "/\(member.key)/" + escape(child.key), visit)
                }
            case "anyOf", "prefixItems":
                for (index, child) in (member.value.arrayValue ?? []).enumerated() {
                    walk(child, path: path + "/\(member.key)/\(index)", visit)
                }
            case "additionalProperties", "propertyNames", "items":
                walk(member.value, path: path + "/" + member.key, visit)
            default:
                break
            }
        }
    }

    /// RFC 6901: `~` → `~0`, `/` → `~1`.
    static func escape(_ token: String) -> String {
        token.replacingOccurrences(of: "~", with: "~0").replacingOccurrences(of: "/", with: "~1")
    }
}

/// A schema document that cannot be used: an unknown keyword, a malformed value, an unresolved reference.
public struct JSONSchemaError: Error, Sendable, Equatable, CustomStringConvertible {
    public let path: String
    public let reason: String

    public var description: String {
        "schema error at \(path): \(reason)"
    }
}

/// One way an instance does not match: where in the instance (a JSON pointer, empty = the whole value), which keyword, why.
public struct JSONSchemaFailure: Sendable, Equatable, CustomStringConvertible {
    public let instancePath: String
    public let schemaPath: String
    public let message: String

    public var description: String {
        "\(instancePath.isEmpty ? "/" : instancePath): \(message) (\(schemaPath))"
    }
}

/// What a set of validated instances exercised (`JSONSchemaDocument.validate(_:at:coverage:)`), keyed by schema pointers.
public struct JSONSchemaCoverage: Sendable {
    /// Properties seen present (`#/…/properties/name`).
    public var present: Set<String> = []
    /// Properties seen absent.
    public var absent: Set<String> = []
    /// For each `enum` schema, the indexes of the values matched.
    public var enumValues: [String: Set<Int>] = [:]

    public init() {}

    mutating func merge(_ other: JSONSchemaCoverage) {
        present.formUnion(other.present)
        absent.formUnion(other.absent)
        for (path, indexes) in other.enumValues { enumValues[path, default: []].formUnion(indexes) }
    }
}
