import Foundation
import Testing

/// Source guards for two platform rules of the backend research (1 November 2026). Read the sources, so they run on Linux too.
///
/// - **HK-1, locked HealthKit reads.** HealthKit's store is encrypted while the phone is locked and a read fails with
///   `HKError.errorDatabaseInaccessible`. The query layer turns that one code into `HealthSourceError.protectedDataUnavailable`
///   (`HealthKitQuerying.normalized`), and every caller matches the normalized case, never the raw code, so no read path can
///   take the lock for "no data". The behaviour is tested in HealthKitSourceTests (`LockedReadTests`, every reader on Linux;
///   `HealthKitQueryingOutcomeTests` and `HealthKitProfileReaderTests`, the normalization itself on macOS).
/// - **PR-1, file protection.** The store and the diagnostics archive stay at Data Protection class C, set explicitly, because
///   background work reads or writes them while the phone is locked; exports, written when the person asks and only handed
///   to the share sheet, get class A (since BG-2 an export may finish after the person left the app; see
///   `AppCoreConstants.DataRights.exportWritingOptions`). Class A appears nowhere else.
@Suite("Source: locked HealthKit reads are normalized at one place; class A only for exports, class C for the store (research HK-1, PR-1)")
struct LockedReadAndFileProtectionGuardTests {

    /// The lines of `source` that are code, not comments (a line whose first characters are `//`).
    static func code(_ source: String) -> String {
        source.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// The text after each occurrence of `marker` in `code`, leading spaces and line breaks dropped.
    static func continuations(of marker: String, in code: String) -> [Substring] {
        var found: [Substring] = []
        var rest = code[...]
        while let range = rest.range(of: marker) {
            let after = rest[range.upperBound...]
            found.append(after.drop { $0 == " " || $0 == "\n" })
            rest = after
        }
        return found
    }

    /// Whether `token` occurs in `code` other than as the start of a longer identifier (`.complete` but not `.completeUnlessOpen`).
    static func contains(token: String, in code: String) -> Bool {
        var rest = code[...]
        while let range = rest.range(of: token) {
            let next = rest[range.upperBound...].first
            if next.map({ !($0.isLetter || $0.isNumber || $0 == "_") }) ?? true { return true }
            rest = rest[range.upperBound...]
        }
        return false
    }

    /// The HealthKitSource files that query HealthKit (they import it); the background-delivery registration reads no data.
    static func healthKitQueryFiles() throws -> [(path: String, code: String)] {
        try RepositorySources.swiftFiles(in: ["Sources/HealthKitSource"])
            .filter { $0.source.split(separator: "\n").contains("import HealthKit") }
            .filter { !$0.path.hasSuffix("/HealthKitBackgroundDelivery.swift") }
            .map { ($0.path, Self.code($0.source)) }
    }

    // MARK: - HK-1

    @Test("Every HealthKit callback error goes through the lock normalization: resume(throwing:) via normalized, resume(with:) via an outcome")
    func callbackErrorsAreNormalized() throws {
        let files = try Self.healthKitQueryFiles()
        #expect(files.map(\.path).contains("Sources/HealthKitSource/HealthKitQuerying.swift"), "premise: the guard sees the query layer")
        #expect(files.map(\.path).contains("Sources/HealthKitSource/HealthKitProfileReader.swift"))
        var resumes = 0
        for file in files {
            for after in Self.continuations(of: "resume(throwing:", in: file.code) {
                resumes += 1
                #expect(
                    after.hasPrefix("Self.normalized(") || after.hasPrefix("HealthKitQuerying.normalized("),
                    "\(file.path): a callback error thrown without the lock normalization: \(after.prefix(60))"
                )
            }
            for after in Self.continuations(of: "resume(with:", in: file.code) {
                resumes += 1
                let outcome = ["outcome(", "sumOutcome(", "latestSampleOutcome("].contains { name in
                    after.hasPrefix("Self." + name) || after.hasPrefix("HealthKitQuerying." + name)
                }
                #expect(outcome, "\(file.path): a callback result passed on without the lock normalization: \(after.prefix(60))")
            }
        }
        // 14 since AgeEngine 3.7.0 (2 November 2026) removed the two blood pressure queries.
        #expect(resumes >= 13, "premise: the guard sees the queries' callbacks")
    }

    @Test("Every direct HealthKit store read is normalized: characteristics through normalizingLock or dateOfBirthOutcome, async reads rethrown through normalized")
    func storeReadsAreNormalized() throws {
        for file in try Self.healthKitQueryFiles() {
            let lines = file.code.split(separator: "\n", omittingEmptySubsequences: false)
            for (index, line) in lines.enumerated() {
                if line.contains("try store.") {
                    #expect(
                        line.contains("normalizingLock {") || line.contains("dateOfBirthOutcome {"),
                        "\(file.path), code line \(index + 1): a characteristic read outside the lock normalization"
                    )
                }
                if line.contains("try await store.") {
                    let following = lines[index..<min(lines.count, index + 4)].joined(separator: "\n")
                    #expect(following.contains("throw Self.normalized(error)"), "\(file.path), code line \(index + 1): an async store read not normalized")
                }
            }
        }
    }

    @Test("Only the query layer names errorDatabaseInaccessible: every caller matches HealthSourceError.protectedDataUnavailable")
    func onlyTheQueryLayerNamesTheRawCode() throws {
        let naming = try RepositorySources.swiftFiles(in: ["Sources", "App", "Widget", "Shared"])
            .filter { Self.code($0.source).contains("errorDatabaseInaccessible") }
            .map(\.path)
        #expect(naming == ["Sources/HealthKitSource/HealthKitQuerying.swift"])
    }

    // MARK: - PR-1

    @Test("The store directory is set to class C explicitly where it is created")
    func storeDirectoryIsClassC() throws {
        let location = try #require(
            try RepositorySources.swiftFiles(in: ["Sources/Storage"]).first { $0.path.hasSuffix("/VitalsStoreLocation.swift") }
        )
        let code = Self.code(location.source)
        #expect(code.contains("public static let storeProtection: FileProtectionType = .completeUntilFirstUserAuthentication"))
        let prepare = try #require(code.range(of: "public static func prepareStoreDirectory("))
        let body = code[prepare.upperBound...].split(separator: "}", maxSplits: 1).first ?? ""
        #expect(body.contains("setProtection(storeProtection, onDirectory: directory)"))
    }

    @Test("Class A (complete protection) is used only for the export files, which are written with it")
    func classAOnlyForExports() throws {
        let files = try RepositorySources.swiftFiles(in: ["Sources", "App", "Widget", "Shared"]).map { ($0.path, Self.code($0.source)) }
        let classA = files.filter { _, code in
            ["completeFileProtection", "FileProtectionType.complete", "NSFileProtectionComplete", "protectionKey: .complete"]
                .contains { Self.contains(token: $0, in: code) }
        }.map(\.0)
        #expect(classA == ["Sources/AppCore/Constants/AppCoreConstants+Entitlement.swift"], "class A outside the export options")
        let constants = try #require(files.first { $0.0 == "Sources/AppCore/Constants/AppCoreConstants+Entitlement.swift" }?.1)
        #expect(constants.contains("public static let exportWritingOptions: Data.WritingOptions = [.atomic, .completeFileProtection]"))

        let data = try #require(files.first { $0.0 == "App/AppEnvironment+Data.swift" }?.1)
        #expect(data.contains("try data.write(to: url, options: AppCoreConstants.DataRights.exportWritingOptions)"))
        // The app target writes the exports (the erasure service only deletes them).
        let exportWriters = files.filter { $0.0.hasPrefix("App/") && $0.1.contains("exportDirectory.appendingPathComponent") }.map(\.0)
        #expect(exportWriters == ["App/AppEnvironment+Data.swift"], "every export file is written by writeExportFile")
    }

    @Test("The protection attribute is set in one place (VitalsStoreLocation.setProtection); the diagnostics archive takes class C through it")
    func protectionSetInOnePlace() throws {
        let files = try RepositorySources.swiftFiles(in: ["Sources", "App", "Widget", "Shared"]).map { ($0.path, Self.code($0.source)) }
        #expect(files.filter { $0.1.contains("protectionKey") }.map(\.0) == ["Sources/Storage/VitalsStoreLocation.swift"])
        let constants = try #require(files.first { $0.0 == "Sources/AppCore/Constants/AppCoreConstants+Diagnostics.swift" }?.1)
        #expect(constants.contains("public static let archiveProtection: FileProtectionType = .completeUntilFirstUserAuthentication"))
        let archive = try #require(files.first { $0.0 == "Sources/AppCore/Diagnostics/DiagnosticsArchive.swift" }?.1)
        #expect(archive.contains("VitalsStoreLocation.setProtection(AppCoreConstants.Diagnostics.archiveProtection, onDirectory: directory)"))
    }
}
