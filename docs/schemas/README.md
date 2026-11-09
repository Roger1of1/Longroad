# Export and backup formats

What a person's data leaves the phone in, as Longroad-owned, machine-checked contracts (research recommendation 21, TS-5,
[2026-11-01 report](../research/2026-11-01-backend-and-prediction-research.md); 2 November 2026). A test fails when a change
would break an old backup or export, and anyone can read here exactly what a file contains. The JSON documents have JSON
Schemas (draft 2020-12); the CSV tables have column contracts; the binary container is described below.

## What leaves the phone

| File | When | Inside | Contract |
|---|---|---|---|
| `Longroad-<yyyyMMdd>.lrbackup` | The person taps Export encrypted backup (Settings, Data); never automatically | The encrypted container (below) around the backup envelope: the whole store and the App Group settings that travel | [backup-envelope.schema.json](backup-envelope.schema.json); inside it [observation-payloads.schema.json](observation-payloads.schema.json) and [app-group-values.schema.json](app-group-values.schema.json) |
| `Longroad-Wellness-<audience>-<yyyyMMdd>.lrbackup` | For a doctor, a coach or the person (`InsightsPort.exportWellness`); no screen offers it yet, so no such file exists | The same container and envelope, with one event whose detail is the wellness export; the backup import refuses it | [wellness-export.schema.json](wellness-export.schema.json), its CSV: [wellness-export-csv.md](wellness-export-csv.md) |
| The redacted diagnostics report | The person taps Share diagnostics (Settings, Data) | English Markdown text through the share sheet: counts, versions, local days, no health readings, identifiers or free text (`DiagnosticsReportBuilder`, `DiagnosticsRedactor`) | None, by choice: it is written for a person to read, no program reads it back, and its sections change with the operations they describe |

Read by the app but written by someone else: WHOOP's `journal_entries.csv` ([journal-entries-csv.md](journal-entries-csv.md)),
whose answers then travel in every backup.

Never leaves the phone: the SwiftData store itself (excluded from iCloud backup; the encrypted backup is the only way out), the
MetricKit archive (`Diagnostics/`, device-only and excluded from backups), the App Group keys `AppStateBackup` leaves out, and
the WHOOP tokens in the Keychain.

Both `.lrbackup` files are made only on the person's tap and written with Data Protection class A for the share sheet; the app
uploads nothing.

## The encrypted container

`VitalsExport` (Sources/Storage/VitalsExport.swift), format version 1:

| Offset | Length | Content |
|---|---|---|
| 0 | 1 | Format version, `0x01` (`VitalsExport.formatVersion`); a reader refuses any other value |
| 1 | 4 | PBKDF2 iterations, big-endian unsigned; 600,000 when the app writes (`defaultIterations`); a reader refuses 0 and more than 10,000,000 |
| 5 | 32 | Salt, random per file |
| 37 | 12 | AES-GCM nonce, random per file |
| 49 | n | AES-256-GCM ciphertext of the envelope's UTF-8 JSON (n = the plaintext's length) |
| 49 + n | 16 | AES-GCM tag |

The key is PBKDF2-HMAC-SHA256 over the passphrase in Unicode NFC (32 bytes); the 49-byte header is the additional authenticated
data, so a changed header byte fails like a wrong passphrase. A new backup's passphrase has at least 8 characters (Settings);
an import takes any non-empty one. `BackupContainerSchemaTests` opens and seals containers by this table, independently of
`VitalsExport`.

## Nesting

```
.lrbackup container
└── backup envelope (JSON, backup-envelope.schema.json)
    ├── tables of rows; their opaque members are base64 bytes:
    │   ├── observations[].payload     the record's JSON (VitalsCore type per kind; plain JSONEncoder;
    │   │                              observation-payloads.schema.json)
    │   ├── settlements[].ageColumns.ladderPayload   the position ladder (sorted-keys JSONEncoder)
    │   ├── events[].detail            the event's JSON (per kind, the writer's coder)
    │   ├── sceneSnapshots[].payload   SceneEngine.SceneSnapshot (CanonicalJSON)
    │   ├── focusSessions[].segmentsPayload, costPayload   (CanonicalJSON)
    │   └── experimentUnits[].payload  Experiment.ExperimentUnit (CanonicalJSON)
    ├── appState: six App Group values, each its own bytes (app-group-values.schema.json; the seed is text)
    └── for a wellness export: events[0].detail = the wellness export (wellness-export.schema.json)
        └── csv: the daily table (wellness-export-csv.md)
```

The envelope's schema stops at the base64 members: the envelope carries those bytes verbatim and the importer never parses
them. Since 3 November 2026 two of the nested payloads have schemas of their own, one definition per kind or member, each
validated against the production writer: [observation-payloads.schema.json](observation-payloads.schema.json) (the seven
observation kinds, `#/$defs/<kind>`) and [app-group-values.schema.json](app-group-values.schema.json) (the five App Group values
held as bytes, `#/$defs/<member>`). The kind or the member name says which definition applies; each document's root accepts any
of them. The other payloads (the ladder, event details, scene snapshots, focus segments and cost, experiment units) are
described by name only (see "Not covered").

| Payload | Coder | Dates | Schema |
|---|---|---|---|
| `observations[].payload` | `VitalsStore`'s plain `JSONEncoder` (member order unspecified) | seconds since **2001** | `observation-payloads.schema.json#/$defs/<kind>` |
| `appState.profileSettings` | sorted-keys `JSONEncoder` (`ProfileSettings.save`) | seconds since **2001** | `app-group-values.schema.json#/$defs/profileSettings` |
| `appState.preferences` | sorted-keys `JSONEncoder` (`AppPreferences.save`) | none | `…#/$defs/preferences` |
| `appState.experimentLifecycle` | `ExperimentCodec` (`CanonicalJSON`) | seconds since **1970** | `…#/$defs/experimentLifecycle` |
| `appState.forecastCalibration` | `CanonicalJSON` | seconds since **1970** | `…#/$defs/forecastCalibration` |
| `appState.notificationReadiness` | plain `JSONEncoder` of a sorted array | none | `…#/$defs/notificationReadiness` |
| `appState.engineSeed` | text in the envelope itself | none | `backup-envelope.schema.json` |

## Conventions

The descriptions follow the conventions IEEE 1752.1 (Open mHealth) asks of a health data schema: each value states its time
frame, its unit and, where it summarizes, its descriptive statistic.

- **Instants** are JSON numbers of seconds, with a fraction when there is one, and carry no time zone. The envelope and every
  `CanonicalJSON` document (the wellness export, scene snapshots, focus segments and cost, experiment units and lifecycle, the
  forecast calibration) count from 1970-01-01T00:00:00Z. Payloads written by a plain `JSONEncoder` (observations, most event
  details, the profile settings) count from 2001-01-01T00:00:00Z, Foundation's default. Each member's description says which.
- **Local days** are `{year, month, day}` (`LocalDay`) in the cycle's own time zone, or `YYYY-MM-DD` in the CSV.
- **Units** are storage units (`MetricUnit`: SI and the specification's units); a reader converts for display. The CSV
  contract lists each metric's unit; settlement values are in microlives and years.
- **Descriptive statistics**: a month's median and type 7 quartiles of its daily values, coverage as the share of days with a
  value, trends as a change with its 90% interval, missing days left missing.
- **Integers and numbers.** `integer` members are Swift `Int`s; `number` members are binary64 doubles, which an encoder writes
  without a fraction when they are whole (`31`, not `31.0`). In a backup a non-finite double is one of the strings `+inf`,
  `-inf`, `nan`, so one bad value never stops a backup. 64-bit identifiers that must keep every bit (the engine seed) are
  decimal strings.
- **Optional members are absent, never `null`.** No document the app writes contains `null`.
- **No non-finite number in a `CanonicalJSON` document**: its encoder refuses NaN and ±∞. The wellness export leaves such a
  value out (3 November 2026): a non-finite daily value is a missing day, a statistic or coverage that is not finite is
  absent, and a trend statement with one is left out, as the CSV leaves the cell empty.
- **Member order** is unspecified in a backup (it changes from run to run) and sorted in a `CanonicalJSON` document. Readers
  must not depend on it.

## `additionalProperties`: closed, on purpose

Every object in the two schemas has `additionalProperties: false` (the validator refuses an object schema that leaves it
undecided). Forward compatibility does not come from the schema but from the readers: the app's decoders ignore members they do
not know, and every member added after the first files is optional, so an older app reads a newer file's known members, and a
newer app reads every older file. The schema's job is the other direction: to describe exactly what this version writes, so
that a renamed or dropped member, or a member added without a decision, fails a test instead of silently changing the format.
A file written by a later version may therefore fail this version's schema; validate a file against the schema of the version
that wrote it (the `$id` ends with the version).

The `$id`s are URNs (`urn:longroad:schema:backup-envelope:6`, `urn:longroad:schema:wellness-export:1`,
`urn:longroad:schema:observation-payloads:6`, `urn:longroad:schema:app-group-values:6`): identifiers, not locations; the files
live here. The two payload schemas carry the backup envelope's `schemaVersion`, the version they travel in.

The payload schemas follow the same rule with one addition: a member an older writer wrote and this one no longer does is listed
as legacy and optional (only `e0` in the forecast parameters, written before SceneEngine 3.4.0 and ignored on read), so that the
values in older backups still validate.

## Versions

- **Container**: format version byte 1 since the first backup.
- **Backup envelope**: `schemaVersion` is the store schema's major (1 to 6 have been written; 6 since 9 November 2026), not a
  version of the JSON shape. The shape grew without a version change: `sceneSnapshots` and `focusSessions` (phase 3),
  `experimentUnits` (phase 4, 4.0.0), `appState` (phase 4 close), `settlements[].ageColumns` (29 October 2026); 4 to 5 and 5
  to 6 changed nothing in the JSON. The schema's `schemaVersion` maximum is the current major, so a new store major fails the
  tests until the schema follows. The two payload schemas' `$id`s carry the same number.
- **Wellness export**: `formatVersion` 1, which the envelope's marker `wellness-export-v1` repeats. A later format version takes
  the marker `wellness-export-v<n>`: the backup import refuses every marker that starts with `wellness-export-`, and any
  envelope with a `wellnessExport` event, since 3 November 2026 (`WellnessExportFile.isAnyWellnessExport`), so no build from
  then on imports a later export as a backup; `WellnessExportFile.decode` reads only the version it knows.

## Samples

[examples/](examples/) holds one sample per version the app has written, and the tests decode each to exactly the value it was
written from and validate it:

| Sample | What it is |
|---|---|
| `backup.schemaVersion-1.json` | The plaintext of the phase 1 golden vector (`GoldenVector`), as the Mac wrote it: four tables, no later member |
| `backup.schemaVersion-4.json` | The plaintext of the phase 4 golden vector (`GoldenVectorAppState`, 24 September 2026): seven tables and `appState` |
| `backup.schemaVersion-5.json` | The schema 5.0.0 writer (2 November 2026): a row in every table but the journal tags (empty, as for an Apple Watch user), `ageColumns`, `appState` with one member absent |
| `backup.schemaVersion-6.json` | The current writer (9 November 2026, schema 6.0.0: indexes only, the same members): the 5 sample's tables with the events a day keeps once superseded rows are pruned (its last `engineRun` and `dailyReport`, and the report-shown mark) |
| `wellness-export.formatVersion-1.json` | A doctor's wellness export of three days across two months |
| `payload.<kind>.json` | One observation payload per stored kind (cycle, sleep, recovery, whoopWorkout, appleDaily, appleNight) as this version writes it (3 November 2026) |
| `payload.appleDaily.beforePhase4.json`, `payload.appleNight.beforeHK4.json` | The older shapes of the two kinds that grew: an Apple day before its resting heart rate (phase 4) and supplementary fields (phase 7), an Apple night before its quality record (HK-4, 1 November 2026) |
| `appGroup.<member>.json` | One App Group value per member as this version's writers store it (3 November 2026) |
| `appGroup.profileSettings.beforePhase4.json` | Profile settings in the shape written before phase 4 (no `whoopHardwareChanges`); constructed, since no such bytes were kept |

The App Group values the app wrote on 24 September 2026 are inside `backup.schemaVersion-4.json` (the golden vector's real
bytes); the tests validate them too. The payloads inside the backup samples are stand-ins, so only those golden App Group
values among them are validated against the payload schemas.

They are exactly the bytes an encoder wrote, without whitespace (`python3 -m json.tool <file>` shows them indented); the
observation payloads with their members sorted, so the files are stable (the store writes them in an unspecified order), and the
`CanonicalJSON` App Group values byte for byte as their writer writes them (a test checks it). The backup samples' base64
payloads are short stand-ins, since the envelope carries payloads verbatim. A sample is never edited or regenerated: it
stands for the files people already have. A new version adds a new sample.

## Changing a format

1. **Additive only.** Add optional members; never rename, remove or retype a member, and never change a closed-set value
   (an enum's raw value, a CSV column's name or unit). A new closed-set value (an observation kind, a context label, a metric)
   is an addition, but this version's schema lists the values, so it changes in the same commit.
2. **Same commit**: the schema, the representative values in the tests (the coverage test names what they no longer reach), a
   new sample when a version changes, the `CHANGELOG.md` entry, and `docs/progress.md`.
3. **Versions**: a new store major raises `schemaVersion`'s maximum; a wellness export that an older reader could not read
   takes `formatVersion` 2 and a new marker; a different container takes a new format version byte, with the old one still
   read.
4. Every committed sample must keep decoding to its value: that is the backward-compatibility test.

## The tests

| Test | Target | Runs on | Checks |
|---|---|---|---|
| `JSONSchemaValidatorTests` | StorageTests | Linux and Mac | The strict JSON parser and the validator, keyword by keyword; unknown keywords refused |
| `BackupEnvelopeSchemaTests` | StorageTests | Linux and Mac | Representative envelopes validate; every member and closed-set value exercised; closed sets equal the production enums; samples decode and validate; breaking changes rejected |
| `BackupContainerSchemaTests` | StorageTests | Mac only (CryptoKit, SwiftData) | `VitalsExport.encrypt` writes the replicated settings' JSON; `decrypt` reads every sample; golden vectors equal the samples; the container layout; a real store's export validates; `ObservationKind`, `DataQuality` and the store major |
| `WellnessExportSchemaTests` | InsightsTests | Linux and Mac | The builder's exports for every audience and hand-built ones covering every case validate; closed sets; the sample; the CSV contract against `MetricID` and `MetricStyleCatalog` and the builder's CSV |
| `ExportFormatContractTests` | AppCoreTests | Mac only (AppCore) | `WellnessExportFile` and its envelope validate; its constants; the sample through the real type; the journal CSV table and example against the parser |
| `ObservationPayloadSchemaTests` | StorageTests | Linux and Mac | Every kind's representative records through the store's coder validate; every member and closed-set value exercised; `ScoreState`, `WorkoutSource`, `WorkoutActivityKind` and the envelope's kinds; samples decode, validate and round-trip; dates since 2001; breaking changes rejected |
| `ObservationPayloadStoreTests` | StorageTests | Mac only (SwiftData) | What a real store writes through `ingest` and `exportEnvelope` validates and decodes to its record; every sample survives an import and export verbatim |
| `AppGroupValueSchemaTests` | StorageTests | Linux and Mac | The App Group schema; the values of 24 September 2026 and this version's samples validate; readiness lists sorted and unique; breaking changes rejected |
| `ExperimentLifecycleSchemaTests` | ExperimentTests | Linux and Mac | `ExperimentCodec`'s output validates and covers the definition; factors and modes; the sample is the coder's exact bytes; the 24 September 2026 value decodes |
| `ForecastCalibrationSchemaTests` | SceneEngineTests | Linux and Mac | `CanonicalJSON`'s output validates and covers the definition; the members are the coder's plus the legacy `e0`; the sample is the coder's exact bytes; the 24 September 2026 value decodes |
| `AppStateBackupSchemaTests` | AppCoreTests | Mac only (AppCore) | All five values through their production writers and `AppStateBackup.capture` validate and, with the samples, cover the schema; `NightSource`, `NotificationLayer`, `NotificationChoice`, the rhythm tiers; the sorted-keys samples are the writers' exact bytes; every sample restores through `AppStateBackup.restore` |
| `WellnessExportNonFiniteTests` | InsightsTests | Linux and Mac | NaN and ±∞ never reach the wellness export: missing days in the months as in the CSV, absent statistics and coverage, dropped trend statements; the result validates |
| `WellnessExportImportGuardTests` | AppCoreTests | Mac only (AppCore, SwiftData) | The backup import refuses every `wellness-export-` marker and any envelope with a `wellnessExport` event, writing nothing; backups still import |

The validator (`Tests/TestSupport/JSONSchema/`) is the repository's own, with no third-party package (owner decision of 8
October 2026). It implements only the keywords these schemas use, with draft 2020-12 semantics: `$schema`, `$id`, `$defs`,
`$ref` (same-document pointers), `$comment`, `title`, `description`, `type`, `enum`, `const`, `anyOf`, `properties`, `required`,
`additionalProperties`, `propertyNames`, `prefixItems`, `items`, `minItems`, `maxItems`, `minimum`, `maximum`, `minLength`,
`pattern` and `contentEncoding` (`base64`, asserted: the string must be canonical padded base64). Any other keyword makes the
schema fail to load, so nothing in a schema can go unchecked; to use a new keyword, implement and test it first. Standard tools
(any draft 2020-12 validator) read the same files.

`BackupArchiveJSON` (TestSupport) replicates `VitalsExport`'s JSON settings so the envelope tests run on Linux, where CryptoKit
is missing; `BackupContainerSchemaTests` pins it to production on the Mac.

## Not covered

- **The other base64 payloads' own shapes**: event details by kind (an open set of about forty kinds, each with its writer's
  coder: plain, sorted-keys or `CanonicalJSON`), the position ladder, scene snapshots, focus segments and cost, experiment units.
  Each has its Codable type and, for engine outputs, its version and fingerprint tests; schemas for the event details are the
  next step (the observation records and the App Group values have theirs since 3 November 2026).
- **Values the app stored before the App Group move** (25 September 2026) that a backup of that time could still carry
  verbatim: their readers accept missing members and `null`; no bytes of that time were kept, so the schemas describe them only
  through the shapes their decoders accept.
- **The diagnostics report**, by choice (above).
- **WHOOP's journal file** is described, not validated: WHOOP owns it, and its column names still wait for a real file.
