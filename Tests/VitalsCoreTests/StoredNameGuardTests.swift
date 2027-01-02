import Foundation
import Testing

/// Source guard for updates (Roger, 6 December 2026: "确保以后更新的时候不会有后顾之忧", updates without worries later). An
/// update replaces the code and keeps everything the phone holds: the App Group's and the app's own defaults, the store's rows,
/// the files beside the store, the Keychain items, the widgets on the Home Screen, the notifications already scheduled. Each is
/// found again by its name. Rename one and the new version looks under the new name, finds nothing and starts over, while the
/// person's data stays under the old one: no error and no crash, only a setting gone, a history that starts again, or a widget
/// that disappears from the Home Screen.
///
/// So each such name is pinned here, with every file that writes or reads it (the app and the widget each keep a copy of some,
/// and the copies must agree).
/// - To rename one on purpose: keep reading the old name in a migration that moves the value (for the store's tables,
///   `MigrationPlan`; for defaults, read the old key once, write the new one, remove the old), then change it here in the same
///   commit.
/// - To add one: add it here in the same commit.
/// - To retire one: clear what the phones keep under it (or decide it may stay), then remove it here.
/// - A constant named like a stored name (…Key, …Kind, …Identifier, …FileName, …Prefix) that no phone keeps anything under goes
///   in `notStored`, with the reason.
///
/// Covered elsewhere: the store's schema and its migrations (`SchemaMigrationV5Tests`, the fixture stores of Xcode 26.3 and
/// 27.1); the shapes of the values a backup carries and the raw values of the store's kind columns (docs/schemas,
/// `BackupEnvelopeSchemaTests`, `AppGroupValueSchemaTests`); the background task identifiers
/// (`BackgroundTaskIdentifierGuardTests`); the engine's own degradation keys, part of its versioned and fingerprinted output.
/// This reads the sources only, so it runs on Linux too.
@Suite("Source: the names a phone keeps data under stay as shipped (update safety)")
struct StoredNameGuardTests {

    // MARK: - The names, by the files that write or read them

    /// Keys of the App Group's defaults (the app and the widget share them) and of the app's standard defaults; a name ending in
    /// "." is a prefix the rest of the key is appended to.
    static let defaultsKeys: [String: [String]] = [
        "App/Home/DrawnFigure.swift": [
            "widget.drawnFigure.", "LongroadFigureAgePreview", "LongroadDrawnFigureStill", "LongroadDrawnFigureClip",
        ],
        "App/Home/Scene/HomeStyle.swift": ["LongroadTouchHint"],
        "App/Notebook/Hub/WidgetOfferCard.swift": ["LongroadWidgetOfferClosed"],
        "Widget/WidgetStoreAccess.swift": ["LongroadFigureAgePreview"],
        "Widget/DrawnFigure/DrawnFigureWidget.swift": ["LongroadDrawnFigureStill"],
        "Widget/DrawnFigure/DrawnFigureDiagnostic.swift": ["LongroadDrawnFigureClip"],
        "Widget/DrawnFigure/DrawnFilmDiagnostic.swift": ["LongroadDrawnFigureClip"],
        "Widget/DrawnFigure/TouchTestWidget.swift": ["LongroadTouchKinds"],
        "Sources/AppCore/Constants/AppCoreConstants.swift": [
            "scene.reloadBudget", "scene.widgetLastReload", "scene.heartRateBaseline", "scene.activityRecognition",
            "notification.acuteBudget", "scene.degradationLedger",
        ],
        "Sources/AppCore/Constants/AppCoreConstants+Action.swift": ["action.triggerCalibration", "action.weeklyCache"],
        "Sources/AppCore/Constants/AppCoreConstants+Diagnostics.swift": ["diagnostics.backgroundRefresh", "diagnostics.observerDeliveries"],
        "Sources/AppCore/Constants/AppCoreConstants+Entitlement.swift": [
            "entitlement.access", "entitlement.highWaterMark", "entitlement.lockedSince", "dataRights.pendingErasure", "install.marker",
        ],
        "Sources/AppCore/Constants/AppCoreConstants+ExperimentData.swift": ["experiment.lifecycle"],
        "Sources/AppCore/Constants/AppCoreConstants+ForecastCalibration.swift": ["forecast.calibration"],
        "Sources/AppCore/Constants/AppCoreConstants+Notification.swift": ["notification.readiness", "notification.weeklyPending"],
        "Sources/AppCore/Constants/AppCoreConstants+Pipeline.swift": ["pipeline.followUpsDone"],
        "Sources/AppCore/Constants/AppCoreConstants+Reports.swift": ["insights.historyCheckedVersions"],
        "Sources/AppCore/Constants/AppCoreConstants+Screen.swift": ["app.preferences", "app.ratingPromptDismissals"],
        "Sources/AppCore/Constants/AppCoreConstants+WeeklyJobs.swift": ["weeklyJobs.lastWeek.", "weeklyJobs.eventPrune.examinedBefore"],
        "Sources/Ingestion/Engine/EngineSeed.swift": ["engine.seed"],
        "Sources/Ingestion/Profile/ProfileSettings.swift": ["profile.settings"],
        "Sources/Ingestion/Whoop/UserDefaultsRequestBudgetStore.swift": ["whoop.requestBudget"],
        "Sources/Ingestion/Whoop/UserDefaultsWhoopTrafficStore.swift": ["whoop.traffic"],
        "Sources/WidgetCore/EntitlementAccess.swift": ["entitlement.access"],
        "Sources/WidgetCore/WidgetCoreConstants.swift": ["widget.ageLineUntil", "app.preferences", "widget.freshPicture", "widget.tap"],
    ]

    /// The event log's kinds (`EventLogEntry.kind`): the readers fetch a history by its kind, so a renamed kind starts that
    /// history again and leaves the old rows unread. The tools that read a backup or a store (CalibrationTrial, InspectCore)
    /// keep copies.
    static let eventKinds: [String: [String]] = [
        "Sources/Storage/EventLogEntry.swift": ["degraded", "nightSourceSwitch"],
        "Sources/AppCore/Constants/AppCoreConstants.swift": ["sceneReload"],
        "Sources/AppCore/Constants/AppCoreConstants+Action.swift": [
            "actionDecision", "actionAdoption", "actionTriggerCalibration", "actionFeedback",
        ],
        "Sources/AppCore/Constants/AppCoreConstants+ExperimentData.swift": ["experimentAnalysis", "experimentLifecycle", "segmentPrompt"],
        "Sources/AppCore/Constants/AppCoreConstants+Notification.swift": [
            "notificationSent", "notificationScheduled", "notificationRevised", "notificationUpdated", "notificationFeedback",
        ],
        "Sources/AppCore/Insights/WellnessExportFile.swift": ["wellnessExport"],
        "Sources/Ingestion/Age/ActivityEquivalentsEvent.swift": ["activityEquivalents"],
        "Sources/Ingestion/Age/AgeService.swift": ["ageWeekly"],
        "Sources/Ingestion/Backfill/BackfillService.swift": ["backfill"],
        "Sources/Ingestion/CrossSource/CrossSourceRHRCheck.swift": ["crossSourceRHR"],
        "Sources/Ingestion/Engine/EngineService.swift": [
            "engineRun", "finding", "engineReplay", "discountReselection", "bandUncertainty",
        ],
        "Sources/Ingestion/Settlement/SettlementCoordinator.swift": ["catchUp", "settlement"],
        "Sources/Insights/Associations/BehaviorAssociationRun.swift": ["behaviorAssociations"],
        "Sources/Insights/CheckIn/FeelAgreementReport.swift": ["feelAgreement"],
        "Sources/Insights/CheckIn/FeelCheckIn+Event.swift": ["feelCheckIn"],
        "Sources/Insights/Digest/WeeklyDigest+Event.swift": ["weeklyDigest"],
        "Sources/Insights/FigureAge/FigureAgeShadow.swift": ["figureAgeShadow"],
        "Sources/Insights/Report/DailyReport+Copy.swift": ["dailyReport"],
        "Sources/Insights/Report/IssuedReadiness.swift": ["issuedReadiness"],
        "Sources/Insights/Report/ReportShown.swift": ["dailyReportShown"],
        "Sources/SceneEngine/ForecastCalibrationRun.swift": ["forecastCalibration"],
        "Sources/SceneEngine/ForecastLabel.swift": ["forecastLabel", "forecastCheckInLabel"],
        "Sources/SceneEngine/ForecastScorecard.swift": ["forecastScorecard"],
        "Sources/SceneEngine/IssuedForecast+SleepHistory.swift": ["issuedForecastSleepHistory"],
        "Sources/SceneEngine/IssuedForecast.swift": ["issuedForecast"],
        "Sources/VitalsCore/UserStateTagChange.swift": ["userStateTag"],
        "Sources/CalibrationTrial/TrialAdapters.swift": ["nightSourceSwitch"],
        "Sources/InspectCore/InspectStoreLoader.swift": ["experimentAnalysis"],
    ]

    /// Other names inside the store: the engine state's feature keys (`EngineStateRecord.featureKey`, a name ending in "." is a
    /// prefix), the keys the readers look for inside `degraded` and `actionAdoption` events, and the prefixes of made-up cycle
    /// IDs. The trial reader's "cycle" is `ObservationKind.cycle` as it reads a backup.
    static let storeNames: [String: [String]] = [
        "Sources/Storage/EngineState.swift": ["_snapshot", "_whoopReauth"],
        "Sources/Storage/EngineStateRecordV4.swift": ["_snapshot", "_whoopReauth"],
        "Sources/Ingestion/Age/AgeService.swift": ["_ageLag", "_bodyShape", "_ageWeekly"],
        "Sources/Ingestion/Backfill/BackfillService.swift": ["_backfill"],
        "Sources/Ingestion/Engine/CalibrationMemoStore.swift": ["_calibrationMemo"],
        "Sources/Ingestion/Engine/EngineCheckpointPolicy.swift": ["_checkpoint."],
        "Sources/Ingestion/Engine/EngineService.swift": ["_holidayTable", "_userStateTags"],
        "Sources/Storage/EventLogEntry.swift": ["whoop.needsReauthorization"],
        "Sources/AppCore/Constants/AppCoreConstants.swift": ["sceneReload.budgetExceeded", "scene.refreshFailed", "scene.baselineUnavailable"],
        "Sources/AppCore/Actions/ActionAdoptionAttempt.swift": ["readFailed", "inputPending", "deferralExpired"],
        "Sources/ModelEngine/Runner/Degradation.swift": ["cusum.secondaryGateUnassessable", "menstrual.gatedByStatus"],
        "Sources/InspectCore/EngineReplaySection.swift": ["cusum.secondaryGateUnassessable"],
        "Sources/VitalsCore/AppleNightRecord.swift": ["aw-"],
        "Sources/Ingestion/Engine/FeatureRowBuilder.swift": ["missing-"],
        "Sources/CalibrationTrial/TrialExportReader.swift": ["cycle"],
    ]

    /// The App Group (the app's and the widget's entitlements name it too), the files and folders in it, the MetricKit archive's
    /// own key, the marker a wellness export is told apart by when it comes back to the import, and the Keychain items.
    static let filesAndKeychain: [String: [String]] = [
        "Sources/Storage/VitalsSchema.swift": ["group.com.longroad.app"],
        "App/Longroad.entitlements": ["group.com.longroad.app"],
        "Widget/LongroadWidget.entitlements": ["group.com.longroad.app"],
        "Sources/Storage/VitalsStoreLocation.swift": ["VitalsStore", "default.store", "schema-version"],
        "Sources/Storage/VitalsStoreCompaction.swift": ["compact-pending"],
        "Sources/AppCore/Constants/AppCoreConstants+Diagnostics.swift": ["Diagnostics"],
        "Sources/AppCore/Diagnostics/MetricKitEnergy.swift": ["longroadEnergy"],
        "App/Home/DrawnFigure.swift": ["drawn-figure-stopwatch.json", "drawn-figure-life.", ".receipt.json"],
        "Widget/DrawnFigure/DrawnFigureStopwatchLog.swift": ["drawn-figure-stopwatch.json"],
        "Widget/DrawnFigure/DrawnFigureRecords.swift": ["drawn-figure-life.", ".receipt.json"],
        "Sources/AppCore/Insights/WellnessExportFile.swift": ["wellness-export-"],
        "Sources/WhoopClient/KeychainCredentialStore.swift": ["com.longroad.app.whoop", "client_id", "client_secret", "tokens"],
    ]

    /// What the system keeps for the app: the widgets' kinds (a placed widget whose kind is gone leaves the Home Screen; the
    /// app reloads them by the same names) and the prefixes of scheduled notifications' identifiers and of their actions (the
    /// new version replaces or cancels the old ones by them).
    static let systemNames: [String: [String]] = [
        "Widget/SceneWidget.swift": ["com.longroad.app.widget.scene"],
        "Widget/DrawnFigure/DrawnFigureWidget.swift": ["com.longroad.app.widget.drawn-prototype"],
        "Widget/DrawnFigure/TouchTestWidget.swift": ["com.longroad.app.widget.words-test"],
        "App/Home/DrawnFigure.swift": ["com.longroad.app.widget.drawn-prototype", "com.longroad.app.widget.words-test"],
        "Sources/AppCore/Constants/AppCoreConstants+Notification.swift": ["acute.", "weekly.", "notification.walk.rate."],
        "Sources/AppCore/Constants/AppCoreConstants.swift": ["focus.walk."],
    ]

    /// Constants named like a stored name that no phone keeps anything under, with the reason.
    static let notStored: [String: String] = [
        "drawn-clips": "the name of a table in the widget's bundle (WidgetCore's DrawnFigureClips)",
        "drawn-film": "the name of a table in the widget's bundle (WidgetCore's DrawnFilm)",
        "settings.rhythm.stepperKey": "an accessibility identifier for the UI tests",
        "scene.figureReach.": "an accessibility identifier for the UI tests",
        "lab.": "an accessibility identifier for the UI tests",
        "Longroad-": "the start of a backup file's name on the share sheet; no reader goes by a file's name",
        "export.disclaimer": "a copy key in a wellness export's notes; the export's own schema covers the file",
        "com.longroad.app.example": "the example Home's prompt memory domain, never written (ExampleHome.defaultsSuiteName)",
        "- Selected cell id: `": "a line of a replay report (EngineReplayLab)",
        "com.apple.health.": "the start of Apple's source bundle identifiers as HealthKit reports them; not a name Longroad chose",
        "com.whoop.": "the start of WHOOP's source bundle identifiers as HealthKit reports them; not a name Longroad chose",
        "com.longroad.app.refresh": "a background task identifier: BackgroundTaskIdentifierGuardTests pins it with Info.plist",
        "com.longroad.app.datajob.": "a background task identifier: BackgroundTaskIdentifierGuardTests pins it with Info.plist",
    ]

    /// Every table above, merged: a file and the names it must keep.
    static func pinned() -> [String: Set<String>] {
        let tables: [[String: [String]]] = [defaultsKeys, eventKinds, storeNames, filesAndKeychain, systemNames]
        var merged: [String: Set<String>] = [:]
        for table in tables {
            for (file, names) in table {
                merged[file, default: []].formUnion(names)
            }
        }
        return merged
    }

    /// The lines of `source` that are code, not comments (a line whose first characters are `//`).
    static func code(_ source: String) -> String {
        source.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// What a file must contain for `name` to count as still there: the string literal in Swift code, the plist string in an
    /// entitlements file.
    static func spelled(_ name: String, in path: String) -> String {
        path.hasSuffix(".swift") ? "\"\(name)\"" : "<string>\(name)</string>"
    }

    static let migrationAdvice: String = "A phone keeps data under this name: an update that renames it leaves that data behind. "
        + "Renamed? Move the value in a migration, then change StoredNameGuardTests. Moved to another file? Change the file there. "
        + "Retired? Clear what phones keep under it (or decide it may stay), then remove it there."

    // MARK: - The tests

    @Test("Each pinned name is still written where it was, in every file that keeps a copy")
    func pinnedNamesStayPut() throws {
        let pinned = Self.pinned()
        let count: Int = pinned.values.reduce(0) { $0 + $1.count }
        #expect(count > 100, "the tables hold only \(count) names")
        for (file, names) in pinned.sorted(by: { $0.key < $1.key }) {
            let url = RepositorySources.root.appendingPathComponent(file)
            guard let source = try? String(contentsOf: url, encoding: .utf8) else {
                Issue.record("\(file) is gone, and it names \(names.sorted()). \(Self.migrationAdvice)")
                continue
            }
            let text = file.hasSuffix(".swift") ? Self.code(source) : source
            for name in names.sorted() where !text.contains(Self.spelled(name, in: file)) {
                Issue.record("\(file) no longer has \(Self.spelled(name, in: file)). \(Self.migrationAdvice)")
            }
        }
    }

    @Test("Every constant named like a stored name is pinned, or said not to be stored")
    func storedNamesArePinned() throws {
        let declaration = try NSRegularExpression(
            pattern: #"static\s+(?:let|var)\s+(\w+)\s*(?::\s*String)?\s*=\s*"([^"\\\n]*)""#
        )
        let storedLooking = try NSRegularExpression(
            pattern: "(key|kind|identifier|filename|directoryname|prefix|suitename|service|account)", options: [.caseInsensitive]
        )
        let pinned = Self.pinned()
        var found = 0
        for file in try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"]) {
            let code = Self.code(file.source) as NSString
            for match in declaration.matches(in: code as String, range: NSRange(location: 0, length: code.length)) {
                let constant = code.substring(with: match.range(at: 1))
                let value = code.substring(with: match.range(at: 2))
                guard storedLooking.firstMatch(in: constant, range: NSRange(location: 0, length: (constant as NSString).length)) != nil
                else { continue }
                found += 1
                if Self.notStored[value] != nil || pinned[file.path]?.contains(value) == true { continue }
                let message: String = "\(file.path): \(constant) = \"\(value)\" looks like a name a phone keeps data under, "
                    + "and StoredNameGuardTests does not have it there. Kept on a phone? Add it to a table (and from then on never "
                    + "rename it without a migration). Not kept? Add it to notStored with the reason."
                Issue.record(Comment(rawValue: message))
            }
        }
        // 138 on 6 December 2026: the search still finds the constants (a broken pattern would pass every file).
        #expect(found > 120, "the search found only \(found) constants named like stored names")
    }

    @Test("No name is both pinned and said not to be stored")
    func tablesAgree() {
        let pinnedNames = Self.pinned().values.reduce(into: Set<String>()) { $0.formUnion($1) }
        #expect(pinnedNames.intersection(Self.notStored.keys).isEmpty)
    }
}
