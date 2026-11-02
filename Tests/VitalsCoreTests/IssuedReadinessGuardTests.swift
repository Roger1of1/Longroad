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
        "Sources/InspectCore/IssuedTierScoreLines.swift",
        // RD-1 (2 November 2026): the tier probabilities live on the record and are built beside it.
        "Sources/Insights/Report/TierProbabilities.swift",
    ]

    /// RD-1's names: the band shadow (its type and event kind) and the record's tier probabilities.
    static let shadowTokens = ["SWCBandUncertainty", "bandUncertainty", "TierProbabilities", "tierProbabilities"]

    /// Where RD-1 may be named: the engine code that computes it, the engine service that records it, the record and its log, and
    /// lr-inspect. Not the scene service, the readouts, the widget, rendering, notifications or the rest of AppCore.
    static let shadowAllowed: Set<String> = [
        "Sources/ModelEngine/Baseline/SWCBandUncertainty.swift",
        "Sources/ModelEngine/Baseline/SWCBand+UncertaintyWindows.swift",
        "Sources/ModelEngine/Parameters/EngineParameters+SWCUncertainty.swift",
        "Sources/Ingestion/Engine/EngineService.swift",
        "Sources/Ingestion/Reports/IssuedReadinessLog.swift",
        "Sources/Insights/Report/IssuedReadiness.swift",
        "Sources/Insights/Report/TierProbabilities.swift",
        "Sources/InspectCore/IssuedTierScoreLines.swift",
    ]

    static func referencing(_ tokens: [String] = tokens) throws -> [String: [String]] {
        var found: [String: [String]] = [:]
        for file in try RepositorySources.swiftFiles(in: ["Sources", "App", "Widget", "Shared"]) {
            let names = tokens.filter { file.source.contains($0) }
            if !names.isEmpty { found[file.path] = names }
        }
        return found
    }

    @Test("RD-1: the band shadow and the tier probabilities are named only where they are computed, recorded and scored")
    func onlyAllowedFilesNameTheShadow() throws {
        let found = try Self.referencing(Self.shadowTokens)
        let outside = found.filter { !Self.shadowAllowed.contains($0.key) }
        #expect(outside.isEmpty, "other code names RD-1's shadow: \(outside)")
        #expect(found["Sources/ModelEngine/Baseline/SWCBandUncertainty.swift"] != nil, "premise: the guard sees the computation")
        #expect(found["Sources/Ingestion/Engine/EngineService.swift"] != nil, "premise: the guard sees the recording")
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
