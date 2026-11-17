import Foundation
import Testing

/// Source guards for the public release scope (docs/plans/2026-10-22-public-release-apple-watch-only.md, section 3): the WHOOP
/// path and the purchase are compile-time variants. Release (the App Store build) is public with the purchase; Internal and Debug
/// carry `LONGROAD_WHOOP`; Internal and Beta carry `LONGROAD_FREE` (no purchase; decision of 27 October 2026). The App reads the
/// flags in one place (`App/BuildVariant.swift`; the widget reads `LONGROAD_FREE` in `Widget/WidgetStoreAccess.swift`) and package
/// code never sees them. Reads project.yml and the sources, so it runs on Linux too.
@Suite("Source: the WHOOP path and the purchase are compile-time variants")
struct BuildVariantGuardTests {

    static let flag = "LONGROAD_WHOOP"
    static let freeFlag = "LONGROAD_FREE"

    static func projectLines() throws -> [String] {
        let text = try String(contentsOf: RepositorySources.root.appendingPathComponent("project.yml"), encoding: .utf8)
        return text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("#") }
    }

    /// The configurations whose compilation conditions name `flag` ("base" for a line outside any configuration block).
    static func configurations(setting flag: String, in lines: [String]) throws -> [String] {
        let configHeader = try Regex(#"^\s+(Debug|Release|Internal|Beta):\s*$"#)
        var flagged: [String] = []
        for (index, line) in lines.enumerated() where line.contains(flag) {
            #expect(line.contains("SWIFT_ACTIVE_COMPILATION_CONDITIONS"), "\(flag) appears outside the compilation conditions: \(line)")
            let header = lines[..<index].last { $0.firstMatch(of: configHeader) != nil }
            let name = header?.trimmingCharacters(in: .whitespaces).dropLast() ?? "base"
            flagged.append(String(name))
        }
        return flagged
    }

    @Test("project.yml: an Internal configuration (release type); LONGROAD_WHOOP only in the Debug and Internal settings, never in Release or base")
    func flagOnlyInDebugAndInternal() throws {
        let lines = try Self.projectLines()
        #expect(lines.contains("  Internal: release"), "the Internal configuration is missing")
        let flagged = try Self.configurations(setting: Self.flag, in: lines)
        #expect(Set(flagged) == ["Debug", "Internal"], "LONGROAD_WHOOP must be set for exactly Debug and Internal: \(flagged)")
        #expect(!lines.contains { $0.contains("SWIFT_ACTIVE_COMPILATION_CONDITIONS") && $0.contains("Release") })
    }

    @Test("project.yml: a Beta configuration (release type); LONGROAD_FREE only in the Internal and Beta settings, so Release (App Review) and Debug (paywall UI tests) keep the purchase")
    func freeFlagOnlyInInternalAndBeta() throws {
        let lines = try Self.projectLines()
        #expect(lines.contains("  Beta: release"), "the Beta configuration is missing")
        let flagged = try Self.configurations(setting: Self.freeFlag, in: lines)
        #expect(flagged.sorted() == ["Beta", "Internal"], "LONGROAD_FREE must be set once each for Internal and Beta: \(flagged)")
        // Beta's build number follows Internal's ".1", so no two variants of one commit share a build number.
        #expect(lines.contains("      CURRENT_PROJECT_VERSION: ${CURRENT_PROJECT_VERSION}.1"))
        #expect(lines.contains("      CURRENT_PROJECT_VERSION: ${CURRENT_PROJECT_VERSION}.2"))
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
        #expect(archiveConfig(ofScheme: "Longroad Beta") == "Beta")
    }

    @Test("Sources: package code never reads LONGROAD_WHOOP (the App passes a Bool); the App reads it only in BuildVariant and the static intent description")
    func flagReadInOnePlace() throws {
        let packages = try RepositorySources.swiftFiles(in: ["Sources"]).filter { $0.source.contains(Self.flag) }.map(\.path)
        #expect(packages.isEmpty, "package code reads the build flag: \(packages)")
        let app = try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared"]).filter { $0.source.contains(Self.flag) }.map(\.path)
        #expect(Set(app) == ["App/BuildVariant.swift", "App/Intents/StartExerciseFocusIntent.swift"], "\(app)")
    }

    /// Since the daily age's phase 2 (11 November 2026) the beta builds' figure preview is compiled only under the flag, so the
    /// public Release build has none of it: the app's `DrawnFigure.swift` holds the whole preview, the widget reads its key in
    /// `WidgetStoreAccess`. Since 13 November 2026 (product v3) the beta builds' choice of Home is compiled only under it, in
    /// `HomeStyle.swift`. Since 17 November 2026 the widget's drawn-figure prototype (D-UI-21) is compiled and registered only under
    /// it too: `Widget/DrawnFigure/DrawnFigureWidget.swift` holds the whole widget, `LongroadWidgetBundle` registers it.
    @Test("Sources: package code never reads LONGROAD_FREE (the App passes a Bool); the App reads it only in BuildVariant, DrawnFigure and HomeStyle, the widget only in WidgetStoreAccess and the drawn-figure prototype")
    func freeFlagReadInOnePlacePerTarget() throws {
        let packages = try RepositorySources.swiftFiles(in: ["Sources"]).filter { $0.source.contains(Self.freeFlag) }.map(\.path)
        #expect(packages.isEmpty, "package code reads the build flag: \(packages)")
        let targets = try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared"])
            .filter { $0.source.contains(Self.freeFlag) }.map(\.path)
        let expected: Set<String> = [
            "App/BuildVariant.swift", "App/Home/DrawnFigure.swift", "App/Home/Scene/HomeStyle.swift", "Widget/WidgetStoreAccess.swift",
            "Widget/LongroadWidgetBundle.swift", "Widget/DrawnFigure/DrawnFigureWidget.swift",
        ]
        #expect(Set(targets) == expected, "\(targets)")
    }

    /// The beta builds' choice of Home (product v3, 13 November 2026): the public Release build always draws the classic Home, so the
    /// setting, its row and its user-defaults key are compiled only under the flag, in one file, and the release harness looks for
    /// both names in Release only.
    @Test("The home style setting is compiled only under LONGROAD_FREE, in HomeStyle.swift, and the release harness looks for it in Release only")
    func homeStyleIsBetaOnly() throws {
        let script = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("tools/check-release-harness.sh"), encoding: .utf8
        )
        let lines = script.split(separator: "\n").map(String.init)
        let releaseOnly = try #require(lines.first { $0.hasPrefix("RELEASE_ONLY_NEEDLES=(") })
        let needles = try #require(lines.first { $0.hasPrefix("NEEDLES=(") })
        for token in ["HomeStyleSetting", "LongroadHomeStyle"] {
            #expect(releaseOnly.contains(token), "\(token)")
            #expect(!needles.contains(token), "Beta and Internal carry the setting on purpose: \(token) is not a needle for every build")
        }
        let tokens: [String] = ["HomeStyleSetting", "HomeStyleRow", "LongroadHomeStyle"]
        var readers: Set<String> = []
        for file in try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"]) {
            let code = file.source.split(separator: "\n", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            for (index, line) in code.enumerated() where !line.hasPrefix("//") && tokens.contains(where: { line.contains($0) }) {
                readers.insert(file.path)
                let opening = try #require(code[..<index].lastIndex { $0.hasPrefix("#if") }, "\(file.path):\(index + 1)")
                #expect(code[opening] == "#if LONGROAD_FREE", "\(file.path):\(index + 1)")
                #expect(!code[opening..<index].contains { $0.hasPrefix("#else") || $0.hasPrefix("#endif") }, "\(file.path):\(index + 1)")
            }
        }
        #expect(readers == ["App/Home/Scene/HomeStyle.swift"], "\(readers.sorted())")
        // Home reads the choice only through `SceneHome`, which is false in the public build.
        let choosers = try RepositorySources.swiftFiles(in: ["App"]).filter { $0.source.contains("SceneHome.isChosen") }.map(\.path)
        #expect(choosers == ["App/Screens/SceneScreenContent.swift"], "\(choosers)")
    }

    @Test("The launch arguments that force the public and the purchase-free behaviour live in BuildVariant only, inside #if DEBUG")
    func variantArgumentsAreDebugOnly() throws {
        for argument in ["-DVPublicBuild", "-DVFreeBuild"] {
            let literal = "\"" + argument + "\""
            let readers = try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"]).filter { $0.source.contains(literal) }
            #expect(readers.map(\.path) == ["App/BuildVariant.swift"], "\(argument)")
            let source = try #require(readers.first?.source)
            let lines = source.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            let use = try #require(lines.firstIndex { $0.contains(literal) })
            let opening = try #require(lines[..<use].lastIndex { $0.hasPrefix("#if") })
            #expect(lines[opening] == "#if DEBUG", "\(argument)")
            #expect(!lines[opening..<use].contains { $0.hasPrefix("#else") || $0.hasPrefix("#endif") }, "\(argument)")
        }
    }

    @Test("The release harness check looks for both DEBUG-only variant arguments in the Release build")
    func releaseHarnessLooksForTheVariantArguments() throws {
        let script = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("tools/check-release-harness.sh"), encoding: .utf8
        )
        let needles = try #require(script.split(separator: "\n").first { $0.hasPrefix("NEEDLES=(") })
        #expect(needles.contains("DVPublicBuild") && needles.contains("DVFreeBuild"), "\(needles)")
    }

    /// The beta builds' figure preview (the daily age's phase 2, 11 November 2026) must be absent from the public Release build: every
    /// code line that names it sits inside `#if LONGROAD_FREE`, in the two files that may read the flag, and the release harness
    /// looks for the name in Release only (Beta and Internal carry it on purpose).
    @Test("The figure preview is compiled only under LONGROAD_FREE, and the release harness looks for it in Release only")
    func figurePreviewIsBetaOnly() throws {
        let token = "FigureAgePreview"
        let script = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("tools/check-release-harness.sh"), encoding: .utf8
        )
        let lines = script.split(separator: "\n").map(String.init)
        let releaseOnly = try #require(lines.first { $0.hasPrefix("RELEASE_ONLY_NEEDLES=(") })
        #expect(releaseOnly.contains(token))
        let needles = try #require(lines.first { $0.hasPrefix("NEEDLES=(") })
        #expect(!needles.contains(token), "Beta and Internal carry the preview on purpose: it is not a needle for every build")
        var readers: Set<String> = []
        for file in try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"]) {
            let code = file.source.split(separator: "\n", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            for (index, line) in code.enumerated() where line.contains(token) && !line.hasPrefix("//") {
                readers.insert(file.path)
                let opening = try #require(code[..<index].lastIndex { $0.hasPrefix("#if") }, "\(file.path):\(index + 1)")
                #expect(code[opening] == "#if LONGROAD_FREE", "\(file.path):\(index + 1)")
                #expect(!code[opening..<index].contains { $0.hasPrefix("#else") || $0.hasPrefix("#endif") }, "\(file.path):\(index + 1)")
            }
        }
        #expect(readers == ["App/Home/DrawnFigure.swift", "Widget/WidgetStoreAccess.swift"], "\(readers.sorted())")
    }

    /// The widget's drawn-figure prototype (D-UI-21, 17 November 2026) must leave no trace in the public Release build: every code
    /// line that names it sits inside `#if LONGROAD_FREE`, its drawings are left out of every configuration but Internal and Beta
    /// (project.yml, `EXCLUDED_SOURCE_FILE_NAMES` on the widget target), its PROVENANCE.md out of every configuration (the widget
    /// target's `excludes`), and the release harness looks for its kind and its table in Release only and requires the table and
    /// its drawings in Internal's and Beta's widget.
    @Test("The drawn-figure prototype widget is compiled only under LONGROAD_FREE, its drawings ship only in Internal and Beta (and must be there), its provenance in none, and the release harness looks for it in Release only")
    func drawnFigurePrototypeIsBetaOnly() throws {
        let tokens: [String] = ["DrawnFigureWidget", "DrawnFigureEntryView", "DrawnFigureArt", "drawn-prototype"]
        var readers: Set<String> = []
        for file in try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared"]) {
            let code = file.source.split(separator: "\n", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            for (index, line) in code.enumerated() where !line.hasPrefix("//") && tokens.contains(where: { line.contains($0) }) {
                readers.insert(file.path)
                let opening = try #require(code[..<index].lastIndex { $0.hasPrefix("#if") }, "\(file.path):\(index + 1)")
                #expect(code[opening] == "#if LONGROAD_FREE", "\(file.path):\(index + 1)")
                #expect(!code[opening..<index].contains { $0.hasPrefix("#else") || $0.hasPrefix("#endif") }, "\(file.path):\(index + 1)")
            }
        }
        #expect(readers == ["Widget/DrawnFigure/DrawnFigureWidget.swift", "Widget/LongroadWidgetBundle.swift"], "\(readers.sorted())")
        let widget = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("Widget/DrawnFigure/DrawnFigureWidget.swift"), encoding: .utf8
        )
        #expect(widget.contains("\"com.longroad.app.widget.drawn-prototype\""), "the widget's kind is what the release harness looks for")

        // project.yml: the widget target leaves the drawings out by name, and only Internal and Beta take them in.
        let folder: String = RepositorySources.root.appendingPathComponent("Widget/DrawnFigure").path
        let files: [String] = try FileManager.default.contentsOfDirectory(atPath: folder).filter { !$0.hasPrefix(".") }.sorted()
        let drawings: [String] = files.filter { !$0.hasSuffix(".swift") && $0 != "PROVENANCE.md" }
        let expected: [String] = [
            "drawn-figure.json", "drawn-knees.png", "drawn-seated-yawn.png", "drawn-seated.png", "drawn-standing-yawn.png", "drawn-standing.png",
            "drawn-walking.png",
        ]
        #expect(drawings == expected, "\(drawings)")
        #expect(files.contains("PROVENANCE.md"), "the drawings' provenance is not beside them: \(files)")
        let lines = try Self.projectLines()
        let widgetTarget = try #require(lines.firstIndex(of: "  LongroadWidget:"))
        let block: ArraySlice<String> = lines[(widgetTarget + 1)...].prefix { $0.isEmpty || $0.hasPrefix("    ") }
        let excluded: [String] = block.filter { $0.contains("EXCLUDED_SOURCE_FILE_NAMES:") }.map { $0.trimmingCharacters(in: .whitespaces) }
        let base = try #require(excluded.first, "the widget target excludes nothing")
        let baseNames: [String] = base.drop { $0 != "\"" }.dropFirst().prefix { $0 != "\"" }.split(separator: " ").map(String.init)
        #expect(baseNames.sorted() == drawings, "the widget's base settings leave out \(baseNames.sorted()), the folder has \(drawings)")
        // PROVENANCE.md is no resource in any configuration: the widget's source `excludes`, which no configuration overrides.
        let sourceExcludes: [String] = block.map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.hasPrefix("- \"") }
        #expect(sourceExcludes.contains("- \"DrawnFigure/PROVENANCE.md\""), "\(sourceExcludes)")
        let cleared: [String] = Array(excluded.dropFirst())
        #expect(cleared == ["EXCLUDED_SOURCE_FILE_NAMES: \"\"", "EXCLUDED_SOURCE_FILE_NAMES: \"\""], "\(excluded)")
        let names: Set<String> = ["Debug:", "Release:", "Internal:", "Beta:"]
        let configs: [String] = block.map { $0.trimmingCharacters(in: .whitespaces) }.filter { names.contains($0) }
        #expect(configs == ["Internal:", "Beta:"], "only Internal and Beta take the drawings in: \(configs)")

        let script = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("tools/check-release-harness.sh"), encoding: .utf8
        )
        let scriptLines: [String] = script.split(separator: "\n").map(String.init)
        let releaseOnly = try #require(scriptLines.first { $0.hasPrefix("RELEASE_ONLY_NEEDLES=(") })
        let needles = try #require(scriptLines.first { $0.hasPrefix("NEEDLES=(") })
        for needle in ["drawn-prototype", "drawn-standing"] {
            #expect(releaseOnly.contains(needle), "\(needle)")
            #expect(!needles.contains(needle), "Beta and Internal carry the prototype on purpose: \(needle) is not a needle for every build")
        }
        // Internal and Beta: the harness requires the table and every drawing it names in the widget extension.
        #expect(scriptLines.contains("DRAWN_FIGURE_TABLE=drawn-figure.json"), "the release harness does not name the drawings' table")
        #expect(scriptLines.contains("DRAWN_FIGURE_WIDGET=PlugIns/LongroadWidget.appex"), "the release harness does not look in the widget")
        #expect(lines.contains("        PRODUCT_NAME: LongroadWidget"), "the widget extension is no longer LongroadWidget.appex")
        #expect(scriptLines.contains("  check_drawn_figure \"${config}\" \"${app}\""), "the release harness does not run the drawn-figure check")
    }

    @Test("The release harness check looks for every DEBUG launch argument the app's sources read (`forKey: \"DV…\"`, `\"-DV…\"`)")
    func releaseHarnessLooksForEveryLaunchArgument() throws {
        let script = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("tools/check-release-harness.sh"), encoding: .utf8
        )
        let line: Substring = try #require(script.split(separator: "\n").first { $0.hasPrefix("NEEDLES=(") })
        let needles: Set<String> = Set(line.dropFirst("NEEDLES=(".count).prefix { $0 != ")" }.split(separator: " ").map(String.init))
        // A launch argument is read as a user-defaults key (`-DVScreen home` sets "DVScreen") or found in the arguments.
        let reads = try Regex(#"(?:forKey: |arguments\.contains\()"-?(DV[A-Za-z]+)""#)
        var read: Set<String> = []
        for file in try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"]) {
            for match in file.source.matches(of: reads) {
                if let name = match.output[1].substring { read.insert(String(name)) }
            }
        }
        #expect(read.count >= 17, "the pattern no longer finds the launch arguments: \(read.sorted())")
        #expect(read.subtracting(needles).isEmpty, "launch arguments the release harness does not look for: \(read.subtracting(needles).sorted())")
    }

    @Test("The release harness check covers every shipping configuration (each release-type configuration in project.yml), and the Mac close-out runs it on its builds")
    func releaseHarnessCoversEveryShippingVariant() throws {
        let root = RepositorySources.root
        let script = try String(contentsOf: root.appendingPathComponent("tools/check-release-harness.sh"), encoding: .utf8)
        let prefix = "SHIPPING_CONFIGURATIONS=("
        let line: Substring = try #require(script.split(separator: "\n").first { $0.hasPrefix(prefix) })
        let listed: [String] = line.dropFirst(prefix.count).prefix { $0 != ")" }.split(separator: " ").map(String.init)

        // The `configs:` block of project.yml: "  <Name>: debug|release" lines (comments are already filtered out).
        let lines = try Self.projectLines()
        let start = try #require(lines.firstIndex(of: "configs:"))
        let block: ArraySlice<String> = lines[(start + 1)...].prefix { $0.hasPrefix("  ") }
        let releaseType: [String] = block.compactMap { entry -> String? in
            let parts = entry.trimmingCharacters(in: .whitespaces).split(separator: ":").map { $0.trimmingCharacters(in: .whitespaces) }
            return parts.count == 2 && parts[1] == "release" ? parts[0] : nil
        }
        #expect(Set(releaseType) == ["Release", "Internal", "Beta"], "\(releaseType)")
        #expect(Set(listed) == Set(releaseType), "the harness checks \(listed); project.yml ships \(releaseType)")

        let closeOut = try String(contentsOf: root.appendingPathComponent("tools/mac-close-out.sh"), encoding: .utf8)
        #expect(closeOut.contains("tools/check-release-harness.sh --no-build"), "the Mac close-out does not run the release harness check")
    }
}
