import Foundation
import Testing

/// Source guards for the Xcode side of the build (docs/xcode-cloud.md). The `LongroadKit-Package` scheme runs the package's
/// tests from Xcode, and Xcode Cloud builds a project that is generated after the clone. Reads the repository's files, so it runs
/// on Linux too (where `Package.swift` is the Linux manifest, so the test folders stand in for the package's test targets).
@Suite("Source: the package scheme lists every test target, and the Xcode Cloud scripts are in place")
struct ProjectSchemeGuardTests {

    @Test("LongroadKit-Package lists every test target under Tests/ (each folder named …Tests is one)")
    func packageSchemeListsEveryTestTarget() throws {
        let root = RepositorySources.root
        let folders = try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Tests").path)
            .filter { $0.hasSuffix("Tests") }
        let project = try String(contentsOf: root.appendingPathComponent("project.yml"), encoding: .utf8)
        let prefix = "- package: LongroadKit/"
        let listed: [String] = project.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.hasPrefix(prefix) }
            .map { String($0.dropFirst(prefix.count)) }
        #expect(folders.count >= 20, "\(folders)")
        #expect(Set(listed) == Set(folders), "missing from the scheme: \(Set(folders).subtracting(listed).sorted()); not a test folder: \(Set(listed).subtracting(folders).sorted())")
        #expect(listed.count == Set(listed).count, "a test target is listed twice: \(listed)")
    }

    @Test("Xcode Cloud: ci_scripts generates the project after the clone, and both scripts are executable")
    func xcodeCloudScriptsAreInPlace() throws {
        let scripts = RepositorySources.root.appendingPathComponent("ci_scripts")
        for name in ["ci_post_clone.sh", "ci_post_xcodebuild.sh"] {
            let path = scripts.appendingPathComponent(name).path
            #expect(FileManager.default.isExecutableFile(atPath: path), "\(name) is missing or not executable")
        }
        let clone = try String(contentsOf: scripts.appendingPathComponent("ci_post_clone.sh"), encoding: .utf8)
        #expect(clone.contains("tools/generate-project.sh"), "ci_post_clone.sh no longer generates Longroad.xcodeproj")
    }
}
