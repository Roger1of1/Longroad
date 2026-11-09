# Fixture stores (ST-2)

Research report of 1 November 2026, `docs/research/2026-11-01-backend-and-prediction-research.md`, section "Decide the
SwiftData array columns before any user store exists". Schema 4.0.0 declares three Swift array columns
(`DailySettlement.contextLabels`, `EngineStateRecord.mean`, `EngineStateRecord.covariance`), which SwiftData maps as
transformable; if two toolchains map them differently, a store written by one may not open with the other. Equal version hashes
are necessary but not sufficient: the bytes must also decode. A fixture store answers that question for one toolchain, meaning
one Xcode and SDK plus the OS runtime that ran SwiftData. The two 4.0.0 fixtures here (Xcode 26.3 / macOS 15.6 and Xcode 27.1 /
macOS 27.0.1) showed both toolchains agree today, so owner decision 10 took option B: schema 5.0.0 stores the three columns as
explicit `Data` (`contextLabelsPayload`, `meanPayload`, `covariancePayload`, in the format of `ArrayColumnCoding`) and migrates
every 4.0.0 store to it (`VitalsSchema.MigrationPlan`). The fixtures now prove two things: that every 4.0.0 store migrates with
every value intact, on every toolchain, and that a 5.0.0 store written by one toolchain opens with the others. Keep at least
one fixture for every toolchain the app is built or run with, and never delete one; the 4.0.0 fixtures stay for good
(`v4FixturesAreKept`).

Schema 6.0.0 (9 November 2026, the data review's D5) adds indexes to the event log and the raw observations and changes no
column. Since then the two 5.0.0 fixtures are also the real stores the `V5 → V6` stage is checked on, and they stay for good
too (`v5FixturesAreKept`). The writer now writes 6.0.0 stores into directories ending in `-schema6`; none is committed yet: the
next Mac or Xcode Cloud store check can write one with the steps below.

## What a fixture is

One directory per toolchain and schema under `StoreFixtures/`, holding two files:

- `default.store`: a small store (13 rows over the eight tables). The directories without a suffix
  (`xcode-26.3-macos-15.6`, `xcode-27.1-macos-27.0.1`) are 4.0.0 stores, written before 5.0.0 existed; those ending in
  `-schema5` are 5.0.0 stores (`StoreFixture.directoryName`), so a toolchain's 5.0.0 fixture never takes its 4.0.0 fixture's
  name. It is checkpointed, so this one file holds everything: there is no `-wal` and no `-shm`. It must stay under 1 MB.
- `fixture.json`: the sidecar. It records who wrote the store (the `LONGROAD_STORE_FIXTURE_TOOLCHAIN` label, the OS, the Swift
  compiler, and the SwiftData, Core Data and SQLite versions), the schema (`schemaVersion`), the version hashes and other
  metadata the store recorded, how that toolchain mapped the three ST-1 columns (the arrays in 4.0.0, the `Data` columns in
  5.0.0) and the bytes it stored for them, and every value of every row. Rows use the 4.0.0 column names in both schemas (a
  5.0.0 `Data` column is held as the array its accessor decodes), so a 4.0.0 sidecar compares directly with the 5.0.0 store it
  migrates into. Doubles and dates are stored as bit patterns, so a comparison is bit for bit.

The rows come from `StoreFixtureSeed` (`../StoreFixture.swift`), one seed for the frozen 4.0.0 classes, the 4.1.0 bridge and
the 5.0.0 classes. The array columns hold π and 1/3, so a lossy encoding cannot pass, and labels in an order that is not sorted.
Some arrays are empty: the snapshot row, as production writes it, and a day with no labels. Each optional column appears once
set and once nil.

## What the tests check

`StoreFixtureTests` (`../StoreFixtureTests.swift`):

- `committedFixturesOpen` runs every time. It checks each directory here on a copy, so the fixture itself never changes. First
  it runs SQLite's integrity check. Next it reads the metadata without opening the store and checks it against this
  toolchain's model of the schema the fixture was written with (the frozen V4 model for a 4.0.0 fixture):
  `isConfiguration(withName:compatibleWithStoreMetadata:)` must pass and every entity's version hash must match. Then it opens
  the store through the production factory, which migrates a 4.0.0 fixture to 5.0.0, and compares every value with the sidecar.
  Last, once that container is gone, it checks the opened file: compatible with the 5.0.0 model hash for hash, schema marker
  5.0.0, and every `Data` column holding exactly `ArrayColumnCoding`'s bytes for the sidecar's values (read with SQLite; it
  also notes whether Core Data left the old array columns in the tables, where no model reads them). Each mismatch is reported
  as one line. When no fixture has been committed, the test passes and says so.
- `roundTripOnThisToolchain` runs every time. It writes a 5.0.0 fixture into a temporary directory and reads it back. Its
  `store-fixture:` lines show how the current toolchain maps and stores the `Data` columns.
- `writeFixture` runs only when `LONGROAD_WRITE_STORE_FIXTURE` is set. It writes a 5.0.0 fixture to keep.
- `v4FixturesAreKept` runs every time: the two 4.0.0 fixtures are still here, as 4.0.0 stores.

The migration itself, including stores a migration left half done, is tested from freshly written stores in
`../SchemaMigrationV5Tests.swift`; the 5.0.0 layout in `../SchemaV5Tests.swift`.

## Making one on the Mac

On Roger's Mac (Xcode 26.3, macOS 15.7 on 1 November 2026), from the repository, on the work branch:

```sh
cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase
LONGROAD_WRITE_STORE_FIXTURE="$PWD/Tests/StorageTests/Fixtures/StoreFixtures" \
LONGROAD_STORE_FIXTURE_NAME=xcode-26.3-macos-15.7 \
LONGROAD_STORE_FIXTURE_TOOLCHAIN="$(xcodebuild -version | tr '\n' ' ')$(swift --version 2>&1 | head -1)" \
swift test --no-parallel --filter StoreFixtureTests
git status --short Tests/StorageTests/Fixtures
```

The generator writes `Tests/StorageTests/Fixtures/StoreFixtures/xcode-26.3-macos-15.7-schema5/` and reads it back at once. The
same run's `committedFixturesOpen` reads it again. Name the directory after the Xcode version and the OS it ran on; the
generator adds `-schema5`. Without `LONGROAD_STORE_FIXTURE_NAME` the name is the OS and Swift versions, for example
`macos-15.7.1-swift-6.2-schema5`. An existing directory is never replaced: the test fails and asks for another name. If the run
is green, commit the two new files on the work branch, for example
`test(storage): add the Xcode 26.3 / macOS 15.7 schema 5 fixture store (ST-2)`. In a Claude round, Claude does this commit.

## Making one on Xcode Cloud (one-off run)

Files written on Xcode Cloud's machine cannot be copied off it, so the generator prints them into the log instead.

The simplest way (1 November 2026): a separate, manual-only workflow whose name contains "store fixture" (for example "store
fixture check"), with a single Build action of the `Longroad` scheme for any iOS simulator and the Xcode and macOS to cover.
`ci_scripts/ci_post_xcodebuild.sh` sees the name, sets the variables below itself (the name becomes
`xcode-<Xcode version>-macos-<macOS version>`, to which the generator adds `-schema5`), and runs only the `StorageTests` target: about ten minutes, no UI
tests. Start it with `python3 -I tools/xcode-cloud.py start --workflow "store fixture check" --branch <work branch>`, then go to
step 4. Changing the workflow's Xcode or macOS gives the next fixture.

By hand in another workflow:

1. In the workflow (or a copy of it), Environment → Environment Variables, add:
   - `LONGROAD_WRITE_STORE_FIXTURE` = `/tmp/longroad-store-fixtures`
   - `LONGROAD_STORE_FIXTURE_NAME` = `xcode-27.1-macos-27` (the Xcode and macOS versions of that run; the generator adds
     `-schema5`)
   - `LONGROAD_STORE_FIXTURE_PRINT` = `1`
   - optionally `LONGROAD_STORE_FIXTURE_TOOLCHAIN` = `Xcode 27.1 (Xcode Cloud)`
2. Start one build. `ci_post_xcodebuild.sh` runs `swift test`, which runs the generator. Each file appears as one log line:
   `store-fixture-file <name>/<file> <base64>`.
3. Remove the four variables again, so that later runs do not write a fixture.
4. Download the log with `python3 -I tools/xcode-cloud.py logs RUN --out /tmp/xcode-cloud-logs` and rebuild the files from it:

   ```sh
   python3 -I - /tmp/xcode-cloud-logs Tests/StorageTests/Fixtures/StoreFixtures <<'PY'
   import base64, os, re, sys
   source, target = sys.argv[1], sys.argv[2]
   line_pattern = re.compile(r"store-fixture-file ([A-Za-z0-9_+-][A-Za-z0-9._+-]*/(?:default\.store|fixture\.json)) ([A-Za-z0-9+/=]+)")
   for root, _, files in os.walk(source):
       for name in files:
           with open(os.path.join(root, name), encoding="utf-8", errors="replace") as handle:
               for line in handle:
                   match = line_pattern.search(line)
                   if match:
                       path = os.path.join(target, match.group(1))
                       os.makedirs(os.path.dirname(path), exist_ok=True)
                       with open(path, "wb") as out:
                           out.write(base64.b64decode(match.group(2)))
                       print("wrote", path)
   PY
   ```

5. Commit the two files, as above. The next Mac round and the next Xcode Cloud run read the fixture with their own toolchains.

## When the schema changes

Done for 5.0.0 (1 November 2026): the reader checks a fixture's metadata against the model of the schema it was written with
(`StoreFixture.models(forSchemaVersion:)`: the frozen V4 models for 4.0.0, V5's for 5.0.0), migrates it on a copy through
`VitalsSchema.container(at:)` and compares every value with the sidecar; the writer writes 5.0.0 fixtures, named with
`-schema5`, beside the 4.0.0 ones. For the next schema (6.0.0): add its line to `models(forSchemaVersion:)` (5.0.0's models
then stay as frozen copies, as V4's do), let the writer name its fixtures `-schema6`, map any column it renames in
`StoredRows.logicalColumns` so old sidecars still compare, and give new columns their defaults in the comparison. Never remove a
fixture of an older schema.

## Not covered yet

The fixtures above come from `swift test` on a Mac, so the macOS runtime runs SwiftData. Users run iOS. To separate iOS 26.x
from iOS 27.x, the generator would have to run on an iOS simulator. One way that has not been tried: the `LongroadKit-Package`
scheme with
`TEST_RUNNER_LONGROAD_WRITE_STORE_FIXTURE=/tmp/longroad-store-fixtures xcodebuild test -scheme LongroadKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=<version>' -only-testing:StorageTests/StoreFixtureTests`.
The report also recommends a device check: a TestFlight build made with Xcode 26.3, a few days of data on iOS 26.x, then an
update to iOS 27.x.
