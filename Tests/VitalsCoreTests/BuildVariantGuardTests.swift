import Foundation
import Testing

/// Source guards for the public release scope (docs/plans/2026-10-22-public-release-apple-watch-only.md, section 3): the WHOOP
/// path is a compile-time variant. Release (the App Store build) is public, Internal and Debug carry `LONGROAD_WHOOP`; the App reads
/// the flag in one place (`App/BuildVariant.swift`) and package code never sees it. Reads project.yml and the sources, so it runs
/// on Linux too.
@Suite("Source: the WHOOP path is a compile-time variant")
struct BuildVariantGuardTests {

    static let flag = "LONGROAD_WHOOP"

    static func projectLines() throws -> [String] {
        let text = try String(contentsOf: RepositorySources.root.appendingPathComponent("project.yml"), encoding: .utf8)
        return text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("#") }
    }

    @Test("project.yml: an Internal configuration (release type); LONGROAD_WHOOP only in the Debug and Internal settings, never in Release or base")
    func flagOnlyInDebugAndInternal() throws {
        let lines = try Self.projectLines()
        #expect(lines.contains("  Internal: release"), "the Internal configuration is missing")
        let configHeader = try Regex(#"^\s+(Debug|Release|Internal):\s*$"#)
        var flagged: [String] = []
        for (index, line) in lines.enumerated() where line.contains(Self.flag) {
            #expect(line.contains("SWIFT_ACTIVE_COMPILATION_CONDITIONS"), "the flag appears outside the compilation conditions: \(line)")
            let header = lines[..<index].last { $0.firstMatch(of: configHeader) != nil }
            let name = header?.trimmingCharacters(in: .whitespaces).dropLast() ?? "base"
            flagged.append(String(name))
        }
        #expect(Set(flagged) == ["Debug", "Internal"], "LONGROAD_WHOOP must be set for exactly Debug and Internal: \(flagged)")
        #expect(!lines.contains { $0.contains("SWIFT_ACTIVE_COMPILATION_CONDITIONS") && $0.contains("Release") })
    }

    @Test("project.yml: the Longroad scheme archives Release (public); the Longroad Internal scheme archives Internal")
    func archivesMatchTheVariants() throws {
        let lines = try Self.projectLines()
        // Targets and schemes share the two-space indentation (the target `Longroad:` comes first), so look after `schemes:`.
        let schemes = lines.firstIndex(of: "schemes:") ?? lines.endIndex
        func archiveConfig(ofScheme scheme: String) -> String? {
            guard let start = lines[schemes...].firstIndex(of: "  \(scheme):") else { return nil }
            let block = lines[(start + 1)...].prefix { $0.isEmpty || $0.hasPrefix("    ") }
            guard let archive = block.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == "archive:" }),
                  archive + 1 < lines.count else { return nil }
            let config = lines[archive + 1].trimmingCharacters(in: .whitespaces)
            return config.hasPrefix("config: ") ? String(config.dropFirst("config: ".count)) : nil
        }
        #expect(archiveConfig(ofScheme: "Longroad") == "Release")
        #expect(archiveConfig(ofScheme: "Longroad Internal") == "Internal")
    }

    @Test("Sources: package code never reads LONGROAD_WHOOP (the App passes a Bool); the App reads it only in BuildVariant and the static intent description")
    func flagReadInOnePlace() throws {
        let packages = try RepositorySources.swiftFiles(in: ["Sources"]).filter { $0.source.contains(Self.flag) }.map(\.path)
        #expect(packages.isEmpty, "package code reads the build flag: \(packages)")
        let app = try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared"]).filter { $0.source.contains(Self.flag) }.map(\.path)
        #expect(Set(app) == ["App/BuildVariant.swift", "App/Intents/StartExerciseFocusIntent.swift"], "\(app)")
    }

    @Test("The launch argument that forces the public behaviour lives in BuildVariant only, inside #if DEBUG")
    func publicBuildArgumentIsDebugOnly() throws {
        let readers = try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"])
            .filter { $0.source.contains("\"-DVPublicBuild\"") }
        #expect(readers.map(\.path) == ["App/BuildVariant.swift"])
        let source = try #require(readers.first?.source)
        let lines = source.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        let literal = try #require(lines.firstIndex { $0.contains("\"-DVPublicBuild\"") })
        let opening = try #require(lines[..<literal].lastIndex { $0.hasPrefix("#if") })
        #expect(lines[opening] == "#if DEBUG")
        #expect(!lines[opening..<literal].contains { $0.hasPrefix("#else") || $0.hasPrefix("#endif") })
    }
}
