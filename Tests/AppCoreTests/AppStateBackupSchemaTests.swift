import Experiment
import FocusSession
import Foundation
import Ingestion
import SceneEngine
import Storage
import Testing
import TestSupport
import VitalsCore
@testable import AppCore

/// The App Group values a backup carries, written by the production writers and captured by `AppStateBackup`, against
/// `docs/schemas/app-group-values.schema.json` (TS-5, 3 November 2026). **Mac only** (AppCore).
///
/// `AppGroupValueSchemaTests` (StorageTests) checks the schema and the committed bytes on Linux, and
/// `ExperimentLifecycleSchemaTests` and `ForecastCalibrationSchemaTests` the two CanonicalJSON writers there. Here: every value
/// as `ProfileSettings.save`, `AppPreferences.save`, `ExperimentLifecycleState.save`, `ForecastCalibrationState.save` and
/// `NotificationReadiness.save` store it and `AppStateBackup.capture` takes it validates, and together with the committed
/// samples they reach every member and closed-set value; the closed sets are the production enums; the sorted-keys samples are
/// the writers' exact bytes; every committed sample, and the values of 24 September 2026, restore through
/// `AppStateBackup.restore`.
@Suite("Export schemas: the App Group values through AppStateBackup (Mac)", .serialized)
struct AppStateBackupSchemaTests {

    private static func schema() throws -> JSONSchemaDocument {
        try ExportSchemaFiles.schema(ExportSchemaFiles.appGroupValues)
    }

    private static func date1970(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSince1970: seconds)
    }

    /// The captured members' bytes, by member name (absent members left out).
    private static func members(_ state: ExportEnvelope.AppState) -> [(member: String, data: Data)] {
        let values: [(String, Data?)] = [
            ("profileSettings", state.profileSettings), ("preferences", state.preferences),
            ("experimentLifecycle", state.experimentLifecycle), ("forecastCalibration", state.forecastCalibration),
            ("notificationReadiness", state.notificationReadiness),
        ]
        return values.compactMap { member, data in data.map { (member, $0) } }
    }

    // MARK: - Values as the writers store them

    /// Everything set: every optional member present (a figure family other than the default, which alone is written; focus
    /// taught, written only when true; the Health choice, written only when set), every
    /// rhythm tier, all three layers.
    private static func storeFull(into defaults: SharedDefaults) throws {
        ProfileSettings(
            isRegularlyTrained: true, lifeTableRegion: "JP", vo2MaxCalibration: 48.5, vo2MaxCalibrationOffset: 2.25,
            sleepRHRReferenceOverride: 52, whoopHardwareChanges: [date1970(1_790_000_000), date1970(1_760_000_000.5)], nightSource: .whoop
        ).save(to: defaults.defaults)
        AppPreferences(
            hidesAgeLine: true, selfRatingEnabled: false, defersAcuteAlertsToWhoop: true,
            rhythmOverrides: RhythmOverrides(
                go: Rhythm(readingMinutes: 50, walkingMinutes: 5), steady: Rhythm(readingMinutes: 45, walkingMinutes: 6),
                care: Rhythm(readingMinutes: 30, walkingMinutes: 8), recover: Rhythm(readingMinutes: 20, walkingMinutes: 10)
            ),
            onboardingCompleted: true, notificationChoice: .requested, experimentEnabled: false, bodyAgeOptOut: true,
            figureFamily: "woman", focusIntroduced: true, healthChoice: .requested
        ).save(to: defaults)
        try ExperimentLifecycleState(
            startedAt: date1970(1_760_000_000), modes: [.walkLength: .fixedHigh, .readingInterval: .fixedLow],
            streak: [.walkLength: 3, .readingInterval: -2], concludedAt: [.walkLength: date1970(1_790_000_000)], lastAnalyzedWeek: 2_960,
            votedThrough: [.readingInterval: date1970(1_791_000_000)], analysisTag: Experiment.analysisTag
        ).save(to: defaults)
        var parameters = ForecastParameters.initial
        parameters.theta = 0.37
        try ForecastCalibrationState(parameters: parameters, lastRunAt: date1970(1_793_000_000)).save(to: defaults)
        NotificationReadiness.save(Set(NotificationLayer.allCases), to: defaults)
    }

    /// The defaults: nothing optional, no rhythm, the other notification and Health choice and the other two modes.
    private static func storeDefaults(into defaults: SharedDefaults) throws {
        ProfileSettings(nightSource: .appleWatch).save(to: defaults.defaults)
        AppPreferences(notificationChoice: .deferred, healthChoice: .deferred).save(to: defaults)
        try ExperimentLifecycleState(modes: [.readingInterval: .randomized, .walkLength: .tableDefault]).save(to: defaults)
        try ForecastCalibrationState.initial.save(to: defaults)
        NotificationReadiness.save([], to: defaults)
    }

    /// Nothing optional at all: no night source, no notification choice, the initial lifecycle.
    private static func storeBare(into defaults: SharedDefaults) throws {
        ProfileSettings().save(to: defaults.defaults)
        AppPreferences().save(to: defaults)
        try ExperimentLifecycleState.initial.save(to: defaults)
        NotificationReadiness.save([.acute], to: defaults)
    }

    @Test("What the writers store and AppStateBackup captures validates; with the samples it reaches every member and closed-set value")
    func capturedValuesValidateAndCoverTheSchema() throws {
        let schema = try Self.schema()
        var coverage = JSONSchemaCoverage()
        for store in [Self.storeFull, Self.storeDefaults, Self.storeBare] {
            let defaults = makeDefaults()
            try store(defaults)
            let captured = AppStateBackup.capture(from: defaults)
            for (member, data) in Self.members(captured) {
                let failures = try schema.validate(JSONValue(parsing: data), at: "#/$defs/" + member, coverage: &coverage)
                #expect(failures.isEmpty, "\(member): \(failures)")
            }
        }
        let samples: [(member: String, data: Data)] = try Self.committedSamples().map { ($0.member, $0.data) }
        for (member, data) in try samples + Self.goldenValues() {
            _ = try schema.validate(JSONValue(parsing: data), at: "#/$defs/" + member, coverage: &coverage)
        }
        let uncovered = schema.uncovered(by: coverage)
        #expect(uncovered.isEmpty, "\(uncovered.joined(separator: "\n"))")
    }

    @Test("The schema's closed sets are the production ones: night sources, notification layers and choices, Health choices, rhythm tiers, factors and modes")
    func closedSetsMatchTheProductionTypes() throws {
        let schema = try Self.schema()
        func strings(_ pointer: String) throws -> [String] {
            try #require(schema.resolve(pointer)?.objectValue?["enum"]?.arrayValue, "no enum at \(pointer)").compactMap(\.stringValue)
        }
        #expect(try strings("#/$defs/profileSettings/properties/nightSource") == NightSource.allCases.map(\.rawValue))
        #expect(try strings("#/$defs/notificationReadiness/items") == NotificationLayer.allCases.map(\.rawValue))
        #expect(try Set(strings("#/$defs/preferences/properties/notificationChoice")) == [NotificationChoice.requested.rawValue, NotificationChoice.deferred.rawValue])
        #expect(try Set(strings("#/$defs/preferences/properties/healthChoice")) == [HealthChoice.requested.rawValue, HealthChoice.deferred.rawValue])
        #expect(try strings("#/$defs/experimentFactor") == ExperimentFactor.allCases.map(\.rawValue))
        #expect(try strings("#/$defs/experimentLifecycle/properties/modes/additionalProperties") == FactorMode.allCases.map(\.rawValue))
        let tiers = try #require(schema.resolve("#/$defs/preferences/properties/rhythmOverrides/properties")?.objectValue).keys
        #expect(Set(tiers) == Set(StatusTier.allCases.map { "\($0)" }))
        let layers = try #require(schema.resolve("#/$defs/notificationReadiness")?.objectValue?["maxItems"]?.numberValue)
        #expect(layers.value == Double(NotificationLayer.allCases.count))
    }

    @Test("The sorted-keys samples are the writers' exact bytes, and decode to their values")
    func sortedKeysSamplesAreTheWritersBytes() throws {
        let defaults = makeDefaults()
        let profile = ProfileSettings(isRegularlyTrained: false, vo2MaxCalibration: 46.5, vo2MaxCalibrationOffset: -1.25, nightSource: .appleWatch)
        profile.save(to: defaults.defaults)
        let preferences = AppPreferences(
            hidesAgeLine: true, selfRatingEnabled: true, defersAcuteAlertsToWhoop: false,
            rhythmOverrides: RhythmOverrides(
                steady: Rhythm(readingMinutes: 45, walkingMinutes: 5), care: Rhythm(readingMinutes: 30, walkingMinutes: 8),
                recover: Rhythm(readingMinutes: 20, walkingMinutes: 10)
            ),
            onboardingCompleted: true, notificationChoice: .deferred, experimentEnabled: true, bodyAgeOptOut: true
        )
        preferences.save(to: defaults)
        NotificationReadiness.save([.behavior, .acute], to: defaults)
        let captured = AppStateBackup.capture(from: defaults)
        #expect(captured.profileSettings == (try ExportSchemaFiles.data("examples/appGroup.profileSettings.json")))
        #expect(captured.preferences == (try ExportSchemaFiles.data("examples/appGroup.preferences.json")))
        #expect(captured.notificationReadiness == (try ExportSchemaFiles.data("examples/appGroup.notificationReadiness.json")))
        #expect(ProfileSettings.load(from: defaults.defaults) == profile && AppPreferences.load(from: defaults) == preferences)
        #expect(NotificationReadiness.load(from: defaults) == [.acute, .behavior])
        // The phase 1–3 shape: no device changes, read as none.
        let older = try JSONDecoder().decode(
            ProfileSettings.self, from: ExportSchemaFiles.data("examples/appGroup.profileSettings.beforePhase4.json")
        )
        #expect(older == ProfileSettings(isRegularlyTrained: true, lifeTableRegion: "CN", vo2MaxCalibration: 47.5))
    }

    @Test("Every committed sample and the values of 24 September 2026 restore through AppStateBackup.restore")
    func samplesRestore() throws {
        let current = try Self.committedSamples().filter { !$0.file.contains("beforePhase4") }
        let samples = Dictionary(current.map { ($0.member, $0.data) }, uniquingKeysWith: { first, _ in first })
        let latest = ExportEnvelope.AppState(
            engineSeed: "42", profileSettings: samples["profileSettings"], preferences: samples["preferences"],
            experimentLifecycle: samples["experimentLifecycle"], forecastCalibration: samples["forecastCalibration"],
            notificationReadiness: samples["notificationReadiness"]
        )
        let golden = try #require(BackupArchiveJSON.decoder().decode(
            ExportEnvelope.self, from: ExportSchemaFiles.data(ExportSchemaFiles.Sample.backupSchemaVersion4)
        ).appState)
        let older = ExportEnvelope.AppState(profileSettings: try ExportSchemaFiles.data("examples/appGroup.profileSettings.beforePhase4.json"))
        for (name, state) in [("this version", latest), ("24 September 2026", golden)] {
            let restore = AppStateBackup.restore(state, into: makeDefaults())
            let outcomes = [
                restore.engineSeed, restore.profileSettings, restore.preferences, restore.experimentLifecycle, restore.forecastCalibration,
                restore.notificationReadiness,
            ]
            #expect(outcomes.allSatisfy { $0 == .restored }, "\(name): \(outcomes)")
        }
        #expect(AppStateBackup.restore(older, into: makeDefaults()).profileSettings == .restored)
    }

    // MARK: - Samples

    /// Every committed App Group sample, by member.
    private static func committedSamples() throws -> [(member: String, file: String, data: Data)] {
        let files: [(String, String)] = [
            ("profileSettings", "examples/appGroup.profileSettings.json"),
            ("profileSettings", "examples/appGroup.profileSettings.beforePhase4.json"),
            ("preferences", "examples/appGroup.preferences.json"),
            ("experimentLifecycle", "examples/appGroup.experimentLifecycle.json"),
            ("forecastCalibration", "examples/appGroup.forecastCalibration.json"),
            ("notificationReadiness", "examples/appGroup.notificationReadiness.json"),
        ]
        return try files.map { member, file in (member, file, try ExportSchemaFiles.data(file)) }
    }

    /// The values of 24 September 2026, from the committed plaintext of the phase 4 golden vector.
    private static func goldenValues() throws -> [(member: String, data: Data)] {
        let envelope = try BackupArchiveJSON.decoder().decode(
            ExportEnvelope.self, from: ExportSchemaFiles.data(ExportSchemaFiles.Sample.backupSchemaVersion4)
        )
        return Self.members(try #require(envelope.appState))
    }
}
