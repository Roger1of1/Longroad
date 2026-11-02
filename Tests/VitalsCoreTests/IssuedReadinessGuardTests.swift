import Foundation
import Testing

/// Source guard for EV-1's "changes nothing the app shows": the issued-readiness record is named only by its type, its log (the
/// write and the readers), the daily report log's note about it, the scene service's one write call and lr-inspect (a developer
/// tool, not linked into the app or widget). Nothing that draws or tells the person anything reads it: not the readouts, the
/// widget, rendering, notifications, or the rest of AppCore and Insights. Reads the sources, so it runs on Linux too.
@Suite("Source: only the record, its log, the scene's write call and lr-inspect name the issued-readiness record")
struct IssuedReadinessGuardTests {

    /// The type (and `IssuedReadinessLog`) and the event kind's string.
    static let tokens = ["IssuedReadiness", "issuedReadiness"]

    static let allowed: Set<String> = [
        "Sources/Insights/Report/IssuedReadiness.swift",
        "Sources/Ingestion/Reports/IssuedReadinessLog.swift",
        "Sources/Ingestion/Reports/DailyReportLog.swift",
        "Sources/AppCore/Scene/SceneService.swift",
        "Sources/InspectCore/DataProductSection.swift",
        "Sources/InspectCore/InspectDataset.swift",
        "Sources/InspectCore/InspectStoreLoader.swift",
        "Sources/InspectCore/IssuedReadinessLines.swift",
    ]

    static func referencing() throws -> [String: [String]] {
        var found: [String: [String]] = [:]
        for file in try RepositorySources.swiftFiles(in: ["Sources", "App", "Widget", "Shared"]) {
            let names = tokens.filter { file.source.contains($0) }
            if !names.isEmpty { found[file.path] = names }
        }
        return found
    }

    @Test("Sources, App, Widget, Shared: the record is named only in the allowed files")
    func onlyAllowedFilesNameTheRecord() throws {
        let found = try Self.referencing()
        let outside = found.filter { !Self.allowed.contains($0.key) }
        #expect(outside.isEmpty, "other code names the issued-readiness record: \(outside)")
        #expect(found["Sources/Insights/Report/IssuedReadiness.swift"] != nil, "premise: the guard sees the type")
        #expect(found["Sources/AppCore/Scene/SceneService.swift"] != nil, "premise: the guard sees the scene's write")
    }

    @Test("The scene service only writes it: every code line that names it is the one `IssuedReadinessLog.markShown(` call")
    func sceneServiceOnlyWrites() throws {
        let scene = try #require(try RepositorySources.swiftFiles(in: ["Sources/AppCore/Scene"]).first {
            $0.path.hasSuffix("/SceneService.swift")
        })
        let code = scene.source.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { line in !line.hasPrefix("//") && Self.tokens.contains { line.contains($0) } }
        #expect(code == ["try await IssuedReadinessLog.markShown("], "SceneService lines: \(code)")
    }
}
