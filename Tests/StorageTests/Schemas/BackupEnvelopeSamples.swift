import FocusSession
import Foundation
@testable import Storage
import VitalsCore

/// Representative backup envelopes for the schema tests (TS-5), built from the production Codable types (`ExportEnvelope`).
///
/// Together with the committed samples they reach every member of `docs/schemas/backup-envelope.schema.json` present and,
/// where optional, absent, and every value of its closed sets (`BackupEnvelopeSchemaTests.everyMemberAndValueIsExercised`
/// proves it): every observation kind, tier, context label, data quality, focus kind and end reason; age columns with and
/// without a displayed offset and left out; a running, a finished and a rated session; the App Group section absent, empty
/// and full; empty and full collections; non-finite doubles. Payloads are short stand-ins: the envelope carries them verbatim.
enum BackupEnvelopeSamples {
    /// The observation kinds this version writes and reads (`ObservationKind`, which lives in a SwiftData file:
    /// `BackupContainerSchemaTests.closedSetsMatchStorage` pins this list to it on the Mac).
    static let observationKinds = ["cycle", "sleep", "recovery", "workout", "whoopWorkout", "appleDaily", "appleNight"]
    /// `DataQuality`'s raw values (pinned on the Mac as well).
    static let dataQualities = ["complete", "partial", "unavailable"]

    static func date(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSince1970: seconds)
    }

    static func json(_ text: String) -> Data {
        Data(text.utf8)
    }

    /// A store with nothing in it yet (cold start): every table empty, no engine snapshot, no App Group section.
    static func empty() -> ExportEnvelope {
        ExportEnvelope(
            schemaVersion: 5, engineVersion: "", exportedAt: date(1_793_664_000), observations: [], settlements: [], events: [],
            journalTags: []
        )
    }

    /// An App Group section with every member absent (the source device never stored any of the keys).
    static func emptyAppState() -> ExportEnvelope {
        ExportEnvelope(
            schemaVersion: 5, engineVersion: "2.19.0", exportedAt: date(1_793_664_000.5), observations: [], settlements: [], events: [],
            journalTags: [], appState: ExportEnvelope.AppState()
        )
    }

    /// Every table with rows that between them reach every member and closed-set value. `nonFinite` adds a settlement whose
    /// doubles are NaN and ±∞ (written as the strings nan, +inf, -inf); a store cannot be expected to keep those, so the
    /// store round trip on the Mac leaves it out.
    static func full(nonFinite: Bool = true) -> ExportEnvelope {
        let observations = observationKinds.enumerated().map { index, kind in
            ExportEnvelope.Observation(
                kind: kind, externalID: "\(kind)-\(index)",
                payload: index == 0 ? Data() : json(#"{"id":"\#(kind)-\#(index)"}"#),
                observedAt: date(1_793_000_000 + Double(index) * 86_400), fetchedAt: date(1_793_050_000 + Double(index) * 86_400),
                sourceUpdatedAt: date(1_793_040_000 + Double(index) * 86_400)
            )
        }
        var settlements = [
            settlement(
                "cycle-1", tier: .go, labels: ContextLabel.allCases.map(\.rawValue).sorted(), quality: "complete",
                ageColumns: ageColumns(displayDelta: -2, ladder: json(#"{"rungs":[0,1]}"#))
            ),
            settlement("cycle-2", tier: .steady, labels: [], quality: "partial", provisional: true, ageColumns: ageColumns(displayDelta: nil, ladder: Data())),
            settlement("cycle-3", tier: .care, labels: ["TRAVEL"], quality: "unavailable", ageColumns: nil),
        ]
        if nonFinite {
            settlements.append(ExportEnvelope.Settlement(
                cycleID: "cycle-4", sleepID: "sleep-4", sourceUpdatedAt: date(1_793_300_000), settledAt: date(1_793_310_000),
                microlives: .nan, microlivesLower: -.infinity, microlivesUpper: .infinity, baselineAgeLower: 30, baselineAgeUpper: 32,
                statusTier: StatusTier.recover.rawValue, contextLabels: ["LATE", "WEEKEND"], headline: "h", advice: "a",
                dataQuality: "complete", isProvisional: false
            ))
        } else {
            settlements.append(settlement("cycle-4", tier: .recover, labels: ["LATE"], quality: "complete", ageColumns: nil))
        }
        return ExportEnvelope(
            schemaVersion: 5, engineVersion: "2.19.0", exportedAt: date(1_793_664_000.25),
            observations: observations, settlements: settlements,
            events: [
                ExportEnvelope.Event(recordedAt: date(1_793_310_001), cycleID: "cycle-1", kind: "engineRun", detail: json(#"{"rows":1}"#)),
                ExportEnvelope.Event(recordedAt: date(1_793_310_002), cycleID: "", kind: "nightSourceSwitch", detail: json(#"{"to":"appleWatch"}"#)),
                ExportEnvelope.Event(recordedAt: date(1_793_310_002), cycleID: "cycle-2", kind: "degraded", detail: Data()),
            ],
            journalTags: [
                ExportEnvelope.JournalTag(
                    cycleStart: date(1_793_000_000), cycleEnd: date(1_793_086_400), question: "Have any alcoholic drinks?",
                    answeredYes: true, notes: "one glass, \"red\""
                ),
                ExportEnvelope.JournalTag(
                    cycleStart: date(1_793_086_400), cycleEnd: date(1_793_086_400), question: "Feeling sick or ill?", answeredYes: false, notes: ""
                ),
            ],
            sceneSnapshots: [
                ExportEnvelope.SceneSnapshot(cycleID: "cycle-1", generatedAt: date(1_793_310_100), reason: "settlement", payload: json(#"{"slope":0.1}"#)),
            ],
            focusSessions: [
                // Finished, costed, rated, randomized.
                focusSession(
                    "6F9619FF-8B86-D011-B42D-00C04FC964FF", kind: .reading, end: 1_793_400_000 + 3_600, endReason: .user, tier: .go,
                    cost: true, rating: 5, arm: "walkLength=high", coverage: 0.875
                ),
                // Running: every optional member absent.
                focusSession("0E984725-C51C-4BF4-9960-E1C80E27ABA0", kind: .exercise, end: nil, endReason: nil, tier: nil, cost: false, rating: nil, arm: nil, coverage: 0),
                focusSession(
                    "1D2B3C4D-0000-4000-8000-000000000001", kind: .exercise, end: 1_793_400_000 + 1_800, endReason: .auto, tier: .recover,
                    cost: true, rating: 1, arm: nil, coverage: 1
                ),
                focusSession(
                    "1D2B3C4D-0000-4000-8000-000000000002", kind: .reading, end: 1_793_400_000 + 10_800, endReason: .timeout, tier: .care,
                    cost: true, rating: nil, arm: nil, coverage: 0.5
                ),
            ],
            experimentUnits: [
                ExportEnvelope.ExperimentUnit(
                    unitID: "6F9619FF-8B86-D011-B42D-00C04FC964FF#0", sessionID: "6F9619FF-8B86-D011-B42D-00C04FC964FF", readingIndex: 0,
                    cycleID: "cycle-1", plannedStart: date(1_793_400_000), payload: json(#"{"arm":"high"}"#), updatedAt: date(1_793_403_700)
                ),
                ExportEnvelope.ExperimentUnit(
                    unitID: "6F9619FF-8B86-D011-B42D-00C04FC964FF#1", sessionID: "6F9619FF-8B86-D011-B42D-00C04FC964FF", readingIndex: 1,
                    cycleID: "cycle-1", plannedStart: date(1_793_401_800), payload: json(#"{"arm":"low"}"#), updatedAt: date(1_793_403_700)
                ),
            ],
            appState: fullAppState()
        )
    }

    /// The representative envelopes, by name (for failure messages).
    static func all() -> [(name: String, envelope: ExportEnvelope)] {
        [("empty", empty()), ("emptyAppState", emptyAppState()), ("full", full()), ("full without non-finite", full(nonFinite: false))]
    }

    // MARK: - The committed schema version 5 sample

    /// What `docs/schemas/examples/backup.schemaVersion-5.json` must decode to (written on 2 November 2026 from this value by
    /// the archive's encoder settings, `BackupArchiveJSON`): one row in each table, the age columns, the App Group section.
    /// The sample must never be regenerated: it stands for the backups people already have.
    static func schemaVersion5Sample() -> ExportEnvelope {
        let session = "3F2504E0-4F89-41D3-9A0C-0305E82C3301"
        return ExportEnvelope(
            schemaVersion: 5, engineVersion: "2.19.0", exportedAt: date(1_793_664_123.5),
            observations: [
                ExportEnvelope.Observation(
                    kind: "appleNight", externalID: "aw-2026-11-01", payload: json(#"{"cycleID":"aw-2026-11-01"}"#),
                    observedAt: date(1_793_548_800), fetchedAt: date(1_793_581_200), sourceUpdatedAt: date(1_793_581_200)
                ),
                ExportEnvelope.Observation(
                    kind: "appleDaily", externalID: "2026-11-01", payload: json(#"{"steps":8412}"#),
                    observedAt: date(1_793_520_000), fetchedAt: date(1_793_581_200), sourceUpdatedAt: date(1_793_581_200)
                ),
            ],
            settlements: [
                ExportEnvelope.Settlement(
                    cycleID: "aw-2026-11-01", sleepID: "aw-2026-11-01-sleep", sourceUpdatedAt: date(1_793_581_200),
                    settledAt: date(1_793_581_260), microlives: 1.5, microlivesLower: -0.75, microlivesUpper: 3.25,
                    baselineAgeLower: 34, baselineAgeUpper: 38, statusTier: StatusTier.steady.rawValue, contextLabels: ["WEEKEND"],
                    headline: "Steady", advice: "A normal day", dataQuality: "complete", isProvisional: false,
                    ageColumns: ExportEnvelope.Settlement.AgeColumns(
                        ageDelta: -1.25, ageDisplayDelta: -1, ageIsCalibrating: false, ageLine: "Body age 35, about a year younger",
                        ageWeekIndex: 2_966, statusAdjustmentYears: 0.125, microlivesSleepComponent: 1, microlivesStepsComponent: 0.5,
                        microlivesIsEvaluable: true, ladderPayload: json(#"{"rungs":[]}"#), hasSleepRecord: true, watchWornYesterday: true,
                        ageEngineVersion: "3.7.0"
                    )
                ),
            ],
            events: [
                ExportEnvelope.Event(
                    recordedAt: date(1_793_581_261), cycleID: "aw-2026-11-01", kind: "engineRun", detail: json(#"{"engineVersion":"2.19.0"}"#)
                ),
            ],
            journalTags: [],
            sceneSnapshots: [
                ExportEnvelope.SceneSnapshot(
                    cycleID: "aw-2026-11-01", generatedAt: date(1_793_581_262), reason: "settlement", payload: json(#"{"slope":2}"#)
                ),
            ],
            focusSessions: [
                ExportEnvelope.FocusSession(
                    sessionID: session, kind: FocusKind.reading.rawValue, start: date(1_793_610_000), end: date(1_793_613_600),
                    endReason: EndReason.user.rawValue, statusTier: StatusTier.steady.rawValue, readingMinutes: 25, walkingMinutes: 5,
                    segmentsPayload: json("[]"), costPayload: json("{}"), selfRating: 4, experimentArm: nil, hrCoverage: 0.75
                ),
            ],
            experimentUnits: [
                ExportEnvelope.ExperimentUnit(
                    unitID: session + "#0", sessionID: session, readingIndex: 0, cycleID: "aw-2026-11-01",
                    plannedStart: date(1_793_610_000), payload: json("{}"), updatedAt: date(1_793_613_700)
                ),
            ],
            appState: ExportEnvelope.AppState(
                engineSeed: "9007199254740993",
                profileSettings: json(#"{"isRegularlyTrained":false}"#),
                preferences: json(#"{"bodyAgeOptOut":false}"#),
                experimentLifecycle: nil,
                forecastCalibration: json(#"{"lastRunAt":1793000000}"#),
                notificationReadiness: json(#"["behavior","longTerm"]"#)
            )
        )
    }

    // MARK: - The committed schema version 6 sample

    /// What `docs/schemas/examples/backup.schemaVersion-6.json` must decode to (written on 9 November 2026 from this value by the
    /// archive's encoder settings, `BackupArchiveJSON`): schema 6.0.0 changed no member, so this is the 5 sample's tables with
    /// `schemaVersion` 6 and the events a day keeps once its superseded rows are pruned (the day's last `engineRun` and
    /// `dailyReport`, and the report-shown mark). The sample must never be regenerated: it stands for the backups people have.
    static func schemaVersion6Sample() -> ExportEnvelope {
        let five = schemaVersion5Sample()
        return ExportEnvelope(
            schemaVersion: 6, engineVersion: "2.19.0", exportedAt: date(1_794_268_923.25),
            observations: five.observations, settlements: five.settlements,
            events: [
                ExportEnvelope.Event(
                    recordedAt: date(1_793_581_261), cycleID: "aw-2026-11-01", kind: "engineRun", detail: json(#"{"engineVersion":"2.19.0"}"#)
                ),
                ExportEnvelope.Event(
                    recordedAt: date(1_793_581_261.5), cycleID: "aw-2026-11-01", kind: "dailyReport", detail: json(#"{"schemaVersion":1}"#)
                ),
                ExportEnvelope.Event(
                    recordedAt: date(1_793_581_262), cycleID: "aw-2026-11-01", kind: "dailyReportShown", detail: json(#"{"displayTier":2}"#)
                ),
            ],
            journalTags: five.journalTags, sceneSnapshots: five.sceneSnapshots, focusSessions: five.focusSessions,
            experimentUnits: five.experimentUnits, appState: five.appState
        )
    }

    // MARK: - Pieces

    private static func settlement(
        _ cycleID: String, tier: StatusTier, labels: [String], quality: String, provisional: Bool = false,
        ageColumns: ExportEnvelope.Settlement.AgeColumns?
    ) -> ExportEnvelope.Settlement {
        ExportEnvelope.Settlement(
            cycleID: cycleID, sleepID: "sleep-" + cycleID, sourceUpdatedAt: date(1_793_100_000), settledAt: date(1_793_110_000.75),
            microlives: 0.5, microlivesLower: -1, microlivesUpper: 2.25, baselineAgeLower: 33.5, baselineAgeUpper: 36,
            statusTier: tier.rawValue, contextLabels: labels, headline: "Headline for " + cycleID, advice: "Advice, with a comma",
            dataQuality: quality, isProvisional: provisional, ageColumns: ageColumns
        )
    }

    private static func ageColumns(displayDelta: Int?, ladder: Data) -> ExportEnvelope.Settlement.AgeColumns {
        ExportEnvelope.Settlement.AgeColumns(
            ageDelta: -0.8, ageDisplayDelta: displayDelta, ageIsCalibrating: displayDelta == nil,
            ageLine: displayDelta == nil ? "Calibrating" : "Body age 33", ageWeekIndex: 2_965, statusAdjustmentYears: -0.375,
            microlivesSleepComponent: 0.25, microlivesStepsComponent: -0.5, microlivesIsEvaluable: displayDelta != nil,
            ladderPayload: ladder, hasSleepRecord: displayDelta != nil, watchWornYesterday: true,
            ageEngineVersion: displayDelta == nil ? "" : "3.7.0"
        )
    }

    private static func focusSession(
        _ id: String, kind: FocusKind, end: TimeInterval?, endReason: EndReason?, tier: StatusTier?, cost: Bool, rating: Int?,
        arm: String?, coverage: Double
    ) -> ExportEnvelope.FocusSession {
        ExportEnvelope.FocusSession(
            sessionID: id, kind: kind.rawValue, start: date(1_793_400_000), end: end.map(date), endReason: endReason?.rawValue,
            statusTier: tier?.rawValue, readingMinutes: 25, walkingMinutes: 5, segmentsPayload: json(#"[{"kind":"reading"}]"#),
            costPayload: cost ? json(#"{"seatedMinutes":20}"#) : nil, selfRating: rating, experimentArm: arm, hrCoverage: coverage
        )
    }

    private static func fullAppState() -> ExportEnvelope.AppState {
        ExportEnvelope.AppState(
            engineSeed: "18446744073709551615",
            profileSettings: json(#"{"isRegularlyTrained":true,"whoopHardwareChanges":[788932800]}"#),
            preferences: json(#"{"experimentEnabled":true}"#),
            experimentLifecycle: json(#"{"modes":{}}"#),
            forecastCalibration: json(#"{"lastRunAt":1766500000}"#),
            notificationReadiness: json(#"["behavior"]"#)
        )
    }
}
