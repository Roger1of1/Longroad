import Foundation
import Testing

/// Source guard for "shadow only, off in production" (engines review E3, 8 November 2026): the shadows and the lab-only engine
/// tunings are public API in modules the app links, so without this guard their isolation rests on review alone.
///
/// - **Shadows.** RD-2's changepoint shadow (`LevelShiftShadow` on `OnlineChangepoint`), CY-1's temperature-anchored ovulation
///   detector (`TemperatureOvulationShadow`), DQ-1's Apple night quality gates (`AppleNightQualityShadow`), the Apple acute-gap
///   candidates' parts (`AppleAcuteParts`, `AppleAcuteRoute`, `AppleGateMemory`; Stage A, lab tunings), RD-1's band uncertainty
///   (`SWCBandUncertainty`, whose list `IssuedReadinessGuardTests` keeps) and the figure's daily age in phase 1 (`DailyFigureAge`,
///   `FigureAgeLevel`, `FigureAgeShadow`) are named, in every module linked into the app or the widget, only in the files listed
///   here: where they are defined and, for RD-1 and the figure's age, where they are recorded. A file in `commentOnly`
///   may mention one in a comment and nowhere else.
/// - **Lab tunings.** Outside ModelEngine (which defines them and forwards them through `EngineRunner`), production code passes
///   only `.production`: no lab preset or constructor of `AcuteTuning`, `MenstrualTuning`, `LongTermInferenceSettings` or
///   `LongTermTrendSettings`, no `.with(apple:)`, the engine driver built without arguments, and every `tuning:`, `menstrual:`,
///   `longTermInference:`, `longTermTrend:` and `levelFreezeCapDays:` argument one of the call sites listed here.
///
/// The tool targets (lr-inspect's `InspectCore`, the replay lab, the LP6 trial analysis, EV-3's scoring and their executables) are
/// not linked into the app or the widget (`Package.swift`, docs/architecture.md section 2) and are not checked. Reads the sources,
/// so it runs on Linux too.
@Suite("Source: shadows and lab tunings stay out of the app's production code")
struct ShadowIsolationGuardTests {

    /// Every module linked into the app or the widget, and the app's own folders.
    static let productionFolders = [
        "Sources/ActionEngine", "Sources/AgeEngine", "Sources/AppCore", "Sources/AppPresentation", "Sources/Experiment",
        "Sources/FigureRig", "Sources/FocusSession", "Sources/HealthKitSource", "Sources/Ingestion", "Sources/Insights",
        "Sources/ModelEngine", "Sources/SceneEngine", "Sources/SceneRendering", "Sources/Storage", "Sources/VitalsCore",
        "Sources/WhoopClient", "Sources/WidgetCore", "App", "Widget", "Shared",
    ]

    /// The tool targets, outside the app's link set.
    static let toolFolders = [
        "Sources/CalibrationTrial", "Sources/CalibrationTrialCLI", "Sources/EngineReplayCLI", "Sources/EngineReplayLab",
        "Sources/ForecastScoring", "Sources/InspectCore", "Sources/lr-inspect",
    ]

    /// One shadow: its identifiers and the production files that may name them.
    struct Shadow: Sendable {
        let name: String
        let tokens: [String]
        let allowed: Set<String>
        /// Files that may mention a token in a comment only (a doc comment pointing at the shadow).
        let commentOnly: Set<String>
    }

    static let shadows: [Shadow] = [
        Shadow(
            name: "RD-2 changepoint shadow",
            tokens: ["LevelShiftShadow", "OnlineChangepoint", "EngineParameters.LevelShift"],
            allowed: [
                "Sources/ModelEngine/LongTerm/LevelShiftShadow.swift",
                "Sources/ModelEngine/LongTerm/OnlineChangepoint.swift",
                "Sources/ModelEngine/Parameters/EngineParameters+LevelShift.swift",
            ],
            commentOnly: []
        ),
        Shadow(
            name: "CY-1 temperature-anchored ovulation shadow",
            tokens: ["TemperatureOvulationShadow"],
            allowed: [
                "Sources/ModelEngine/Menstrual/TemperatureOvulationShadow.swift",
                "Sources/ModelEngine/Menstrual/TemperatureOvulationShadow+Cycles.swift",
            ],
            commentOnly: []
        ),
        Shadow(
            name: "DQ-1 Apple night quality shadow",
            tokens: ["AppleNightQualityShadow"],
            allowed: [
                "Sources/Ingestion/AppleNight/AppleNightQualityShadow.swift",
                "Sources/Ingestion/AppleNight/AppleNightQualityShadow+Tiers.swift",
            ],
            commentOnly: [
                "Sources/Ingestion/AppleNight/AppleNightAssembler.swift",
                "Sources/VitalsCore/AppleNightQuality.swift",
            ]
        ),
        Shadow(
            name: "Apple acute-gap parts (Stage A)",
            tokens: ["AppleAcuteParts", "AppleAcuteRoute", "AppleGateMemory", "EngineParameters.AppleAcuteGap"],
            allowed: [
                "Sources/ModelEngine/Acute/AcuteTuning.swift",
                "Sources/ModelEngine/Acute/AppleAcuteParts.swift",
                "Sources/ModelEngine/Parameters/EngineParameters+AppleAcuteGap.swift",
                "Sources/ModelEngine/Runner/EngineRunner.swift",
                "Sources/ModelEngine/Runner/EngineSnapshot.swift",
            ],
            commentOnly: []
        ),
        Shadow(
            name: "RD-1 band uncertainty",
            tokens: IssuedReadinessGuardTests.shadowTokens,
            allowed: IssuedReadinessGuardTests.shadowAllowed,
            commentOnly: []
        ),
        // The figure's daily age (design note docs/plans/2026-11-10-figure-daily-age-design.md). Phase 1 (10 November 2026) kept
        // the rule, its level and its record out of everything that draws, says or notifies; phase 2 (11 November 2026, Roger's
        // "a complete version") draws and says the level, so the level (`FigureAgeLevel`) is a picture type like `StatusTier` and
        // is no longer guarded. Two guards remain. The rule is run only where the settlement records it (and the week strip's
        // backfill, which records it once): the picture and the words read the record, never a recomputation. The record is
        // named only where it is written, read for the picture, and shown.
        Shadow(
            name: "The figure's daily age rule (decided at the settlement, never recomputed for display)",
            tokens: [
                "DailyFigureAge.today", "DailyFigureAge.outcomes", "DailyFigureAge.mornings", "DailyFigureAge.Night",
                "DailyFigureAge.Parameters", "DailyFigureAge.score", "InsightsConstants.FigureAge", "FigureAgeShadowAssembler",
            ],
            allowed: [
                "Sources/Insights/Constants/InsightsConstants+FigureAge.swift",
                "Sources/Insights/FigureAge/DailyFigureAge.swift",
                "Sources/Insights/FigureAge/DailyFigureAge+Inputs.swift",
                "Sources/Insights/FigureAge/DailyFigureAge+Parameters.swift",
                "Sources/Insights/FigureAge/DailyFigureAge+Score.swift",
                "Sources/Insights/FigureAge/FigureAgeShadow.swift",
                "Sources/Ingestion/Reports/FigureAgeShadowAssembler.swift",
                "Sources/Ingestion/Reports/FigureAgeShadowLog.swift",
            ],
            commentOnly: []
        ),
        Shadow(
            name: "The figure's daily-age record (written at the settlement, read where it is drawn and shown)",
            tokens: ["FigureAgeShadow", "figureAgeShadow"],
            allowed: [
                "Sources/Insights/FigureAge/DailyFigureAge.swift",
                "Sources/Insights/FigureAge/DailyFigureAge+Score.swift",
                "Sources/Insights/FigureAge/FigureAgeShadow.swift",
                "Sources/Ingestion/Reports/FigureAgeShadowAssembler.swift",
                "Sources/Ingestion/Reports/FigureAgeShadowLog.swift",
                "Sources/Ingestion/Settlement/SettlementCoordinator.swift",
                // The picture: the current cycle's level into the scene's facts.
                "Sources/AppCore/Scene/SceneService.swift",
                // The words: Home's "Today's age" entry, its page and the week strip.
                "Sources/AppPresentation/Ports/InsightsPort.swift",
                "Sources/AppPresentation/Home/HomeReadoutsModel.swift",
                "Sources/AppPresentation/Readouts/FigureAgeReadout.swift",
                "Sources/AppPresentation/Example/ExampleDay.swift",
                "Sources/AppPresentation/Example/ExampleHome.swift",
                "App/Ports/AppEnvironment+InsightsPort.swift",
            ],
            // Doc comments that say where the level comes from.
            commentOnly: [
                "Sources/Insights/Insights.swift",
                "Sources/SceneEngine/SceneEngine.swift",
                "Sources/SceneEngine/SettlementFacts.swift",
                "Sources/AppCore/Scene/SceneInputsBuilder.swift",
            ]
        ),
    ]

    /// The lab tunings' argument labels: every code line outside ModelEngine that passes one is listed here, file by file.
    static let tuningArguments = ["tuning:", "menstrual:", "longTermInference:", "longTermTrend:", "levelFreezeCapDays:"]

    /// The call sites allowed to pass a tuning argument, as trimmed code lines. Each passes `.production`, declares a parameter
    /// whose default is `.production`, or forwards such a parameter or the production driver's own `menstrual` (itself
    /// `.production` unless a test builds the driver with another value; the app builds it without arguments, checked below).
    static let allowedTuningLines: [String: [String]] = [
        "Sources/Ingestion/CrossSource/CrossSourceRHRCheck.swift": [
            "status(days: days, restarts: restarts, tuning: .production)",
            "days: [CrossSourceRHRDay], restarts: [String], tuning: CrossSourceRHRTuning",
            "run(days: days, restarts: restarts, tuning: tuning) { last = $0 }",
            "days: [CrossSourceRHRDay], restarts: [String], tuning: CrossSourceRHRTuning = .production",
            "run(days: days, restarts: restarts, tuning: tuning) { statuses.append($0) }",
            "days: [CrossSourceRHRDay], restarts: [String], tuning: CrossSourceRHRTuning, emit: (CrossSourceRHRStatus) -> Void",
        ],
        "Sources/Ingestion/Engine/AltitudeDetector.swift": [
            "rows: [FeatureRow], profile: UserProfile, settings: AltitudeSettings, tuning: AcuteTuning = .production",
            "events(rows: rows, profile: profile, settings: settings, tuning: tuning).map(\\.index)",
            "rows: [FeatureRow], profile: UserProfile, settings: AltitudeSettings, tuning: AcuteTuning = .production",
        ],
        "Sources/Ingestion/Engine/EngineDriving.swift": [
            "var menstrual: MenstrualTuning { get }",
            "public var menstrual: MenstrualTuning { .production }",
            "public let menstrual: MenstrualTuning",
            "calibrationSimulations: Int = EngineParameters.CUSUM.calibrationSimulations, menstrual: MenstrualTuning = .production",
            "menstrual: menstrual",
            "EngineRunner.advance(&snapshot, rows: rows, at: t, menstrual: menstrual)",
            "cycle: cycle, memo: &memo, capturingAt: indices, menstrual: menstrual",
            "EngineRunner.advance(&snapshot, rows: rows, at: t, memo: &memo, menstrual: menstrual)",
        ],
    ]

    /// The tuning types whose static members other than `production` are lab presets.
    /// Since 10 November 2026 also the figure's daily age (`DailyFigureAge.Parameters`): the replay lab builds its variants from it,
    /// production passes `.production` only.
    static let tuningTypes = [
        "AcuteTuning", "MenstrualTuning", "LongTermInferenceSettings", "LongTermTrendSettings", "CrossSourceRHRTuning",
        "DailyFigureAge.Parameters",
    ]

    /// A tuning type defined outside ModelEngine builds its presets in its own file.
    static let tuningDefinitions = [
        "CrossSourceRHRTuning": "Sources/Ingestion/CrossSource/CrossSourceRHRTuning.swift",
        "DailyFigureAge.Parameters": "Sources/Insights/FigureAge/DailyFigureAge+Parameters.swift",
    ]

    // MARK: - Helpers

    static func isComment(_ line: Substring) -> Bool {
        line.trimmingCharacters(in: .whitespaces).hasPrefix("//")
    }

    /// The trimmed lines of `source` that are code, not comments.
    static func codeLines(_ source: String) -> [String] {
        source.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !isComment($0) }
            .map { $0.trimmingCharacters(in: .whitespaces) }
    }

    static func productionFiles() throws -> [(path: String, source: String)] {
        try RepositorySources.swiftFiles(in: productionFolders)
    }

    /// Production files outside ModelEngine (which defines the tunings and forwards them through `EngineRunner`).
    static func callerFiles() throws -> [(path: String, source: String)] {
        try productionFiles().filter { !$0.path.hasPrefix("Sources/ModelEngine/") }
    }

    // MARK: - Premises

    @Test("Premise: every Sources folder is either linked into the app or a tool target")
    func foldersArePartitioned() throws {
        let root = RepositorySources.root.appendingPathComponent("Sources")
        let folders = try FileManager.default.contentsOfDirectory(atPath: root.path)
            .filter { name in
                var isDirectory: ObjCBool = false
                return FileManager.default.fileExists(atPath: root.appendingPathComponent(name).path, isDirectory: &isDirectory)
                    && isDirectory.boolValue
            }
            .map { "Sources/" + $0 }
        let listed = Set(Self.productionFolders.filter { $0.hasPrefix("Sources/") } + Self.toolFolders)
        // The Linux check adds an `os` shim target and the system SQLite's module map under Sources (tools/linux-check/os-shim,
        // tools/linux-check/sqlite3-shim); neither is part of the repository.
        let found = Set(folders).subtracting(["Sources/os", "Sources/SQLite3"])
        #expect(found == listed, "a new Sources folder must be added to productionFolders or toolFolders: \(found.symmetricDifference(listed))")
        #expect(Set(Self.productionFolders).isDisjoint(with: Self.toolFolders))
    }

    // MARK: - Shadows

    @Test("Each shadow is named only where it is defined (and RD-1 where it is recorded), in every module the app links")
    func shadowsStayInTheirFiles() throws {
        let files = try Self.productionFiles()
        #expect(!files.isEmpty)
        for shadow in Self.shadows {
            var found: Set<String> = []
            for file in files where shadow.tokens.contains(where: { file.source.contains($0) }) {
                found.insert(file.path)
                if shadow.allowed.contains(file.path) { continue }
                if shadow.commentOnly.contains(file.path) {
                    let code = Self.codeLines(file.source).filter { line in shadow.tokens.contains { line.contains($0) } }
                    #expect(code.isEmpty, "\(shadow.name): \(file.path) may mention it in comments only, code lines: \(code)")
                    continue
                }
                let names = shadow.tokens.filter { file.source.contains($0) }
                Issue.record("\(shadow.name): \(file.path) names \(names); only \(shadow.allowed.sorted()) may")
            }
            // Premise: the guard sees the definition.
            let defining = shadow.allowed.filter {
                $0.hasPrefix("Sources/ModelEngine/") || $0.hasPrefix("Sources/Ingestion/AppleNight/") || $0.hasPrefix("Sources/Insights/FigureAge/")
            }
            #expect(!defining.isDisjoint(with: found), "premise: \(shadow.name)'s defining files are found")
        }
    }

    // MARK: - Lab tunings

    @Test("Outside ModelEngine no lab preset or constructor of a tuning, and no `.with(apple:)`")
    func noLabTuningOutsideTheEngine() throws {
        let files = try Self.callerFiles()
        #expect(files.contains { $0.path == "Sources/Ingestion/Engine/EngineDriving.swift" }, "premise: the driver is scanned")
        for file in files {
            for line in Self.codeLines(file.source) {
                #expect(!line.contains(".with(apple:"), "\(file.path): \(line)")
                for type in Self.tuningTypes {
                    #expect(
                        !line.contains(type + "(") || Self.tuningDefinitions[type] == file.path, "\(file.path) builds a \(type): \(line)"
                    )
                    // Every `Type.member` is `Type.production`.
                    var rest = line[...]
                    while let range = rest.range(of: type + ".") {
                        let member = rest[range.upperBound...].prefix { $0.isLetter || $0.isNumber || $0 == "_" }
                        #expect(member == "production", "\(file.path) reads \(type).\(member): \(line)")
                        rest = rest[range.upperBound...]
                    }
                }
            }
        }
    }

    @Test("Outside ModelEngine every tuning argument is one of the listed call sites")
    func tuningArgumentsAreTheListedOnes() throws {
        var seen: [String: [String]] = [:]
        for file in try Self.callerFiles() {
            let lines = Self.codeLines(file.source).filter { line in Self.tuningArguments.contains { line.contains($0) } }
            if !lines.isEmpty { seen[file.path] = lines }
        }
        #expect(seen == Self.allowedTuningLines, "tuning arguments outside ModelEngine changed: \(seen)")
    }

    @Test("The app builds the engine driver without arguments, so its menstrual handling is `.production`")
    func driverIsProduction() throws {
        var constructions: [String] = []
        for file in try Self.callerFiles() {
            for line in Self.codeLines(file.source) where line.contains("EngineRunnerDriver(") {
                constructions.append("\(file.path): \(line)")
                #expect(line.contains("EngineRunnerDriver()"), "\(file.path) builds the driver with arguments: \(line)")
            }
        }
        #expect(constructions == ["Sources/Ingestion/Engine/EngineService.swift: engine: any EngineDriving = EngineRunnerDriver(),"])
    }
}
