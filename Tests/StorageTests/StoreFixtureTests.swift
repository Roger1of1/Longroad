import Foundation
import Testing
@testable import Storage

/// ST-2 groundwork: fixture stores across toolchains (`StoreFixture`; how to make one: `Tests/StorageTests/Fixtures/README.md`).
///
/// - `roundTripOnThisToolchain` (every run): writes a fixture (a store at the current schema, 6.0.0) into a temporary
///   directory and reads it back, so the writer and the reader are tested on every toolchain that runs the suite, and the log
///   shows how this toolchain maps and stores the three `Data` columns.
/// - `writeFixture` (only with `LONGROAD_WRITE_STORE_FIXTURE=<directory>`): writes a fixture to keep, into
///   `<directory>/<name>-schema6/` (`LONGROAD_STORE_FIXTURE_NAME`, or the OS and Swift versions; `StoreFixture.directoryName`),
///   and with `LONGROAD_STORE_FIXTURE_PRINT=1` also prints both files as base64 lines, for a run whose files cannot be copied
///   off the machine (Xcode Cloud).
/// - `committedFixturesOpen` (every run): every fixture under `Tests/StorageTests/Fixtures/StoreFixtures/` must be
///   compatible, hash for hash, with this toolchain's model of the schema it was written with (a 4.0.0 fixture with the frozen
///   V4 model, a 5.0.0 one with the frozen V5 model), and open through the production factory, migrating to 6.0.0, with every
///   value equal bit for bit and the `Data` columns holding exactly `ArrayColumnCoding`'s bytes.
/// - `v4FixturesAreKept`, `v5FixturesAreKept` (every run): the 4.0.0 and 5.0.0 fixtures are never deleted.
///
/// Lines start with `store-fixture:`. Serialized like every suite that builds on-disk containers (see `SchemaTests`).
@Suite("Storage: fixture stores across toolchains (ST-2)", .serialized)
struct StoreFixtureTests {

    static let writeDirectory: String? = ProcessInfo.processInfo.environment["LONGROAD_WRITE_STORE_FIXTURE"]
    static let fixtureName: String? = ProcessInfo.processInfo.environment["LONGROAD_STORE_FIXTURE_NAME"]
    static let printsFiles: Bool = ProcessInfo.processInfo.environment["LONGROAD_STORE_FIXTURE_PRINT"] == "1"

    private func report(_ check: StoreFixtureCheck) {
        for line in check.lines {
            print("store-fixture: \(line)")
        }
        #expect(check.problems.isEmpty, "\(check.problems.count) problem(s): \(check.problems.joined(separator: " | "))")
    }

    @Test("Round trip on this toolchain: a 6.0.0 fixture written here (one checkpointed default.store and its sidecar) reads back compatible, hash for hash, every value bit for bit, every Data column byte for byte")
    func roundTripOnThisToolchain() async throws {
        let parent = try StoreFixture.temporaryDirectory("StoreFixtureTests")
        defer { try? FileManager.default.removeItem(at: parent) }
        let check = try await StoreFixtureWriter.write(named: "this-toolchain", into: parent)
        report(check)
        let directory = parent.appendingPathComponent("this-toolchain", isDirectory: true)
        let files: [String] = ((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []).sorted()
        #expect(files == [StoreFixture.storeFileName, StoreFixture.sidecarFileName].sorted(), "the fixture's files: \(files)")
        let sidecar = try JSONDecoder().decode(
            StoreFixtureSidecar.self, from: Data(contentsOf: directory.appendingPathComponent(StoreFixture.sidecarFileName))
        )
        #expect(sidecar.schemaVersion == "6.0.0", "the writer writes the current schema")
    }

    @Test(
        "Write a fixture store to keep (LONGROAD_WRITE_STORE_FIXTURE=<directory>), then read it back",
        .enabled(if: writeDirectory != nil, "writes a fixture only when LONGROAD_WRITE_STORE_FIXTURE names a directory")
    )
    func writeFixture() async throws {
        let parent = URL(fileURLWithPath: Self.writeDirectory ?? "", isDirectory: true)
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        let name = StoreFixture.directoryName(
            StoreFixtureToolchain.sanitized(Self.fixtureName ?? StoreFixtureToolchain.defaultFixtureName)
        )
        let check = try await StoreFixtureWriter.write(named: name, into: parent)
        report(check)
        guard Self.printsFiles, check.problems.isEmpty else { return }
        for file in [StoreFixture.storeFileName, StoreFixture.sidecarFileName] {
            let url = parent.appendingPathComponent(name, isDirectory: true).appendingPathComponent(file)
            let bytes = try Data(contentsOf: url)
            print("store-fixture-file \(name)/\(file) \(bytes.base64EncodedString())")
        }
    }

    @Test("Every committed fixture store (Tests/StorageTests/Fixtures/StoreFixtures/) is compatible with this toolchain's model of its schema, hash for hash, and opens through the production factory (a 4.0.0 or 5.0.0 one migrating to 6.0.0) with every value bit for bit and every Data column byte for byte")
    func committedFixturesOpen() async throws {
        let fixtures = StoreFixture.committedFixtures()
        guard !fixtures.isEmpty else {
            print("store-fixture: no fixture committed under \(StoreFixture.committedDirectory.path) yet: nothing to check")
            return
        }
        print("store-fixture: \(fixtures.count) committed: \(fixtures.map(\.lastPathComponent).joined(separator: ", "))")
        for directory in fixtures {
            report(try await StoreFixtureReader.check(fixtureAt: directory))
        }
    }

    @Test("The 4.0.0 fixture stores committed on 1 November 2026 are kept: each is a 4.0.0 store with its sidecar")
    func v4FixturesAreKept() throws {
        for name in StoreFixture.keptV4Fixtures {
            let directory = StoreFixture.committedDirectory.appendingPathComponent(name, isDirectory: true)
            let sidecarURL = directory.appendingPathComponent(StoreFixture.sidecarFileName)
            let storeURL = directory.appendingPathComponent(StoreFixture.storeFileName)
            #expect(FileManager.default.fileExists(atPath: storeURL.path), "\(name): \(StoreFixture.storeFileName) is missing")
            let sidecar = try JSONDecoder().decode(StoreFixtureSidecar.self, from: Data(contentsOf: sidecarURL))
            #expect(sidecar.schemaVersion == "4.0.0", "\(name) is a 4.0.0 fixture")
        }
    }

    @Test("The 5.0.0 fixture stores committed on 1 November 2026 are kept: each is a 5.0.0 store with its sidecar, the real stores the V5 → V6 stage is checked on")
    func v5FixturesAreKept() throws {
        for name in StoreFixture.keptV5Fixtures {
            let directory = StoreFixture.committedDirectory.appendingPathComponent(name, isDirectory: true)
            let sidecarURL = directory.appendingPathComponent(StoreFixture.sidecarFileName)
            let storeURL = directory.appendingPathComponent(StoreFixture.storeFileName)
            #expect(FileManager.default.fileExists(atPath: storeURL.path), "\(name): \(StoreFixture.storeFileName) is missing")
            let sidecar = try JSONDecoder().decode(StoreFixtureSidecar.self, from: Data(contentsOf: sidecarURL))
            #expect(sidecar.schemaVersion == "5.0.0", "\(name) is a 5.0.0 fixture")
        }
    }
}
