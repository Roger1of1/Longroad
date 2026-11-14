import Foundation
import Testing

/// The store's indexes live on the SQLite file (`VitalsStoreIndexes`, 9 November 2026), not in the SwiftData model. A model index
/// cannot carry them for an existing store: Core Data's version hash leaves indexes out, so `#Index` on an entity makes no new
/// schema version, and the hash modifier schema 6.0.0 added to make one did not reach the model on Roger's Mac (reverted the same
/// day; docs/architecture.md, section 5). This guard runs on Linux, where SwiftData does not, so a second attempt is caught before
/// a Mac round. A real change of layout is a new schema version with a migration stage, as 5.0.0 was.
@Suite("Source: Storage's models declare no #Index and no hash modifier; the indexes are on the store file")
struct StoreIndexGuardTests {

    @Test("Sources/Storage names neither #Index nor hashModifier outside comments, and the file's index step is there")
    func noModelIndexes() throws {
        let files = try RepositorySources.swiftFiles(in: ["Sources/Storage"])
        #expect(files.contains { $0.path == "Sources/Storage/VitalsStoreIndexes.swift" }, "premise: the guard sees the index step")
        #expect(files.contains { $0.path == "Sources/Storage/EventLogEntry.swift" }, "premise: the guard sees the models")
        var offending: [String] = []
        for (path, source) in files {
            for (number, line) in source.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard !trimmed.hasPrefix("//") else { continue }
                let code = trimmed.components(separatedBy: "//").first ?? ""
                if code.contains("#Index") || code.contains("hashModifier") {
                    offending.append("\(path):\(number + 1): \(trimmed)")
                }
            }
        }
        #expect(offending.isEmpty, "add an index to VitalsStoreIndexes.all instead:\n\(offending.joined(separator: "\n"))")
    }
}
