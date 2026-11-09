import Foundation
import Testing

/// Schema 6.0.0 (9 November 2026, the data review's D5): the event log and the raw observations have new model classes,
/// `VitalsSchema.V6.EventLogEntry` and `VitalsSchema.V6.RawObservation`, which code names `EventLogRecord` and
/// `RawObservationRecord`. The top-level `EventLogEntry` and `RawObservation` are the frozen classes of 4.0.0 and 5.0.0, kept
/// for the migration plan. Both names compile anywhere, but a fetch, a predicate or an insert that names a frozen class against
/// the app's 6.0.0 container fails only at run time. This guard runs on Linux, where SwiftData does not, so a stray use is
/// caught before a Mac round.
@Suite("Source: production code names the current models, never the frozen 4.0.0–5.0.0 classes (schema 6.0.0)")
struct FrozenModelGuardTests {

    /// The files that may name the frozen classes: their own definitions, the 6.0.0 classes (nested under the same simple names),
    /// and the frozen schema lists of `V4`, `V4_1` and `V5`.
    static let allowed: Set<String> = [
        "Sources/Storage/EventLogEntry.swift",
        "Sources/Storage/RawObservation.swift",
        "Sources/Storage/EventLogRecord.swift",
        "Sources/Storage/RawObservationRecord.swift",
        "Sources/Storage/VitalsSchema.swift",
        "Sources/Storage/VitalsSchemaBridge.swift",
    ]

    /// Static members of the frozen `EventLogEntry` that callers may keep naming (constants and the degradation scan, which
    /// reads the current table): not models.
    static let constants = ["degradedKind", "whoopReauthKey", "whoopReauthResolvedReason", "nightSourceSwitchKind", "latestDegradationReason"]

    @Test("Outside the frozen definitions and the schema lists, Sources, App, Widget and Shared name EventLogEntry only for its constants and RawObservation not at all (comments aside)")
    func frozenClassesStayInTheirFiles() throws {
        let files = try RepositorySources.swiftFiles(in: ["Sources", "App", "Widget", "Shared"])
        #expect(files.contains { $0.path == "Sources/Storage/VitalsStore.swift" }, "premise: the guard sees Storage")
        let constantPattern = Self.constants.joined(separator: "|")
        let constant = try Regex("\\bEventLogEntry\\.(\(constantPattern))\\b")
        let model = try Regex("\\b(EventLogEntry|RawObservation)\\b")
        var offending: [String] = []
        for (path, source) in files where !Self.allowed.contains(path) {
            for (number, line) in source.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                let code = Self.code(of: String(line))
                guard !code.isEmpty else { continue }
                let rest = code.replacing(constant, with: "")
                if rest.contains(model) {
                    offending.append("\(path):\(number + 1): \(line.trimmingCharacters(in: .whitespaces))")
                }
            }
        }
        #expect(offending.isEmpty, "name EventLogRecord / RawObservationRecord instead:\n\(offending.joined(separator: "\n"))")
    }

    @Test("The guard's reading of a line: comments and string literals are not code (an entity name in a string, such as a row count's key, is no use of the class)")
    func readsCodeOnly() {
        #expect(Self.code(of: "    /// `RawObservation` is frozen") == "")
        #expect(Self.code(of: "    // EventLogEntry(") == "")
        #expect(Self.code(of: #"    "RawObservation": try count(), // RawObservation"#) == #""": try count(),"#)
        #expect(Self.code(of: #"let s = "a \"EventLogEntry\" b"; f(RawObservation.self)"#) == #"let s = ""; f(RawObservation.self)"#)
    }

    /// The line with its string literals emptied and without a trailing `//` comment; empty for a comment line.
    static func code(of line: String) -> String {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("//") { return "" }
        var code = ""
        var inString = false
        var escaped = false
        var previous: Character?
        for character in trimmed {
            if inString {
                if escaped {
                    escaped = false
                } else if character == "\\" {
                    escaped = true
                } else if character == "\"" {
                    inString = false
                    code.append(character)
                }
            } else if character == "\"" {
                inString = true
                code.append(character)
            } else if character == "/", previous == "/" {
                code.removeLast()
                break
            } else {
                code.append(character)
            }
            previous = inString ? nil : character
        }
        return code.trimmingCharacters(in: .whitespaces)
    }
}
