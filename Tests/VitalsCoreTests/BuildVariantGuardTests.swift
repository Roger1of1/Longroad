import Foundation
import Testing

/// Source guards for the public release scope (docs/plans/2026-10-22-public-release-apple-watch-only.md, section 3): the WHOOP
/// path and the purchase are compile-time variants. Release (the App Store build) is public with the purchase; Internal and Debug
/// carry `LONGROAD_WHOOP`; Internal and Beta carry `LONGROAD_FREE` (no purchase; decision of 27 October 2026). The App reads the
/// flags in one place (`App/BuildVariant.swift`; the widget reads `LONGROAD_FREE` in `Widget/WidgetStoreAccess.swift`) and package
/// code never sees them. Reads project.yml and the sources, so it runs on Linux too.
///
/// Since 28 December 2026 (D-UI-34) it also holds that Release is Beta with the purchase and nothing else (`releaseIsBetaAndThePurchase`):
/// what held the scene Home, the drawn figure, the coast and the moving widget to Internal and Beta holds them to every build.
@Suite("Source: the WHOOP path and the purchase are compile-time variants")
struct BuildVariantGuardTests {

    static let flag = "LONGROAD_WHOOP"
    static let freeFlag = "LONGROAD_FREE"
    /// What the Internal build alone compiles: the drawn widget's test (the motion test when the flag got its name, 17 December 2026; the
    /// touch test since 26 December 2026) and the testers' tools.
    static let motionTestFlag = "LONGROAD_MOTION_TEST"
    /// The one line that opens such code.
    static let motionTestCondition = "#if LONGROAD_MOTION_TEST"
    /// The emergency stop of the moving widget, for a build that may not have it (`stillWidgetBuild`).
    static let stillWidgetFlag = "LONGROAD_STILL_WIDGET"

    /// Why Release and Beta may not differ, in the owner's words, and what to do instead; what a failure of the rule prints.
    static let rule = """
    The App Store build is the Beta with the purchase, and differs from it in nothing else. Roger, 28 December 2026: \
    "测试版总是要放到正式版上的，这是不用商量的" (what the test build has always goes into the App Store build; D-UI-34). \
    What is not ready for the App Store stays out of the Beta too, on its branch; what is a tester's tool goes under \
    LONGROAD_MOTION_TEST (the Internal build); what must come out in a hurry comes out of both.
    """

    /// The file scopes of Widget/DrawnFigure's sources and their neighbours whose code only the Internal build compiles
    /// (`motionTestCondition`): the touch test and, since 25 December 2026 (D-UI-25: the Beta is what people see, so nothing in it
    /// says "beta"), the drawn widget's stopwatch, its diagnostic line and what a tester picks for it to play.
    static let internalOnlyFiles: [String] = [
        "Widget/DrawnFigure/TouchTestWidget.swift", "Widget/DrawnFigure/DrawnFigureDiagnostic.swift",
        "Widget/DrawnFigure/DrawnFigureStopwatchLog.swift", "Widget/DrawnFigure/DrawnFilmDiagnostic.swift",
    ]

    /// The compilation conditions around each line of `code` (its lines, trimmed), the outermost first, as they are written; the lines
    /// of a condition's `#else` or `#elseif` stand under "not " and the condition. Until 25 December 2026 the guards took the nearest
    /// `#if` above a line for its condition, which is wrong after a condition inside another one has ended.
    static func conditions(of code: [String]) -> [[String]] {
        var open: [String] = []
        return code.map { line in
            if line.hasPrefix("#if") {
                open.append(line)
                return Array(open.dropLast())
            }
            if line.hasPrefix("#else"), let last = open.popLast() {
                open.append(last.hasPrefix("not ") ? last : "not " + last)
                return Array(open.dropLast())
            }
            if line.hasPrefix("#endif") {
                _ = open.popLast()
                return open
            }
            return open
        }
    }

    /// The files of the targets and the packages with a compilation condition that names `flag` (a comment that names it is none).
    static func readers(of flag: String) throws -> [String] {
        try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"]).filter { file in
            file.source.split(separator: "\n").contains { $0.trimmingCharacters(in: .whitespaces).hasPrefix("#") && $0.contains(flag) }
        }.map(\.path)
    }

    /// The code lines of the targets and the packages that hold one of `tokens` (comments left out), with their file, their number and
    /// the conditions around them.
    static func uses(of tokens: [String]) throws -> [(path: String, line: Int, text: String, conditions: [String])] {
        var found: [(path: String, line: Int, text: String, conditions: [String])] = []
        for file in try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"]) {
            let code: [String] = file.source.split(separator: "\n", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }
            let around: [[String]] = conditions(of: code)
            for (index, line) in code.enumerated() where !line.hasPrefix("//") && tokens.contains(where: { line.contains($0) }) {
                found.append((path: file.path, line: index + 1, text: line, conditions: around[index]))
            }
        }
        return found
    }

    /// The needles of one of the release harness's lists (each is one line of tools/check-release-harness.sh).
    static func needles(_ list: String) throws -> [String] {
        let script = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("tools/check-release-harness.sh"), encoding: .utf8
        )
        let line: Substring = try #require(script.split(separator: "\n").first { $0.hasPrefix(list + "=(") }, "\(list)")
        return line.dropFirst(list.count + 2).dropLast().split(separator: " ")
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "'")) }
    }

    @Test("The guards' reading of conditions: a line stands under every condition that is open around it, an #else's under its opposite")
    func conditionsAreRead() {
        let code = ["#if A", "a", "#if B", "b", "#else", "c", "#endif", "d", "#endif", "e"]
        let expected: [[String]] = [
            [], ["#if A"], ["#if A"], ["#if A", "#if B"], ["#if A"], ["#if A", "not #if B"], ["#if A"], ["#if A"], [], [],
        ]
        #expect(Self.conditions(of: code) == expected)
    }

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

    /// What `configuration` sets for itself anywhere in project.yml: each value under a `configs:` (or `configFiles:`) key with that name,
    /// written "<the keys above it> / <the line>". The top-level list of the configurations has no such key and is not in it.
    static func settings(of configuration: String, in lines: [String]) -> Set<String> {
        var found: Set<String> = []
        var above: [(indent: Int, key: String)] = []
        for line in lines {
            let text: String = line.trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { continue }
            let indent: Int = line.prefix { $0 == " " }.count
            while let last = above.last, last.indent >= indent { above.removeLast() }
            let keys: [String] = above.map(\.key)
            let own: Bool = zip(keys, keys.dropFirst()).contains { ["configs", "configFiles"].contains($0) && $1 == configuration }
            if own || (keys.last == "configFiles" && text.hasPrefix(configuration + ":")) {
                found.insert((keys.filter { $0 != configuration } + [text]).joined(separator: " / "))
            }
            if text.hasSuffix(":") { above.append((indent: indent, key: String(text.dropLast()))) }
        }
        return found
    }

    @Test("The guard's reading of project.yml: a configuration's own settings, the project's and a target's, with the keys above them")
    func settingsAreRead() {
        let lines = [
            "configs:", "  Beta: release", "settings:", "  base:", "    A: 1", "  configs:", "    Release:", "      A: 2", "    Beta:", "      A: 3",
            "targets:", "  App:", "    configFiles:", "      Beta: beta.xcconfig", "    settings:", "      configs:", "        Beta:", "          B: 4",
        ]
        #expect(Self.settings(of: "Release", in: lines) == ["settings / configs / A: 2"])
        #expect(Self.settings(of: "Beta", in: lines) == [
            "settings / configs / A: 3", "targets / App / configFiles / Beta: beta.xcconfig", "targets / App / settings / configs / B: 4",
        ])
    }

    /// The rule for good (Roger, 28 December 2026; `rule`). Until that day `LONGROAD_FREE` also kept the scene Home, the drawn figure, the
    /// coast and the moving widget out of Release, a caution of our own from November: the App Store build was the one without the
    /// best the app has, and nobody had decided it. So the flag says one thing, that a build has no purchase, and is read in the two files
    /// that say it to the app and to the widget; and Release and Beta may differ in that flag and in the build number's suffix, not in a
    /// setting, a left-out resource or an Info.plist. (Their schemes' names differ too: `archivesMatchTheVariants`.)
    @Test("Release is Beta and the purchase: project.yml tells them apart by LONGROAD_FREE and the build number's suffix alone, and LONGROAD_FREE is read in BuildVariant and WidgetStoreAccess and nowhere else")
    func releaseIsBetaAndThePurchase() throws {
        let lines = try Self.projectLines()
        let conditions = "settings / configs / SWIFT_ACTIVE_COMPILATION_CONDITIONS:"
        /// The conditions of a configuration, and what else it sets for itself.
        func split(_ configuration: String) -> (conditions: Set<String>, others: Set<String>) {
            let all: Set<String> = Self.settings(of: configuration, in: lines)
            let own: Set<String> = all.filter { $0.hasPrefix(conditions) }
            return (Set(own.flatMap { $0.dropFirst(conditions.count).split(separator: " ").map(String.init) }), all.subtracting(own))
        }
        let release = split("Release")
        let beta = split("Beta")
        #expect(
            beta.conditions == release.conditions.union([Self.freeFlag]) && !release.conditions.contains(Self.freeFlag),
            "Release is compiled with \(release.conditions.sorted()), Beta with \(beta.conditions.sorted()). \(Self.rule)"
        )
        let suffix: Set<String> = ["settings / configs / CURRENT_PROJECT_VERSION: ${CURRENT_PROJECT_VERSION}.2"]
        let difference: [String] = release.others.symmetricDifference(beta.others).subtracting(suffix).sorted()
        #expect(difference.isEmpty, "project.yml sets for Release or for Beta alone: \(difference). \(Self.rule)")
        #expect(!lines.contains { $0.contains("[config=") }, "a setting for one configuration by its name. \(Self.rule)")

        let readers: [String] = try Self.readers(of: Self.freeFlag)
        #expect(
            Set(readers) == ["App/BuildVariant.swift", "Widget/WidgetStoreAccess.swift"],
            "\(Self.freeFlag) says that a build has no purchase, to the app and to the widget; read in \(readers). \(Self.rule)"
        )
    }

    /// The drawn widget's touch test is a test widget (Roger of the motion test before it, 17 December 2026:
    /// "把多余的widget删掉就只剩下成品"): the builds people get, Beta and Release, register and compile none of it, and the Internal build
    /// keeps it for the simulator check (tools/widget-sim-check.sh builds Internal and touches it). So its flag is set for Internal alone
    /// and read by the test, the widget's bundle and everything else that is a tester's (D-UI-25: the Beta is what people see): the drawn
    /// widget's diagnostic line and stopwatch, what a tester picks for it to play and the figure preview, in the widget and in the app's
    /// Settings. And the Linux type-check passes each configuration the conditions project.yml gives it, so the Beta and Release without
    /// the test and the Internal with it are all type-checked before a Mac round.
    @Test("project.yml: LONGROAD_MOTION_TEST only in the Internal settings; read only by the touch test and the testers' tools; the Linux type-check passes every configuration's conditions as project.yml sets them")
    func motionTestFlagOnlyInInternal() throws {
        let lines = try Self.projectLines()
        let flagged = try Self.configurations(setting: Self.motionTestFlag, in: lines)
        #expect(flagged == ["Internal"], "LONGROAD_MOTION_TEST must be set once, for Internal: \(flagged)")

        let expected: Set<String> = Set(Self.internalOnlyFiles).union([
            "Widget/LongroadWidgetBundle.swift", "Widget/WidgetStoreAccess.swift", "Widget/DrawnFigure/DrawnFigureWidget.swift",
            "Widget/DrawnFigure/DrawnFigureRecords.swift", "Widget/DrawnFigure/DrawnFigureTimelineProvider.swift",
            "Widget/DrawnFigure/DrawnFilmTimelineProvider.swift", "Widget/DrawnFigure/DrawnFilmEntryView.swift", "App/Home/DrawnFigure.swift",
        ])
        let readers: [String] = try Self.readers(of: Self.motionTestFlag)
        #expect(Set(readers) == expected, "\(readers)")
        for path in Self.internalOnlyFiles {
            let file = try String(contentsOf: RepositorySources.root.appendingPathComponent(path), encoding: .utf8)
            #expect(file.hasPrefix(Self.motionTestCondition + "\n"), "\(path): the whole file is under the flag")
            #expect(file.hasSuffix("\n#endif\n"), "\(path): the whole file is under the flag")
        }

        // The Linux type-check (tools/linux-check/app-typecheck): each configuration's `-D` flags are project.yml's conditions
        // (the App target adds LONGROAD_APP, project.yml's `$(inherited) LONGROAD_APP`).
        let configHeader = try Regex(#"^\s+(Debug|Release|Internal|Beta):\s*$"#)
        var conditions: [String: Set<String>] = ["release": []]
        for (index, line) in lines.enumerated() where line.contains("SWIFT_ACTIVE_COMPILATION_CONDITIONS:") && !line.contains("$(inherited)") {
            let header: String = try #require(lines[..<index].last { $0.firstMatch(of: configHeader) != nil }, "\(line)")
            let name: String = String(header.trimmingCharacters(in: .whitespaces).dropLast()).lowercased()
            let value: Substring = try #require(line.split(separator: ":", maxSplits: 1).last)
            conditions[name] = Set(value.split(separator: " ").map(String.init))
        }
        #expect(Set(conditions.keys) == ["debug", "release", "internal", "beta"], "\(conditions.keys.sorted())")
        // needles.sh (18 December 2026) compiles the same eight to object code and searches them for the release harness's
        // needles: with other conditions it would search a build no Mac makes.
        let step = try Regex(#"(check|sil|emit) (Longroad|LongroadWidget) "\$OUT/src-(app|widget)" (debug|release|internal|beta)((?: -D [A-Z_]+)*) \|\|"#)
        for name in ["typecheck.sh", "silcheck.sh", "needles.sh"] {
            let script = try String(
                contentsOf: RepositorySources.root.appendingPathComponent("tools/linux-check/app-typecheck/\(name)"), encoding: .utf8
            )
            var seen: [String] = []
            for match in script.matches(of: step) {
                let module: String = String(try #require(match.output[2].substring))
                let config: String = String(try #require(match.output[4].substring))
                let flags: Set<String> = Set(
                    String(try #require(match.output[5].substring)).split(separator: " ").map(String.init).filter { $0 != "-D" }
                )
                let own: Set<String> = module == "Longroad" ? ["LONGROAD_APP"] : []
                #expect(flags == (conditions[config] ?? []).union(own), "\(name): \(module) \(config) is compiled with \(flags.sorted())")
                seen.append("\(module) \(config)")
            }
            let all: [String] = ["Longroad", "LongroadWidget"].flatMap { module in
                ["debug", "release", "internal", "beta"].map { "\(module) \($0)" }
            }
            #expect(seen == all, "\(name) compiles \(seen)")
        }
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

    /// One Hillside Walker on the Home Screen (18 December 2026; Roger, asked which of the two widgets is the finished one:
    /// "只留会动的"), in every build since 28 December 2026 (D-UI-34). The widget that moves, the drawn figure's, is the Hillside Walker's
    /// Home Screen widget: it shows the Hillside Walker's name and description and offers the two Home Screen sizes, and the painted
    /// scene's widget offers the three Lock Screen sizes only, so the gallery never shows a still Hillside Walker beside the
    /// moving one (two widgets under one name; the simulator check finds the drawn one by that name). Lose the drawn one's place in the
    /// bundle in some build and that build has no Home Screen widget at all. And the word "prototype" is in no name a person is shown.
    @Test("The Hillside Walker's sizes, the same in every build: the Home Screen's two are the drawn widget's, under the Hillside Walker's name, the Lock Screen's three the scene widget's")
    func hillsideWalkerSizes() throws {
        let scene = try String(contentsOf: RepositorySources.root.appendingPathComponent("Widget/SceneWidget.swift"), encoding: .utf8)
        let code: [String] = scene.split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.hasPrefix("//") && !$0.isEmpty }
        let homeScreen: [String] = [".systemSmall", ".systemMedium"]
        #expect(!code.contains { $0.hasPrefix("#") }, "the scene widget is the same in every build")
        #expect(code.contains("static var families: [WidgetFamily] { [.accessoryRectangular, .accessoryCircular, .accessoryInline] }"))
        #expect(code.filter { $0.contains("supportedFamilies(") } == [".supportedFamilies(Self.families)"])

        let drawn = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("Widget/DrawnFigure/DrawnFigureWidget.swift"), encoding: .utf8
        )
        let configuration: String = WidgetPlaceholderGuardTests.text(of: drawn, from: "struct DrawnFigureWidget: Widget {", to: "\n}\n")
        #expect(configuration.contains(".configurationDisplayName(WidgetCopy.displayName.text(WidgetLanguage.current))"))
        // What it is, in a sentence of its own since 25 December 2026 (D-UI-25, plan 3.8.4): it moves, unless the build's never does.
        #expect(configuration.contains(".description(Self.about.text(WidgetLanguage.current))"))
        #expect(configuration.contains(
            "DrawnFigureMotionSwitch.buildIsStill ? WidgetFacts.stillGalleryDescription : WidgetFacts.galleryDescription"
        ))
        #expect(configuration.contains(".supportedFamilies([" + homeScreen.joined(separator: ", ") + "])"), "the drawn widget's sizes")
        #expect(configuration.contains("static let kind = \"com.longroad.app.widget.drawn-prototype\""), "its kind is a stored name")

        // No name a person is shown says "prototype" (the gallery's did until this day): no code line of the targets or the package.
        for file in try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"]) {
            let shown: [String] = file.source.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.hasPrefix("//") && ($0.contains("(prototype)") || $0.contains("（原型）")) }
            #expect(shown.isEmpty, "\(file.path): \(shown)")
        }
    }

    /// Only `SceneScreenContent` chooses which Home is drawn, through `SceneHome.isChosen`: the scene Home in every build a person gets
    /// (in the public one too since 28 December 2026, D-UI-34), in DEBUG `-DVHome`. The beta builds' "Home" switch and its stored choice
    /// were removed on 23 November 2026 (UI plan lane 3 part 2, U-1 step 2). The classic Home and its example are DEBUG's alone, for the UI
    /// suite, until U-1 step 3 removes them.
    ///
    /// Who else asks: the sample day belongs to the scene Home (D-UI-25), so what leads to it asks the same question: the first run that
    /// begins on it (`OnboardingScreen`), the launch that opens on it (`AppRootView`), "How it works" (`SettingsScreen`), "What do I need?"
    /// (`HomeDetailSheet`), the end of "Look around first" in a build without it (`AppEnvironment`), and how long it stands on the first day
    /// (`AppEnvironment+ScenePort`, `FirstDayPicture`). Since later that day the pages open under Home's own picture, close up
    /// (`PagePicture`, D-UI-28), which is the scene Home's where it is Home. The list stays closed: each name on it is something the
    /// classic Home does differently, and goes with it.
    @Test("Every build a person gets draws the scene Home; only SceneScreenContent chooses, through SceneHome.isChosen; the classic Home is compiled in DEBUG alone; who else asks is a closed list")
    func onlySceneScreenContentChoosesTheHome() throws {
        let style = try String(contentsOf: RepositorySources.root.appendingPathComponent("App/Home/Scene/HomeStyle.swift"), encoding: .utf8)
        #expect(style.contains("""
            static var isChosen: Bool {
                #if DEBUG
                return DebugLaunchScreen.homeStyleIsScene
                #else
                return true
                #endif
            }
        """), "a build a person gets does not draw the scene Home. \(Self.rule)")
        let classic = try Self.uses(of: ["HomePage", "ExampleHomeScreen"]).filter { $0.text.contains(/\b(HomePage|ExampleHomeScreen)\b/) }
        #expect(classic.count >= 6, "the pattern no longer finds the classic Home: \(classic)")
        for use in classic {
            #expect(use.conditions == ["#if DEBUG"], "\(use.path):\(use.line): the classic Home in a build a person gets: \(use.conditions)")
        }
        let files = try RepositorySources.swiftFiles(in: ["App"])
        let askers: [String] = files.filter { $0.source.contains("SceneHome.isChosen") }.map(\.path)
        #expect(
            askers == [
                "App/AppEnvironment.swift", "App/Home/Detail/HomeDetailSheet.swift", "App/Home/Detail/PagePicture.swift",
                "App/Onboarding/OnboardingScreen.swift", "App/Ports/AppEnvironment+ScenePort.swift", "App/Root/AppRootView.swift",
                "App/Screens/SceneScreenContent.swift", "App/Settings/SettingsScreen.swift",
            ],
            "\(askers)"
        )
        let choosers: [String] = files.filter { file in
            let code: String = file.source.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
                .joined(separator: "\n")
            return code.contains(/\bHomePage\(/) && code.contains(/\bHomeScenePage\(/)
        }.map(\.path)
        #expect(choosers == ["App/Screens/SceneScreenContent.swift"], "draws the one or the other: \(choosers)")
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

    /// The figure preview (the daily age's phase 2, 11 November 2026) is a tester's: until 25 December 2026 the Beta had it too, since then
    /// (D-UI-25, plan 3.9) the Internal build alone. Every code line that names it sits under the testers' flag, in two files, and the
    /// release harness looks for the name in Release and in Beta.
    @Test("The figure preview is compiled in the Internal build alone, and the release harness looks for it in Release and Beta")
    func figurePreviewIsInternalOnly() throws {
        let uses = try Self.uses(of: ["FigureAgePreview"])
        for use in uses {
            #expect(use.conditions == [Self.motionTestCondition], "\(use.path):\(use.line): \(use.conditions)")
        }
        #expect(Set(uses.map(\.path)) == ["App/Home/DrawnFigure.swift", "Widget/WidgetStoreAccess.swift"])
        #expect(try Self.needles("RELEASE_AND_BETA_NEEDLES").contains("FigureAgePreview"))
        #expect(try !Self.needles("NEEDLES").contains("FigureAgePreview"), "Internal carries the preview on purpose")
    }

    /// The clip preview for the drawn widget (28 November 2026; docs/handoffs/widget-film-engine.md): "Widget clip (beta)" picks what he does
    /// whatever the day, or a layer left out, a tester's tool in the Internal build alone since 25 December 2026 (D-UI-25). Every code line
    /// that names it (the app's `DrawnFigureClipPreviewSetting` and row, the widget's `DrawnFilmPickSwitch`, their App Group key
    /// `LongroadDrawnFigureClip`) sits under the testers' flag, in the app's `DrawnFigure.swift`, the widget's `DrawnFilmDiagnostic.swift` and
    /// the timeline provider that asks it; the release harness looks for the types and the key in Release and in Beta; and the row offers what
    /// the widget's table holds (read from the widget extension's `drawn-film.json`), not a list of its own.
    @Test("The drawn widget's clip preview is compiled in the Internal build alone, the release harness looks for it in Release and Beta, and the app offers what the widget's table holds")
    func drawnFigureClipPreviewIsInternalOnly() throws {
        let tokens: [String] = ["DrawnFigureClipPreview", "DrawnFilmPickSwitch", "LongroadDrawnFigureClip"]
        let uses = try Self.uses(of: tokens)
        for use in uses {
            #expect(use.conditions.contains(Self.motionTestCondition), "\(use.path):\(use.line): \(use.conditions)")
        }
        let readers: Set<String> = [
            "App/Home/DrawnFigure.swift", "Widget/DrawnFigure/DrawnFigureDiagnostic.swift",
            "Widget/DrawnFigure/DrawnFigureTimelineProvider.swift", "Widget/DrawnFigure/DrawnFilmDiagnostic.swift",
            "Widget/DrawnFigure/DrawnFilmTimelineProvider.swift",
        ]
        #expect(Set(uses.map(\.path)) == readers)
        let outsideInternal: [String] = try Self.needles("RELEASE_AND_BETA_NEEDLES")
        for token in tokens {
            #expect(outsideInternal.contains(token), "the release harness does not look for \(token) in Release and Beta")
        }
        // The row offers what the widget's table holds (Roger, 28 November 2026: drawings stay open), never a list of its own.
        let app = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("App/Home/DrawnFigure.swift"), encoding: .utf8
        )
        #expect(app.contains("LongroadWidget.appex/drawn-film.json"), "the preview row no longer reads the widget's table")
        #expect(!app.contains("\"middle.walk\""), "the preview row spells a clip instead of reading the table")
    }

    /// The drawn widget (D-UI-21, 17 November 2026; the living one, D-UI-31, 26 December 2026) is registered in every build since 28
    /// December 2026 (D-UI-34; until then the guard kept every trace of it out of Release), and its PROVENANCE.md is out of every
    /// configuration (the widget target's `excludes`); its table and fonts are `drawnFigureFonts`'s.
    ///
    /// Its test (the touch test, `TouchTestWidget`; the motion test and the words test until 26 December 2026) is the Internal build's
    /// alone, compiled and registered only where `LONGROAD_MOTION_TEST` is set (Roger, 17 December 2026: "把多余的widget删掉就只剩下成品"),
    /// and so are the testers' tools (25 December 2026, D-UI-25): the diagnostic line, the stopwatch and its page. Their names are needles
    /// for Release and Beta. The builds people get keep the emergency stop (`DrawnFigureMotionSwitch` in the widget,
    /// `DrawnFigureMotionSetting` and its row in the app), what the widget keeps of his day (`DrawnFigureRecords`, which the app's Delete
    /// All Data removes) and the name of the stopwatch's file, to delete what the Beta's older builds wrote.
    @Test("The drawn widget is registered in every build, its touch test and the testers' tools compiled under LONGROAD_MOTION_TEST alone (none of it in the package), its provenance ships in no build, and the release harness looks for the test and the tools in Release and Beta")
    func drawnFigureWidget() throws {
        // The touch test's own names: compiled in the Internal build alone.
        let touchTestTokens: [String] = ["TouchTestWidget", "TouchTestCopy", "TouchTestDay", "(MVP)", "words-test"]
        // The testers' tools (the Internal build's alone since 25 December 2026): the diagnostic line, the stopwatch's writer in the
        // widget, its row and page in the app.
        let testerTokens: [String] = [
            "DrawnFigureDiagnostic", "DrawnFilmDiagnostic", "DrawnFigureStopwatchLog", "DrawnFigureStopwatchRow", "DrawnFigureStopwatchPage",
        ]
        for (tokens, files) in [
            (touchTestTokens, [
                "Widget/DrawnFigure/TouchTestWidget.swift", "Widget/LongroadWidgetBundle.swift", "App/Home/DrawnFigure.swift",
            ]),
            (testerTokens, [
                "Widget/DrawnFigure/DrawnFigureDiagnostic.swift", "Widget/DrawnFigure/DrawnFigureStopwatchLog.swift",
                "Widget/DrawnFigure/DrawnFigureRecords.swift", "Widget/DrawnFigure/DrawnFigureWidget.swift",
                "Widget/DrawnFigure/DrawnFilmDiagnostic.swift", "Widget/DrawnFigure/DrawnFilmEntryView.swift",
                "Widget/LongroadWidgetBundle.swift", "App/Home/DrawnFigure.swift",
            ]),
        ] {
            let uses = try Self.uses(of: tokens)
            for use in uses {
                #expect(use.conditions.contains(Self.motionTestCondition), "\(use.path):\(use.line): \(use.conditions)")
            }
            #expect(Set(uses.map(\.path)) == Set(files), "\(Set(uses.map(\.path)).sorted())")
        }
        func source(_ path: String) throws -> String {
            try String(contentsOf: RepositorySources.root.appendingPathComponent(path), encoding: .utf8)
        }
        let widget = try source("Widget/DrawnFigure/DrawnFigureWidget.swift")
        #expect(widget.contains("\"com.longroad.app.widget.drawn-prototype\""), "the widget's kind is what the release harness looks for")
        let touchTest = try source("Widget/DrawnFigure/TouchTestWidget.swift")
        #expect(touchTest.contains("\"com.longroad.app.widget.words-test\""), "the touch test's kind is what the release harness looks for")
        // Its files in the App Group: one name in the widget that writes them and in the app that reads and deletes them.
        let app = try source("App/Home/DrawnFigure.swift")
        for (path, name) in [
            ("Widget/DrawnFigure/DrawnFigureStopwatchLog.swift", "static let fileName = \"drawn-figure-stopwatch.json\""),
            ("Widget/DrawnFigure/DrawnFigureRecords.swift", "static let prefix = \"drawn-figure-life.\""),
        ] {
            let writer = try source(path)
            #expect(writer.contains(name) && app.contains(name), "the widget and the app name the file alike: \(name)")
        }
        #expect(app.contains("static let prototypeKind = \"com.longroad.app.widget.drawn-prototype\""))
        #expect(app.contains("static let touchTestKind = \"com.longroad.app.widget.words-test\""))
        let bundle = try source("Widget/LongroadWidgetBundle.swift")
        let registered: String = [
            "    var body: some Widget {", "        SceneWidget()", "        DrawnFigureWidget()",
            "        \(Self.motionTestCondition)", "        TouchTestWidget()", "        #endif", "        FocusLiveActivity()", "    }",
        ].joined(separator: "\n")
        #expect(bundle.contains(registered), "every build registers the scene, the drawn widget and the session; the test is Internal's alone")

        // The folder holds its code, its table and fonts (`drawnFigureFonts`) and where the drawings come from; no drawing of him lies
        // there any more (the still ones and their table went with the relay loops, 26 December 2026).
        let folder: String = RepositorySources.root.appendingPathComponent("Widget/DrawnFigure").path
        let files: [String] = try FileManager.default.contentsOfDirectory(atPath: folder)
            .filter { !$0.hasPrefix(".") && !Self.isDrawnFont($0) && $0 != Self.filmTable }.sorted()
        #expect(files == [
            "DrawnFigureCoast.swift", "DrawnFigureDiagnostic.swift", "DrawnFigureLooksView.swift", "DrawnFigureMinuteView.swift",
            "DrawnFigurePicture.swift", "DrawnFigureRecords.swift", "DrawnFigureStopwatchLog.swift", "DrawnFigureTimelineProvider.swift",
            "DrawnFigureTouch.swift", "DrawnFigureWidget.swift", "DrawnFilmDiagnostic.swift", "DrawnFilmEntryView.swift",
            "DrawnFilmPicture.swift", "DrawnFilmTimelineProvider.swift", "DrawnFilmView.swift", "PROVENANCE.md", "TouchTestWidget.swift",
            "WidgetAnimation-MIT.txt",
            "drawn-clips.json",
        ])
        // The notice the timer-font technique asks for in every copy goes into the widget's bundle, as the letters' OFL texts do (a .txt is a
        // resource by xcodegen's rule), word for word as it came with the example.
        let notice = try source("Widget/DrawnFigure/WidgetAnimation-MIT.txt")
        #expect(try notice == source("examples/widget-animation-mvp/Licenses/WidgetAnimation-MIT.txt"))
        // PROVENANCE.md is no resource in any configuration: the widget's source `excludes`, which no configuration overrides.
        let lines = try Self.projectLines()
        let widgetTarget = try #require(lines.firstIndex(of: "  LongroadWidget:"))
        let block: ArraySlice<String> = lines[(widgetTarget + 1)...].prefix { $0.isEmpty || $0.hasPrefix("    ") }
        let sourceExcludes: [String] = block.map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.hasPrefix("- \"") }
        #expect(sourceExcludes.contains("- \"DrawnFigure/PROVENANCE.md\""), "\(sourceExcludes)")

        let script = try source("tools/check-release-harness.sh")
        let scriptLines: [String] = script.split(separator: "\n").map(String.init)
        let needles: [String] = try Self.needles("NEEDLES")
        let outsideInternal: [String] = try Self.needles("RELEASE_AND_BETA_NEEDLES")
        #expect(!script.contains("RELEASE_ONLY_NEEDLES=("), "Release holds what Beta holds. \(Self.rule)")
        // The touch test and the testers' tools: looked for in Release and in Beta, in a list of their own, so Internal alone may hold
        // them. None is in the other lists (a needle twice would be reported twice, and one in NEEDLES would fail Internal, the build the
        // simulator check films).
        let internalOnly: [String] = [
            "TouchTestWidget", "(MVP)", "widget.words-test", "DrawnFigureDiagnostic", "DrawnFilmDiagnostic", "DrawnFigureStopwatchLog",
            "DrawnFigureStopwatchPage",
        ]
        for needle in internalOnly {
            #expect(outsideInternal.contains(needle), "the harness no longer looks for \(needle) in Release and Beta")
            #expect(!needles.contains(needle), "\(needle) is in two lists of the harness")
        }
        let searchedOutsideInternal: String = [
            "  if [ \"${config}\" != Internal ]; then", "    needles+=(\"${RELEASE_AND_BETA_NEEDLES[@]}\")", "  fi",
        ].joined(separator: "\n")
        #expect(script.contains(searchedOutsideInternal), "the harness does not search Release and Beta for what is Internal's alone")
        #expect(scriptLines.contains("DRAWN_FIGURE_WIDGET=PlugIns/LongroadWidget.appex"), "the release harness does not look in the widget")
        #expect(lines.contains("        PRODUCT_NAME: LongroadWidget"), "the widget extension is no longer LongroadWidget.appex")
        #expect(scriptLines.contains("  check_drawn_figure \"${config}\" \"${app}\""), "the release harness does not run the drawn widget's check")
    }

    /// A build whose drawn widget cannot move (25 December 2026, D-UI-25: App Review may object to how it moves, and then a build without
    /// it has to be made within a day): one more compilation condition, `LONGROAD_STILL_WIDGET`, on Release's and Beta's lines in
    /// project.yml alike (`releaseIsBetaAndThePurchase` lets neither have it alone).
    /// The widget's switch, the app's Settings row and, since 26 December 2026, the Notebook's offer of the widget (whose last step says
    /// that he answers a touch) read it and nothing else does. No configuration sets it today, and the still widget is the same view, so the
    /// flag has nothing else to turn off.
    @Test("project.yml sets LONGROAD_STILL_WIDGET nowhere today; the drawn widget's switch, the app's row for it and the widget's offer are its only readers, and the handbook says how to set it")
    func stillWidgetBuild() throws {
        let flag: String = Self.stillWidgetFlag
        #expect(try Self.projectLines().filter { $0.contains(flag) }.isEmpty)
        #expect(Set(try Self.readers(of: flag)) == [
            "Widget/DrawnFigure/DrawnFigureWidget.swift", "App/Home/DrawnFigure.swift", "App/Notebook/Hub/WidgetOfferCard.swift",
        ])
        let widget = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("Widget/DrawnFigure/DrawnFigureWidget.swift"), encoding: .utf8
        )
        let body: String = WidgetPlaceholderGuardTests.text(of: widget, from: "enum DrawnFigureMotionSwitch {", to: "\n}\n")
        #expect(body.contains("        #if \(flag)\n        true\n        #else\n        false\n        #endif\n"))
        #expect(body.contains("buildIsStill || "), "the build's switch comes before the phone's")
        let app = try String(contentsOf: RepositorySources.root.appendingPathComponent("App/Home/DrawnFigure.swift"), encoding: .utf8)
        #expect(app.contains("        #if !\(flag)\n        DrawnFigureMotionRow()"), "no row for a widget that never moves")
        let handbook = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("docs/handoffs/widget-animation.md"), encoding: .utf8
        )
        #expect(handbook.contains(flag))
    }

    /// The table of his film, which tools/widget-film bakes with its fonts.
    static let filmTable = "drawn-film.json"
    /// How the file names of the drawn widget's fonts start: his pictures' and the shutters', the ground's, and those of the clips before 1
    /// January 2027, which nothing plays any more and the film's replace. The app takes them in by these patterns.
    static let drawnFontPrefixes = ["LRFilm", "LRGround", "LRDrawn"]

    static func isDrawnFont(_ name: String) -> Bool { drawnFontPrefixes.contains { name.hasPrefix($0) } }

    /// The fonts a table names, by their files or, as the ground's, by their own names, which their files have too.
    static func fonts(namedIn table: URL) throws -> Set<String> {
        guard FileManager.default.fileExists(atPath: table.path) else { return [] }
        let text = try String(contentsOf: table, encoding: .utf8)
        let name = try Regex(#""(LR(?:Film|Ground|Drawn)[A-Za-z0-9]+-Regular)(?:\.ttf)?""#)
        return Set(text.matches(of: name).compactMap { $0.output[1].substring.map { String($0) + ".ttf" } })
    }

    /// What project.yml leaves out of a target's bundle: the app's TEST-ONLY figure bodies in every configuration but Debug, and nothing
    /// else (28 December 2026, D-UI-34: until then the base settings left the drawn figure, the coast and the fonts out of Release).
    @Test("project.yml leaves the TEST-ONLY figure bodies out of every shipping build, and nothing out of one shipping build alone")
    func leftOutResources() throws {
        let excluded: [String] = try Self.projectLines().filter { $0.contains("EXCLUDED_SOURCE_FILE_NAMES") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
        #expect(
            excluded == ["EXCLUDED_SOURCE_FILE_NAMES: \"figure-body-test_* figure-part-test_*\"", "EXCLUDED_SOURCE_FILE_NAMES: \"\""],
            "\(excluded). \(Self.rule)"
        )
    }

    /// The drawn Home's frames (1 December 2026, D-UI-23) and the coast's pictures (25 December 2026): each folder holds its table
    /// and exactly the files it names, all of them named by its pattern; project.yml takes them in as resources from that folder
    /// alone (never as sources of `path: App`), in every configuration (`leftOutResources`); the release harness requires them in the app
    /// of every shipping build.
    @Test("The scene Home's pictures: in each folder exactly the files its table names, resources in every build, and the release harness asks for them in every shipping one", arguments: [
        HomePictures(folder: "DrawnHome", table: "drawn-home.json", prefix: "drawn-home", harness: "DRAWN_HOME", check: "check_drawn_home"),
        HomePictures(folder: "Coast", table: "coast.json", prefix: "coast", harness: "COAST", check: "check_coast"),
    ])
    func homePicturesAreInEveryBuild(_ pictures: HomePictures) throws {
        let root = RepositorySources.root
        let folder = root.appendingPathComponent("App/\(pictures.folder)")
        let table = try String(contentsOf: folder.appendingPathComponent(pictures.table), encoding: .utf8)
        let named: Set<String> = Set(table.matches(of: try Regex(#""file":\s*"([^"]+)""#)).compactMap { $0.output[1].substring.map(String.init) })
        #expect(!named.isEmpty, "the table names no file")
        let present: Set<String> = Set(try FileManager.default.contentsOfDirectory(atPath: folder.path))
        #expect(present == named.union([pictures.table]), "the folder holds \(present.sorted()), the table names \(named.sorted())")
        #expect(present.allSatisfy { $0.hasPrefix(pictures.prefix) }, "all named alike, flat in the app's root: \(present.sorted())")

        let lines = try Self.projectLines()
        let appTarget = try #require(lines.firstIndex(of: "  Longroad:"))
        let app: [String] = lines[(appTarget + 1)...].prefix { $0.isEmpty || $0.hasPrefix("    ") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
        #expect(app.contains("- \"\(pictures.folder)/**\""), "the pictures would also come in through `path: App`")
        let source = try #require(app.firstIndex(of: "- path: App/\(pictures.folder)"), "the app does not bundle them")
        #expect(app[source + 1] == "buildPhase: resources", "they are not resources")

        let script = try String(contentsOf: root.appendingPathComponent("tools/check-release-harness.sh"), encoding: .utf8)
        let scriptLines: [String] = script.split(separator: "\n").map(String.init)
        #expect(scriptLines.contains("\(pictures.harness)_TABLE=\(pictures.table)"), "the release harness does not know the table")
        #expect(scriptLines.contains("  \(pictures.check) \"${config}\" \"${app}\""), "the release harness does not check them")
    }

    /// The coast behind him in the drawn widget (25 December 2026, D-UI-27): `Widget/Coast/` holds its own small table and exactly the
    /// files it names; project.yml takes them in as resources from that folder alone, in every configuration (`leftOutResources`); the
    /// release harness requires them in the widget extension of every shipping build.
    @Test("The drawn widget's coast: exactly the files its table names, bundled by the widget in every build, and the release harness asks for them in every shipping one")
    func widgetCoast() throws {
        let root = RepositorySources.root
        let folder = root.appendingPathComponent("Widget/Coast")
        let name = "coast-widget"
        let table = try String(contentsOf: folder.appendingPathComponent("\(name).json"), encoding: .utf8)
        let named: Set<String> = Set(table.matches(of: try Regex(#""file":\s*"([^"]+)""#)).compactMap { $0.output[1].substring.map(String.init) })
        #expect(!named.isEmpty, "the table names no file")
        let present: Set<String> = Set(try FileManager.default.contentsOfDirectory(atPath: folder.path))
        #expect(present == named.union(["\(name).json"]), "the folder holds \(present.sorted()), the table names \(named.sorted())")
        #expect(present.allSatisfy { $0.hasPrefix(name) }, "all named alike, flat in the extension's root: \(present.sorted())")

        let lines = try Self.projectLines()
        let target = try #require(lines.firstIndex(of: "  LongroadWidget:"))
        let widget: [String] = lines[(target + 1)...].prefix { $0.isEmpty || $0.hasPrefix("    ") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
        #expect(widget.contains("- \"Coast/**\""), "the pictures would also come in through `path: Widget`")
        let source = try #require(widget.firstIndex(of: "- path: Widget/Coast"), "the widget does not bundle them")
        #expect(widget[source + 1] == "buildPhase: resources", "they are not resources")

        let script = try String(contentsOf: root.appendingPathComponent("tools/check-release-harness.sh"), encoding: .utf8)
        #expect(script.contains("\nCOAST_WIDGET_TABLE=\(name).json\n"), "the release harness does not know the widget's table")
        #expect(
            script.contains("  check_home_pictures \"$1\" \"$2/${DRAWN_FIGURE_WIDGET}\" \"${COAST_WIDGET_TABLE}\""),
            "the release harness does not look for them in the widget extension"
        )
        // The one reader.
        let readers = try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"]).filter { $0.source.contains("\"\(name)\"") }
        #expect(readers.map(\.path) == ["Widget/DrawnFigure/DrawnFigureCoast.swift"])
    }

    /// A folder of pictures only the scene Home draws from: its name in `App/`, its table, how all its files' names begin, and how
    /// tools/check-release-harness.sh names it (its two variables' beginning, its function).
    struct HomePictures: Sendable, CustomTestStringConvertible {
        let folder: String
        let table: String
        let prefix: String
        let harness: String
        let check: String
        var testDescription: String { folder }
    }

    /// What the drawn widget plays from (1 January 2027, D-UI-35; tools/widget-film; until then the clips of tools/widget-bake): the table of his
    /// film, with each age's walk, and the fonts it names. In the folder: exactly the fonts of its tables; both targets bundle them, the app by
    /// pattern from `Widget/DrawnFigure/` (since the night of 18 November 2026, so that the system finds them whichever process draws the
    /// widget's timers), and each registers them in its own Info.plist's UIAppFonts, after the notebook's and in one order. One Info.plist a
    /// target, in every configuration, since 28 December 2026 (D-UI-34): until then Internal and Beta read a second one
    /// (`Info-Prototype.plist`) with the fonts in it. The release harness requires them, registered, in the widget and the app of every shipping
    /// build. That the film can be played is `DrawnFilmTests`'.
    @Test("The drawn widget's table and fonts, in every build: exactly the fonts the table names, bundled by the widget and the app, registered in each one's only Info.plist, and the release harness requires them, registered, in every shipping build")
    func drawnFigureFonts() throws {
        let root: URL = RepositorySources.root
        let folder: URL = root.appendingPathComponent("Widget/DrawnFigure")
        let film: URL = folder.appendingPathComponent(Self.filmTable)
        // Until the film is baked the widget draws the painted scene, and no build goes out: the release harness asks for the table.
        try withKnownIssue("the film is not baked yet: tools/widget-film writes Widget/DrawnFigure/drawn-film.json and its fonts") {
            let table = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: film)) as? [String: Any])
            let ages = try #require(table["ages"] as? [String: [String: Any]], "drawn-film.json has no ages")
            for age in ["child", "middle", "old"] {
                let channels: [String: Any] = ages[age]?["channels"] as? [String: Any] ?? [:]
                #expect(channels["walk"] != nil, "drawn-film.json has no walk of the \(age): every age is one he may look today")
            }
        } when: {
            !FileManager.default.fileExists(atPath: film.path)
        }
        let named: [String] = try Self.fonts(namedIn: film).union(Self.fonts(namedIn: folder.appendingPathComponent("drawn-clips.json"))).sorted()
        #expect(!named.isEmpty)
        let inFolder: [String] = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter(Self.isDrawnFont).sorted()
        #expect(inFolder == named, "the folder's fonts and its tables' differ")
        // No other file of the widget, the app or Shared is named so, and the app's patterns take in exactly these.
        for other in ["Widget", "Shared", "App"] {
            let enumerator = FileManager.default.enumerator(atPath: root.appendingPathComponent(other).path)
            while let path = enumerator?.nextObject() as? String {
                let name: String = URL(fileURLWithPath: path).lastPathComponent
                if Self.isDrawnFont(name) {
                    #expect(path.hasPrefix("DrawnFigure/") && named.contains(name), "\(other)/\(path)")
                }
            }
        }

        // project.yml: one Info.plist a target; the fonts come into the app from Widget/DrawnFigure by pattern, and into the widget with
        // the rest of its folder (nothing is left out: `leftOutResources`).
        let lines = try Self.projectLines()
        let plists: [String] = lines.map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.hasPrefix("INFOPLIST_FILE:") }
        #expect(plists == ["INFOPLIST_FILE: App/Info.plist", "INFOPLIST_FILE: Widget/Info.plist"], "\(plists). \(Self.rule)")
        let appTarget = try #require(lines.firstIndex(of: "  Longroad:"))
        let app: [String] = lines[(appTarget + 1)...].prefix { $0.isEmpty || $0.hasPrefix("    ") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
        let fontSource = try #require(app.firstIndex(of: "- path: Widget/DrawnFigure"), "the app does not bundle the widget's fonts")
        #expect(app[fontSource + 1] == "includes:", "the app takes in the whole folder")
        let taken: [String] = app[(fontSource + 2)...].prefix { $0.hasPrefix("- \"") }.map { String($0) }
        let patterns: [String] = Self.drawnFontPrefixes.map { "- \"\($0)*.ttf\"" }
        #expect(taken.allSatisfy(patterns.contains), "only the fonts: \(taken)")
        for (prefix, pattern) in zip(Self.drawnFontPrefixes, patterns) where named.contains(where: { $0.hasPrefix(prefix) }) {
            #expect(taken.contains(pattern), "the app does not bundle \(prefix)*.ttf")
        }

        // Each Info.plist registers exactly the table's fonts, in one order, after the notebook's (`NotebookFontTests`).
        func registered(_ path: String) throws -> [String] {
            let data = try Data(contentsOf: root.appendingPathComponent(path))
            let plist = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any], "\(path)")
            return try #require(plist["UIAppFonts"] as? [String], "\(path)")
        }
        let widgetFonts: [String] = try registered("Widget/Info.plist")
        let appFonts: [String] = try registered("App/Info.plist")
        let ours: [String] = widgetFonts.filter(Self.isDrawnFont)
        #expect(ours.sorted() == named, "Widget/Info.plist does not register the table's fonts")
        #expect(Array(widgetFonts.suffix(ours.count)) == ours, "the notebook's fonts come first")
        #expect(appFonts.count > ours.count && Array(appFonts.suffix(ours.count)) == ours, "App/Info.plist does not register the widget's fonts")
        #expect(appFonts.filter(Self.isDrawnFont) == ours)

        // The release harness: the check runs for every shipping build, and reads the fonts out of the table.
        let script = try String(contentsOf: root.appendingPathComponent("tools/check-release-harness.sh"), encoding: .utf8)
        let scriptLines: [String] = script.split(separator: "\n").map(String.init)
        #expect(scriptLines.contains("FILM_TABLE=\(Self.filmTable)"))
        #expect(scriptLines.contains("  check_film \"${config}\" \"${widget}\""), "the release harness does not check the table")
        #expect(scriptLines.contains("  check_app_film_fonts \"${config}\" \"${app}\" \"${widget}\""), "the release harness does not check the app's fonts")
        #expect(script.contains("grep -o -E '\"LR(Film|Ground)[A-Za-z0-9]+-Regular(\\.ttf)?\"'"), "the harness reads the table's fonts")
        #expect(script.contains("for age in child middle old; do"), "the release harness does not require each age")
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
