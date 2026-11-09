import Foundation
import Testing

/// Source guard for the app's background work (research BG-2, 1 November 2026; App Review guideline 2.5.4, "Multitasking apps may
/// only use background services for their intended purposes"). Reads `App/Info.plist` and the sources, so it runs on Linux too.
///
/// Two kinds of background time exist, each in one adapter: the morning refresh (`BGAppRefreshTask`, `BackgroundTaskAdapter`,
/// identifier `AppCoreConstants.Background.taskIdentifier`) and the data jobs the person starts by hand, "Import backup" and
/// "Export encrypted backup" (`BGContinuedProcessingTask` with UIKit's background-task assertion as the bridge and fallback,
/// `DataJobBackgroundAdapter`, identifiers under `AppCoreConstants.DataRights.continuedProcessingIdentifierPrefix`). Since D9
/// (8 November 2026) UIKit's background-task assertion also covers each pipeline pass that is already running when the app
/// leaves the foreground or its granted time ends (a settlement, a replay, a backfill page: task completion, the API's intended
/// purpose; `PipelineBackgroundAssertions`), so the store is never written after the app is suspended. A new background API,
/// identifier or mode changes this test, so that its purpose is written down with it (and in the review notes,
/// `docs/release/app-store-submission.md` section 9.2).
@Suite("Source: background task identifiers, modes and adapters stay in step (research BG-2, guideline 2.5.4)")
struct BackgroundTaskIdentifierGuardTests {

    static let refreshIdentifier = "com.longroad.app.refresh"
    static let dataJobPrefix = "com.longroad.app.datajob."

    static func infoPlist() throws -> [String: Any] {
        let data = try Data(contentsOf: RepositorySources.root.appendingPathComponent("App/Info.plist"))
        return try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    }

    /// The lines of `source` that are code, not comments (a line whose first characters are `//`).
    static func code(_ source: String) -> String {
        source.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// The files under App, Widget, Shared and Sources whose code (comments aside) contains `needle`.
    static func files(using needle: String) throws -> [String] {
        try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"])
            .filter { code($0.source).contains(needle) }
            .map(\.path)
    }

    @Test("Info.plist permits the refresh identifier and the data jobs' wildcard, nothing else; the only background mode is fetch")
    func permittedIdentifiersAndModes() throws {
        let plist = try Self.infoPlist()
        #expect(plist["BGTaskSchedulerPermittedIdentifiers"] as? [String] == [Self.refreshIdentifier, Self.dataJobPrefix + "*"])
        // A continued-processing task needs no background mode (Apple, "Performing long-running tasks on iOS and iPadOS");
        // `processing` would declare a BGProcessingTask the app does not have.
        #expect(plist["UIBackgroundModes"] as? [String] == ["fetch"])
    }

    @Test("The AppCore constants carry the same identifiers as Info.plist")
    func constantsMatchInfoPlist() throws {
        let sources = try RepositorySources.swiftFiles(in: ["Sources/AppCore/Constants"]).map(\.source).joined(separator: "\n")
        #expect(sources.contains("public static let taskIdentifier = \"\(Self.refreshIdentifier)\""))
        #expect(sources.contains("public static let continuedProcessingIdentifierPrefix = \"\(Self.dataJobPrefix)\""))
    }

    @Test("Each background API sits in its adapter: refresh in BackgroundTaskAdapter, the data jobs in DataJobBackgroundAdapter, the pipeline passes' assertion in PipelineBackgroundAssertions")
    func backgroundAPIsStayInTheirAdapters() throws {
        let refresh = "App/Adapters/BackgroundTaskAdapter.swift"
        let dataJobs = "App/Adapters/DataJobBackgroundAdapter.swift"
        let pipelinePasses = "App/Adapters/PipelineBackgroundAssertions.swift"
        #expect(try Self.files(using: "BGAppRefreshTaskRequest(") == [refresh])
        #expect(try Self.files(using: "BGContinuedProcessingTaskRequest(") == [dataJobs])
        #expect(try Self.files(using: ".register(forTaskWithIdentifier:") == [refresh, dataJobs])
        #expect(try Self.files(using: "beginBackgroundTask(") == [dataJobs, pipelinePasses])
        #expect(try Self.files(using: "BGProcessingTaskRequest").isEmpty, "a BGProcessingTask needs its own identifier and purpose")
        // `SystemDataCleaner` only cancels (entitlement lock, Delete All Data).
        #expect(try Self.files(using: "import BackgroundTasks") == ["App/Adapters/BackgroundTaskAdapter.swift", dataJobs, "App/Adapters/SystemDataCleaner.swift"].sorted())
    }
}
