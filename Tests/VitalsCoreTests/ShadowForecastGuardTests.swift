import Foundation
import Testing

/// Source guard for the LP6 shadow guarantee (docs/plans/2026-10-22-lp6-calibration-trial-protocol.md section 10): shadow
/// predictions and F0-fixed live only in the issued-forecast record, and nothing that draws or tells the person anything reads them:
/// not `SceneService`, the widget, the Field Notebook readouts or notifications. Only the record's own types, the C1 estimator, the
/// recorder that writes the block, lr-inspect and the LP6 trial analysis (developer tools, not linked into the app or widget) name
/// them. The behavioural
/// half is in SceneEngineTests (`IssuedForecastReproducibilityTests.snapshotIndependentOfShadow`: the snapshot payload is
/// byte-identical whatever the block holds) and AppCoreTests (the same through `SceneService`). Reads the sources, so it runs on
/// Linux too.
@Suite("Source: only the issued record, C1, its recorder, lr-inspect and the trial analysis name the shadow block")
struct ShadowForecastGuardTests {

    /// The identifiers of the shadow block, its C1 entries and F0-fixed.
    static let tokens = ["shadowForecasts", "ShadowForecast", "PersonalOffset", "referenceForecast", "ReferenceForecast"]

    static let allowed: Set<String> = [
        "Sources/SceneEngine/IssuedForecast.swift",
        "Sources/SceneEngine/IssuedForecast+Issue.swift",
        "Sources/SceneEngine/PersonalOffsetCalibration.swift",
        "Sources/SceneEngine/SceneConstants+PersonalOffset.swift",
        "Sources/AppCore/Scene/IssuedForecastRecorder.swift",
        "Sources/AppCore/Scene/PersonalOffsetShadow.swift",
        "Sources/InspectCore/IssuedForecastLines.swift",
        "Sources/InspectCore/ShadowForecastLines.swift",
        // The LP6 trial analysis (not linked into the app or widget, like lr-inspect): its adapters read the stored block, and its
        // synthetic participants are made the way the device makes them.
        "Sources/CalibrationTrial/TrialAdapters.swift",
        "Sources/CalibrationTrial/TrialSynthetic.swift",
    ]

    static func referencing() throws -> [String: [String]] {
        var found: [String: [String]] = [:]
        for file in try RepositorySources.swiftFiles(in: ["Sources", "App", "Widget", "Shared"]) {
            let names = tokens.filter { file.source.contains($0) }
            if !names.isEmpty { found[file.path] = names }
        }
        return found
    }

    @Test("Sources, App, Widget, Shared: the shadow block and F0-fixed are named only in the allowed files")
    func onlyAllowedFilesNameTheShadowBlock() throws {
        let found = try Self.referencing()
        let outside = found.filter { !Self.allowed.contains($0.key) }
        #expect(outside.isEmpty, "display or other code names the shadow block: \(outside)")
        #expect(found["Sources/SceneEngine/PersonalOffsetCalibration.swift"] != nil, "premise: the guard sees the estimator")
        #expect(found["Sources/AppCore/Scene/IssuedForecastRecorder.swift"] != nil, "premise: the guard sees the recorder")
    }

    @Test("The display path names none of them: SceneService, the composer and timeline, readouts, widget, rendering, notifications")
    func displayPathIsClean() throws {
        let display = try RepositorySources.swiftFiles(in: [
            "Sources/AppPresentation", "Sources/SceneRendering", "Sources/WidgetCore", "Sources/FigureRig", "Sources/Insights",
            "Sources/AppCore/Notifications", "App", "Widget", "Shared",
        ])
        #expect(!display.isEmpty)
        let scene = try RepositorySources.swiftFiles(in: ["Sources/AppCore/Scene", "Sources/SceneEngine"]).filter {
            ["SceneService.swift", "SceneComposer.swift", "SceneTimelineBuilder.swift", "SceneSnapshot.swift", "SceneSnapshotCodec.swift"]
                .contains(URL(fileURLWithPath: $0.path).lastPathComponent)
        }
        #expect(scene.count == 5, "premise: the five scene files are found: \(scene.map(\.path))")
        for file in display + scene {
            let names = Self.tokens.filter { file.source.contains($0) }
            #expect(names.isEmpty, "\(file.path) names \(names)")
        }
    }
}
