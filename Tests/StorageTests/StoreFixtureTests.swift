import Foundation
import Testing
@testable import Storage

/// ST-2 groundwork: fixture stores across toolchains (`StoreFixture`; how to make one: `Tests/StorageTests/Fixtures/README.md`).
///
/// - `roundTripOnThisToolchain` (every run): writes a fixture into a temporary directory and reads it back, so the writer and
///   the reader are tested on every toolchain that runs the suite, and the log shows how this toolchain maps and encodes the
///   three array columns.
/// - `writeFixture` (only with `LONGROAD_WRITE_STORE_FIXTURE=<directory>`): writes a fixture to keep, into
///   `<directory>/<name>/` (`LONGROAD_STORE_FIXTURE_NAME`, or the OS and Swift versions), and with
///   `LONGROAD_STORE_FIXTURE_PRINT=1` also prints both files as base64 lines, for a run whose files cannot be copied off the
///   machine (Xcode Cloud).
/// - `committedFixturesOpen` (every run): every fixture under `Tests/StorageTests/Fixtures/StoreFixtures/` must be
///   compatible with this toolchain's model, hash for hash, and open through the production factory with every value equal
///   bit for bit. With no fixture committed it passes and says so.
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

    @Test("Round trip on this toolchain: a fixture written here (one checkpointed default.store and its sidecar) reads back compatible, hash for hash, every value bit for bit")
    func roundTripOnThisToolchain() async throws {
        let parent = try StoreFixture.temporaryDirectory("StoreFixtureTests")
        defer { try? FileManager.default.removeItem(at: parent) }
        let check = try await StoreFixtureWriter.write(named: "this-toolchain", into: parent)
        report(check)
        let directory = parent.appendingPathComponent("this-toolchain", isDirectory: true)
        let files: [String] = ((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []).sorted()
        #expect(files == [StoreFixture.storeFileName, StoreFixture.sidecarFileName].sorted(), "the fixture's files: \(files)")
    }

    @Test(
        "Write a fixture store to keep (LONGROAD_WRITE_STORE_FIXTURE=<directory>), then read it back",
        .enabled(if: writeDirectory != nil, "writes a fixture only when LONGROAD_WRITE_STORE_FIXTURE names a directory")
    )
    func writeFixture() async throws {
        let parent = URL(fileURLWithPath: Self.writeDirectory ?? "", isDirectory: true)
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        let name = StoreFixtureToolchain.sanitized(Self.fixtureName ?? StoreFixtureToolchain.defaultFixtureName)
        let check = try await StoreFixtureWriter.write(named: name, into: parent)
        report(check)
        guard Self.printsFiles, check.problems.isEmpty else { return }
        for file in [StoreFixture.storeFileName, StoreFixture.sidecarFileName] {
            let url = parent.appendingPathComponent(name, isDirectory: true).appendingPathComponent(file)
            let bytes = try Data(contentsOf: url)
            print("store-fixture-file \(name)/\(file) \(bytes.base64EncodedString())")
        }
    }

    @Test("Every committed fixture store (Tests/StorageTests/Fixtures/StoreFixtures/) is compatible with this toolchain's model, hash for hash, and opens through the production factory with every value bit for bit")
    func committedFixturesOpen() throws {
        let fixtures = StoreFixture.committedFixtures()
        guard !fixtures.isEmpty else {
            print("store-fixture: no fixture committed under \(StoreFixture.committedDirectory.path) yet: nothing to check")
            return
        }
        print("store-fixture: \(fixtures.count) committed: \(fixtures.map(\.lastPathComponent).joined(separator: ", "))")
        for directory in fixtures {
            report(try StoreFixtureReader.check(fixtureAt: directory))
        }
    }
}
