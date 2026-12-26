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
    /// The drawn widget's motion test (17 December 2026): compiled into the Internal build alone, on top of `LONGROAD_FREE`.
    static let motionTestFlag = "LONGROAD_MOTION_TEST"
    /// The one line that opens code of the motion test's: both flags, so the test never compiles without the prototype it plays.
    static let motionTestCondition = "#if LONGROAD_FREE && LONGROAD_MOTION_TEST"

    /// The file scopes of Widget/DrawnFigure's sources and their neighbours whose code only the Internal build compiles
    /// (`motionTestCondition`): the motion test and, since 25 December 2026 (D-UI-25: the Beta is what people see, so nothing in it
    /// says "beta"), the drawn widget's stopwatch, its diagnostic line, its clip preview and the figure preview.
    static let internalOnlyFiles: [String] = [
        "Widget/DrawnFigure/MotionTestWidget.swift", "Widget/DrawnFigure/WordsTestWidget.swift",
        "Widget/DrawnFigure/DrawnFigureDiagnostic.swift", "Widget/DrawnFigure/DrawnFigureStopwatchLog.swift",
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

    /// The drawn widget's motion test is a test widget (17 December 2026; Roger: "把多余的widget删掉就只剩下成品"): the build
    /// testers get, Beta, registers and compiles none of it, and the Internal build keeps it for the simulator check
    /// (tools/widget-sim-check.sh builds Internal and films it beside the prototype). So its flag is set for Internal alone,
    /// beside `LONGROAD_FREE` (the test plays the prototype's clips, which only that flag compiles), always read together with
    /// `LONGROAD_FREE`; until 25 December 2026 by the widget's bundle and the test's own file alone, since then (D-UI-25: the build
    /// testers get is what people see) also by everything else that is a tester's: the drawn widget's diagnostic line and
    /// stopwatch, its clip preview and the figure preview, in the widget and in the app's Settings. And the Linux type-check passes each
    /// configuration the conditions project.yml gives it, so the Beta without the test and the Internal with it are both
    /// type-checked before a Mac round.
    @Test("project.yml: LONGROAD_MOTION_TEST only in the Internal settings, beside LONGROAD_FREE; read only by the motion test and the testers' tools, with LONGROAD_FREE; the Linux type-check passes every configuration's conditions as project.yml sets them")
    func motionTestFlagOnlyInInternal() throws {
        let lines = try Self.projectLines()
        let flagged = try Self.configurations(setting: Self.motionTestFlag, in: lines)
        #expect(flagged == ["Internal"], "LONGROAD_MOTION_TEST must be set once, for Internal: \(flagged)")
        let settings: [String] = lines.filter { $0.contains(Self.motionTestFlag) }
        #expect(settings.allSatisfy { $0.contains(Self.freeFlag) }, "the motion test plays the prototype's clips: \(settings)")

        let packages = try RepositorySources.swiftFiles(in: ["Sources"]).filter { $0.source.contains(Self.motionTestFlag) }.map(\.path)
        #expect(packages.isEmpty, "package code reads the build flag: \(packages)")
        let readers = try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared"]).filter { $0.source.contains(Self.motionTestFlag) }
        let expected: Set<String> = Set(Self.internalOnlyFiles).union([
            "Widget/LongroadWidgetBundle.swift", "Widget/WidgetStoreAccess.swift", "Widget/DrawnFigure/DrawnFigureWidget.swift",
            "Widget/DrawnFigure/DrawnFigurePicture.swift", "App/Home/DrawnFigure.swift",
        ])
        #expect(Set(readers.map(\.path)) == expected, "\(readers.map(\.path))")
        for file in readers {
            let conditions: [String] = file.source.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { $0.hasPrefix("#") && $0.contains(Self.motionTestFlag) }
            #expect(!conditions.isEmpty && conditions.allSatisfy { $0 == Self.motionTestCondition }, "\(file.path): \(conditions)")
        }
        for path in Self.internalOnlyFiles {
            let file = try String(contentsOf: RepositorySources.root.appendingPathComponent(path), encoding: .utf8)
            #expect(file.hasPrefix(Self.motionTestCondition + "\n"), "\(path): the whole file is under both flags")
            #expect(file.hasSuffix("\n#endif\n"), "\(path): the whole file is under both flags")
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

    /// Since the daily age's phase 2 (11 November 2026) the beta builds' figure preview is compiled only under the flag, so the
    /// public Release build has none of it: the app's `DrawnFigure.swift` holds the whole preview, the widget reads its key in
    /// `WidgetStoreAccess`. Since 13 November 2026 (product v3) `HomeStyle.swift` reads it for which Home is drawn (since 23
    /// November 2026 the purchase-free builds always draw the scene Home) and the Notebook's count. Since 17 November 2026 the
    /// widget's drawn-figure prototype (D-UI-21) is compiled and registered only under it too:
    /// `Widget/DrawnFigure/DrawnFigureWidget.swift` holds the whole widget, `LongroadWidgetBundle` registers it; since 18 November
    /// 2026 its moving loop is `Widget/DrawnFigure/DrawnFigureLoopView.swift`, compiled under the flag too, and since that
    /// night its motion test, `Widget/DrawnFigure/MotionTestWidget.swift`; since 20 November 2026 their words and diagnostic line,
    /// `Widget/DrawnFigure/DrawnFigureDiagnostic.swift` (until then in WidgetCore). Since 18 December 2026 `Widget/SceneWidget.swift`
    /// reads it too, for the sizes the painted scene's widget offers (`hillsideWalkerSizesByBuild`). Since 25 December 2026 (D-UI-25)
    /// the drawn widget's picture, its words, the intent of a touch on it, its stopwatch, its words test and the coast behind him are
    /// files of their own.
    @Test("Sources: package code never reads LONGROAD_FREE (the App passes a Bool); the App reads it only in BuildVariant, DrawnFigure and HomeStyle, the widget only in WidgetStoreAccess, the scene widget's sizes and the drawn-figure widget")
    func freeFlagReadInOnePlacePerTarget() throws {
        let packages = try RepositorySources.swiftFiles(in: ["Sources"]).filter { $0.source.contains(Self.freeFlag) }.map(\.path)
        #expect(packages.isEmpty, "package code reads the build flag: \(packages)")
        let targets = try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared"])
            .filter { $0.source.contains(Self.freeFlag) }.map(\.path)
        let expected: Set<String> = [
            "App/BuildVariant.swift", "App/Home/DrawnFigure.swift", "App/Home/Scene/HomeStyle.swift", "Widget/WidgetStoreAccess.swift",
            "Widget/LongroadWidgetBundle.swift", "Widget/DrawnFigure/DrawnFigureWidget.swift", "Widget/DrawnFigure/DrawnFigureLoopView.swift",
            "Widget/DrawnFigure/MotionTestWidget.swift", "Widget/DrawnFigure/DrawnFigureDiagnostic.swift", "Widget/SceneWidget.swift",
            "Widget/DrawnFigure/DrawnFigurePicture.swift", "Widget/DrawnFigure/DrawnFigureWords.swift",
            "Widget/DrawnFigure/DrawnFigureStopwatchLog.swift", "Widget/Intents/PictureWordsIntent.swift",
            "Widget/DrawnFigure/WordsTestWidget.swift", "Widget/DrawnFigure/DrawnFigureCoast.swift",
        ]
        #expect(Set(targets) == expected, "\(targets)")
    }

    /// One Hillside Walker on the Home Screen (18 December 2026; Roger, asked which of the two widgets is the finished one:
    /// "只留会动的"). In the Internal and Beta builds the widget that moves, the drawn figure's, is the Hillside Walker's Home
    /// Screen widget: it shows the Hillside Walker's name and description and offers the two Home Screen sizes, and the painted
    /// scene's widget offers the three Lock Screen sizes only, so the gallery never shows a still Hillside Walker beside the
    /// moving one (two widgets under one name; the simulator check finds the drawn one by that name). The public Release build,
    /// which has no drawn widget, keeps all five sizes on the painted scene's: lose that branch and the App Store build has no
    /// Home Screen widget at all. And the word "prototype" is in no name a person is shown.
    @Test("The Hillside Walker's sizes: Internal and Beta give the Home Screen's two to the drawn widget, under the Hillside Walker's name, and keep the Lock Screen's three on the scene widget; Release keeps all five on the scene widget")
    func hillsideWalkerSizesByBuild() throws {
        let scene = try String(contentsOf: RepositorySources.root.appendingPathComponent("Widget/SceneWidget.swift"), encoding: .utf8)
        let code: [String] = scene.split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.hasPrefix("//") && !$0.isEmpty }
        let opening: Int = try #require(code.firstIndex(of: "#if LONGROAD_FREE"), "the scene widget no longer reads the flag")
        let otherwise: Int = try #require(code[opening...].firstIndex(of: "#else"))
        let closing: Int = try #require(code[otherwise...].firstIndex(of: "#endif"))
        #expect(code.filter { $0.hasPrefix("#if") || $0.hasPrefix("#elseif") }.count == 1, "one condition, the sizes'")
        let lockScreen: [String] = [".accessoryRectangular", ".accessoryCircular", ".accessoryInline"]
        let homeScreen: [String] = [".systemSmall", ".systemMedium"]
        func families(_ lines: ArraySlice<String>) throws -> [String] {
            #expect(lines.count == 1, "\(lines)")
            let line: String = try #require(lines.first)
            let prefix = "static var families: [WidgetFamily] { ["
            let suffix = "] }"
            #expect(line.hasPrefix(prefix) && line.hasSuffix(suffix), "\(line)")
            return line.dropFirst(prefix.count).dropLast(suffix.count).split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
        }
        let inTestBuilds: [String] = try families(code[(opening + 1)..<otherwise])
        let inRelease: [String] = try families(code[(otherwise + 1)..<closing])
        #expect(inTestBuilds == lockScreen, "Internal and Beta: the Lock Screen sizes only")
        #expect(inRelease == homeScreen + lockScreen, "Release: all five sizes")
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

    /// Only `SceneScreenContent` chooses which Home is drawn, through `SceneHome.isChosen` (false in the public build). The beta
    /// builds' "Home" switch and its stored choice were removed on 23 November 2026 (UI plan lane 3 part 2, U-1 step 2).
    ///
    /// Until 25 December 2026 it was also the only file to ask. The sample day belongs to the scene Home (D-UI-25), so what leads to
    /// it asks the same question: the first run that begins on it (`OnboardingScreen`), the launch that opens on it (`AppRootView`),
    /// "How it works" (`SettingsScreen`), "What do I need?" (`HomeDetailSheet`), the end of "Look around first" in a build
    /// without it (`AppEnvironment`), and how long it stands on the first day (`AppEnvironment+ScenePort`, `FirstDayPicture`). Since later
    /// that day the pages open under Home's own picture, close up (`PagePicture`, D-UI-28), which is the scene Home's where it is Home. The
    /// list stays closed: each name on it is something the public build does differently.
    @Test("Only SceneScreenContent chooses the Home, through SceneHome.isChosen; who else asks is a closed list")
    func onlySceneScreenContentChoosesTheHome() throws {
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

    /// The beta builds' record of the scene Home's hint, "Tap the road, the sky or the person" (25 December 2026; until then the count
    /// of the Notebook's openings, which ended the line under the grabber): the public build never draws the scene Home, so the record
    /// and its user-defaults key are compiled only under the flag, in `HomeStyle.swift`, and the release harness looks for both names in
    /// Release only.
    @Test("The scene Home's hint is recorded only under LONGROAD_FREE, in HomeStyle.swift, and the release harness looks for it in Release only")
    func touchHintIsBetaOnly() throws {
        let script = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("tools/check-release-harness.sh"), encoding: .utf8
        )
        let lines = script.split(separator: "\n").map(String.init)
        let releaseOnly = try #require(lines.first { $0.hasPrefix("RELEASE_ONLY_NEEDLES=(") })
        let needles = try #require(lines.first { $0.hasPrefix("NEEDLES=(") })
        let tokens: [String] = ["TouchHintStore", "LongroadTouchHint"]
        for token in tokens {
            #expect(releaseOnly.contains(token), "\(token)")
            #expect(!needles.contains(token), "Beta and Internal keep the record on purpose: \(token) is not a needle for every build")
        }
        var readers: Set<String> = []
        for file in try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"]) {
            let code = file.source.split(separator: "\n", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            for (index, line) in code.enumerated() where !line.hasPrefix("//") && tokens.contains(where: { line.contains($0) }) {
                readers.insert(file.path)
                let opening = try #require(code[..<index].lastIndex { $0.hasPrefix("#if") }, "\(file.path):\(index + 1)")
                #expect(code[opening] == "#if LONGROAD_FREE", "\(file.path):\(index + 1)")
                #expect(!code[opening..<index].contains { $0.hasPrefix("#else") || $0.hasPrefix("#elseif") || $0.hasPrefix("#endif") },
                        "\(file.path):\(index + 1)")
            }
        }
        #expect(readers == ["App/Home/Scene/HomeStyle.swift"], "\(readers.sorted())")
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
    /// (D-UI-25, plan 3.9) the Internal build alone. Every code line that names it sits under both flags, in the two files that may read
    /// them, and the release harness looks for the name in Release and in Beta.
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

    /// The clip preview for the drawn-figure widget (28 November 2026, docs/handoffs/drawn-ages.md): "Widget clip (beta)" picks one of
    /// the drawn packs for the widget to play whatever the day, a tester's tool in the Internal build alone since 25 December 2026
    /// (D-UI-25). Every code line that names it (the app's `DrawnFigureClipPreviewSetting` and row, the widget's
    /// `DrawnFigureClipPreviewSwitch`, their App Group key `LongroadDrawnFigureClip`) sits under both flags, in the app's
    /// `DrawnFigure.swift`, the widget's `DrawnFigureDiagnostic.swift` and the `DrawnFigurePicture.swift` that asks it; the release
    /// harness looks for the type and the key in Release and in Beta; and the row lists the packs the widget's table holds (read from
    /// the widget extension's `drawn-loops.json`), not a list of its own.
    @Test("The drawn widget's clip preview is compiled in the Internal build alone, the release harness looks for it in Release and Beta, and the app offers the packs the widget's table holds")
    func drawnFigureClipPreviewIsInternalOnly() throws {
        let tokens: [String] = ["DrawnFigureClipPreview", "LongroadDrawnFigureClip"]
        let uses = try Self.uses(of: tokens)
        for use in uses {
            #expect(use.conditions.contains(Self.motionTestCondition), "\(use.path):\(use.line): \(use.conditions)")
        }
        let readers: Set<String> = [
            "App/Home/DrawnFigure.swift", "Widget/DrawnFigure/DrawnFigureDiagnostic.swift", "Widget/DrawnFigure/DrawnFigurePicture.swift",
        ]
        #expect(Set(uses.map(\.path)) == readers)
        let outsideInternal: [String] = try Self.needles("RELEASE_AND_BETA_NEEDLES")
        for token in tokens {
            #expect(outsideInternal.contains(token), "the release harness does not look for \(token) in Release and Beta")
        }
        // The row offers what the widget's table holds (Roger, 28 November 2026: packs stay open), never a list of its own.
        let app = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("App/Home/DrawnFigure.swift"), encoding: .utf8
        )
        #expect(app.contains("LongroadWidget.appex/drawn-loops.json"), "the preview row no longer reads the widget's table")
        #expect(!app.contains("\"middle.walk\""), "the preview row spells a pack instead of reading the table")
    }

    /// The widget's drawn-figure prototype (D-UI-21, 17 November 2026) must leave no trace in the public Release build: every code
    /// line that names it sits inside `#if LONGROAD_FREE`, its drawings are left out of every configuration but Internal and Beta
    /// (project.yml, `EXCLUDED_SOURCE_FILE_NAMES` on the widget target), its PROVENANCE.md out of every configuration (the widget
    /// target's `excludes`), and the release harness looks for its kind and its table in Release only and requires the table and
    /// its drawings in Internal's and Beta's widget. Its motion test (the night of 18 November 2026, `MotionTestWidget`) was the
    /// same until 17 December 2026 (Roger: "把多余的widget删掉就只剩下成品"): since then it is a test widget of the Internal build
    /// alone, compiled and registered only where `LONGROAD_MOTION_TEST` is set too, its type name and its name's "(MVP)" needles
    /// of the harness for Release and for Beta (its kind too since 25 December 2026: until then the Beta's stopwatch page named
    /// it). Since 20 November 2026 (the outside review's W-2 and W-4) the package sources are scanned too
    /// (`Sources/`, which every build links: the widgets' words and diagnostic moved out of WidgetCore into
    /// `Widget/DrawnFigure/DrawnFigureDiagnostic.swift`), and so are the widgets' words and the kill switch
    /// (`DrawnFigureMotionSwitch` in the widget, `DrawnFigureMotionSetting` and its row in the app's `DrawnFigure.swift`), each
    /// a Release-only needle. Since 25 December 2026 (D-UI-25) the diagnostic, the stopwatch and its page are the Internal build's
    /// alone, needles for Release and Beta; the Beta keeps the emergency stop, and the name of the stopwatch's file, to delete what
    /// its older builds wrote.
    @Test("The drawn-figure prototype widget, its words and its kill switch are compiled only under LONGROAD_FREE and its motion test only under LONGROAD_MOTION_TEST too (none of it in the package), its drawings ship only in Internal and Beta (and must be there), its provenance in none, and the release harness looks for the prototype in Release only and for the motion test and the testers' tools in Release and Beta")
    func drawnFigurePrototypeIsBetaOnly() throws {
        // The motion test's own names (17 December 2026): compiled only where both flags are set, the Internal build.
        let motionTestTokens: [String] = [
            "MotionTestWidget", "MotionTestView", "MotionTestProbes", "MotionTestProvider", "MotionTestCopy", "(MVP)", "motion-test",
            // The words test (25 December 2026, D-UI-25): the drawn widget over a made-up morning, for the touch.
            "WordsTestWidget", "WordsTestCopy", "WordsTestDay", "words-test",
        ]
        // The drawn widget's tester's tools (the Internal build's alone since 25 December 2026): the diagnostic line, the stopwatch's
        // writer in the widget, its row and page in the app.
        let testerTokens: [String] = [
            "DrawnFigureDiagnostic", "DrawnFigureStopwatchLog", "DrawnFigureStopwatchRow", "DrawnFigureStopwatchPage",
        ]
        // The drawn widget's own.
        let prototypeTokens: [String] = [
            "DrawnFigureWidget", "DrawnFigureEntryView", "DrawnFigureArt", "drawn-prototype", "DrawnFigureClipView",
            "DrawnFigureLightScene", "DrawnFigurePicture", "DrawnFigureWords", "PictureWordsIntent",
            "DrawnFigureMotionSwitch", "DrawnFigureMotionSetting", "DrawnFigureMotionRow",
            "LongroadDrawnFigureStill", "DrawnFigureTimelineProvider", "DrawnFigureWarmUp",
            // The stopwatch's file (27 November 2026): the Beta deletes what its builds before 25 December 2026 wrote.
            "DrawnFigureStopwatchFile", "drawn-figure-stopwatch", "DrawnFigureFirstFrame",
        ]
        var readers: Set<String> = []
        for use in try Self.uses(of: prototypeTokens) {
            readers.insert(use.path)
            let compiled: Bool = use.conditions.contains { $0.hasPrefix("#if LONGROAD_FREE") }
            #expect(compiled, "\(use.path):\(use.line): \(use.conditions)")
        }
        let expectedReaders: Set<String> = [
            "Widget/DrawnFigure/DrawnFigureLoopView.swift", "Widget/DrawnFigure/DrawnFigureWidget.swift", "Widget/LongroadWidgetBundle.swift",
            "Widget/DrawnFigure/MotionTestWidget.swift", "Widget/DrawnFigure/DrawnFigureDiagnostic.swift", "App/Home/DrawnFigure.swift",
            "Widget/DrawnFigure/DrawnFigurePicture.swift", "Widget/DrawnFigure/DrawnFigureWords.swift",
            "Widget/DrawnFigure/DrawnFigureStopwatchLog.swift", "Widget/Intents/PictureWordsIntent.swift",
            "Widget/DrawnFigure/WordsTestWidget.swift",
        ]
        #expect(readers == expectedReaders, "\(readers.sorted())")
        for (tokens, files) in [
            (motionTestTokens, [
                "Widget/DrawnFigure/MotionTestWidget.swift", "Widget/DrawnFigure/WordsTestWidget.swift", "Widget/LongroadWidgetBundle.swift",
                "App/Home/DrawnFigure.swift",
            ]),
            (testerTokens, Self.internalOnlyFiles.filter { $0 != "Widget/DrawnFigure/WordsTestWidget.swift" } + [
                "Widget/LongroadWidgetBundle.swift", "Widget/DrawnFigure/DrawnFigureWidget.swift", "App/Home/DrawnFigure.swift",
            ]),
        ] {
            let uses = try Self.uses(of: tokens)
            for use in uses {
                #expect(use.conditions.contains(Self.motionTestCondition), "\(use.path):\(use.line): \(use.conditions)")
            }
            #expect(Set(uses.map(\.path)) == Set(files), "\(Set(uses.map(\.path)).sorted())")
        }
        let widget = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("Widget/DrawnFigure/DrawnFigureWidget.swift"), encoding: .utf8
        )
        #expect(widget.contains("\"com.longroad.app.widget.drawn-prototype\""), "the widget's kind is what the release harness looks for")
        let motionTest = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("Widget/DrawnFigure/MotionTestWidget.swift"), encoding: .utf8
        )
        #expect(motionTest.contains("\"com.longroad.app.widget.motion-test\""), "the motion test's kind is what the release harness looks for")
        // The stopwatch's file: one name in the widget that writes it and the app that reads and deletes it, a Release-only needle
        // with the writer's and the page's type names (27 November 2026; the needles below).
        let app = try String(contentsOf: RepositorySources.root.appendingPathComponent("App/Home/DrawnFigure.swift"), encoding: .utf8)
        let stopwatch = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("Widget/DrawnFigure/DrawnFigureStopwatchLog.swift"), encoding: .utf8
        )
        let fileName = "static let fileName = \"drawn-figure-stopwatch.json\""
        #expect(stopwatch.contains(fileName) && app.contains(fileName), "the widget and the app name the stopwatch's file alike")
        #expect(app.contains("static let prototypeKind = \"com.longroad.app.widget.drawn-prototype\""))
        #expect(app.contains("static let motionTestKind = \"com.longroad.app.widget.motion-test\""))
        let bundle = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("Widget/LongroadWidgetBundle.swift"), encoding: .utf8
        )
        let registered: String = [
            "        #if LONGROAD_FREE", "        DrawnFigureWidget()", "        #endif",
            "        \(Self.motionTestCondition)", "        MotionTestWidget()", "        WordsTestWidget()", "        #endif",
        ].joined(separator: "\n")
        #expect(bundle.contains(registered), "the prototype is registered under LONGROAD_FREE, its two tests under both flags")

        // project.yml: the widget target leaves the drawings out by name, and only Internal and Beta take them in.
        let folder: String = RepositorySources.root.appendingPathComponent("Widget/DrawnFigure").path
        let files: [String] = try FileManager.default.contentsOfDirectory(atPath: folder).filter { !$0.hasPrefix(".") }.sorted()
        // The loops' fonts and their table (18 November 2026) are the other drawn-figure test's; Info-Prototype.plist is no resource.
        let loopFiles: Set<String> = Set(files.filter { $0 == "drawn-loops.json" || $0.hasPrefix(Self.drawnLoopFontPrefix) })
        let drawings: [String] = files.filter {
            !$0.hasSuffix(".swift") && $0 != "PROVENANCE.md" && $0 != "Info-Prototype.plist" && !loopFiles.contains($0)
        }
        #expect(
            files.filter { $0.hasSuffix(".swift") }
                == [
                    "DrawnFigureCoast.swift", "DrawnFigureDiagnostic.swift", "DrawnFigureLoopView.swift", "DrawnFigurePicture.swift",
                    "DrawnFigureStopwatchLog.swift", "DrawnFigureWidget.swift", "DrawnFigureWords.swift", "MotionTestWidget.swift",
                    "WordsTestWidget.swift",
                ]
        )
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
        // The coast behind him is `widgetCoastIsBetaOnly`'s.
        let stillNames: [String] = baseNames.filter { !["drawn-loops.json", Self.drawnLoopFontPattern, Self.coastPattern].contains($0) }
        #expect(stillNames.sorted() == drawings, "the widget's base settings leave out \(baseNames.sorted()), the folder has \(drawings)")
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
        let needles: [String] = try Self.needles("NEEDLES")
        let releaseOnly: [String] = try Self.needles("RELEASE_ONLY_NEEDLES")
        let outsideInternal: [String] = try Self.needles("RELEASE_AND_BETA_NEEDLES")
        for needle in ["drawn-prototype", "drawn-standing", "LongroadDrawnFigureStill", "drawn-figure-stopwatch"] {
            #expect(releaseOnly.contains(needle), "\(needle)")
            #expect(!needles.contains(needle), "Beta and Internal carry the drawn widget on purpose: \(needle) is not a needle for every build")
        }
        // The motion test (17 December 2026) and the testers' tools (25 December 2026): looked for in Release and in Beta, in a list of
        // its own, so Internal alone may hold them. None is in the other lists (a needle twice would be reported twice, and one in
        // NEEDLES would fail Internal, the build the simulator check films them in).
        let internalOnly: [String] = [
            "MotionTestWidget", "(MVP)", "widget.motion-test", "WordsTestWidget", "DrawnFigureDiagnostic", "DrawnFigureStopwatchLog",
            "DrawnFigureStopwatchPage",
        ]
        for needle in internalOnly {
            #expect(outsideInternal.contains(needle), "the harness no longer looks for \(needle) in Release and Beta")
            #expect(!needles.contains(needle) && !releaseOnly.contains(needle), "\(needle) is in two lists of the harness")
        }
        let searchedOutsideInternal: String = [
            "  if [ \"${config}\" != Internal ]; then", "    needles+=(\"${RELEASE_AND_BETA_NEEDLES[@]}\")", "  fi",
        ].joined(separator: "\n")
        #expect(script.contains(searchedOutsideInternal), "the harness does not search Release and Beta for what is Internal's alone")
        // Internal and Beta: the harness requires the table and every drawing it names in the widget extension.
        #expect(scriptLines.contains("DRAWN_FIGURE_TABLE=drawn-figure.json"), "the release harness does not name the drawings' table")
        #expect(scriptLines.contains("DRAWN_FIGURE_WIDGET=PlugIns/LongroadWidget.appex"), "the release harness does not look in the widget")
        #expect(lines.contains("        PRODUCT_NAME: LongroadWidget"), "the widget extension is no longer LongroadWidget.appex")
        #expect(scriptLines.contains("  check_drawn_figure \"${config}\" \"${app}\""), "the release harness does not run the drawn-figure check")
    }

    /// A build whose drawn widget cannot move (25 December 2026, D-UI-25: App Review may object to how it moves, and then a Beta without
    /// it has to be made within a day): one more compilation condition, `LONGROAD_STILL_WIDGET`, on a configuration's line in project.yml.
    /// The widget's switch and the app's Settings row read it and nothing else does. No configuration sets it today, and the still
    /// widget is the same view with the same words, so the flag has nothing else to turn off.
    @Test("project.yml sets LONGROAD_STILL_WIDGET nowhere today; the drawn widget's switch and the app's row for it are its only readers, and the handbook says how to set it")
    func stillWidgetBuild() throws {
        let flag = "LONGROAD_STILL_WIDGET"
        #expect(try Self.projectLines().filter { $0.contains(flag) }.isEmpty)
        let readers = try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"]).filter { file in
            file.source.split(separator: "\n").contains { $0.trimmingCharacters(in: .whitespaces).hasPrefix("#") && $0.contains(flag) }
        }
        #expect(Set(readers.map(\.path)) == ["Widget/DrawnFigure/DrawnFigureWidget.swift", "App/Home/DrawnFigure.swift"])
        let widget = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("Widget/DrawnFigure/DrawnFigureWidget.swift"), encoding: .utf8
        )
        let body: String = WidgetPlaceholderGuardTests.text(of: widget, from: "enum DrawnFigureMotionSwitch {", to: "\n}\n")
        #expect(body.contains("        #if \(flag)\n        true\n        #else\n        false\n        #endif\n"))
        #expect(body.contains("buildIsStill || "), "the build's switch comes before the phone's")
        let app = try String(contentsOf: RepositorySources.root.appendingPathComponent("App/Home/DrawnFigure.swift"), encoding: .utf8)
        #expect(app.contains("        #if LONGROAD_FREE && !\(flag)\n        DrawnFigureMotionRow()"), "no row for a widget that never moves")
        let handbook = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("docs/handoffs/widget-animation.md"), encoding: .utf8
        )
        #expect(handbook.contains(flag))
    }

    /// The file names of the drawn clips' fonts start with this (`LRDrawnWalk0-Regular.ttf`, `LRDrawnPulse2-Regular.ttf`: the
    /// PostScript names tools/widget-bake/drawn_bake.py gives them), and project.yml leaves them out by this pattern.
    static let drawnLoopFontPrefix = "LRDrawn"
    static let drawnLoopFontPattern = "LRDrawn*.ttf"
    /// The drawn Home's files (`drawn-home.json` and `drawn-home-<clip>.frames`, tools/drawn-home/pack.py): Release leaves them
    /// out by this pattern.
    static let drawnHomePattern = "drawn-home*"
    /// The coast's files (`coast.json` and `coast-*.webp`, and the widget's `coast-widget*`, tools/coast/bake.py): Release leaves them out
    /// by this pattern.
    static let coastPattern = "coast*"

    /// The drawn Home's frames (1 December 2026, D-UI-23) and the coast's pictures (25 December 2026): each folder holds its table
    /// and exactly the files it names, all of them named by its pattern; project.yml takes them in as resources from that folder
    /// alone (never as sources of `path: App`) and leaves them out of Release only (the base setting; Debug, Internal and Beta
    /// name other files); the release harness refuses them in Release and requires them in Internal's and Beta's app.
    @Test("The scene Home's pictures: in each folder exactly the files its table names, resources in Debug, Internal and Beta, never in Release, and the release harness checks both", arguments: [
        HomePictures(folder: "DrawnHome", table: "drawn-home.json", prefix: "drawn-home", harness: "DRAWN_HOME", check: "check_drawn_home"),
        HomePictures(folder: "Coast", table: "coast.json", prefix: "coast", harness: "COAST", check: "check_coast"),
    ])
    func homePicturesAreNotInRelease(_ pictures: HomePictures) throws {
        let root = RepositorySources.root
        let pattern: String = pictures.prefix + "*"
        let folder = root.appendingPathComponent("App/\(pictures.folder)")
        let table = try String(contentsOf: folder.appendingPathComponent(pictures.table), encoding: .utf8)
        let named: Set<String> = Set(table.matches(of: try Regex(#""file":\s*"([^"]+)""#)).compactMap { $0.output[1].substring.map(String.init) })
        #expect(!named.isEmpty, "the table names no file")
        let present: Set<String> = Set(try FileManager.default.contentsOfDirectory(atPath: folder.path))
        #expect(present == named.union([pictures.table]), "the folder holds \(present.sorted()), the table names \(named.sorted())")
        #expect(present.allSatisfy { $0.hasPrefix(pictures.prefix) }, "a file Release would not leave out: \(present.sorted())")

        let lines = try Self.projectLines()
        let appTarget = try #require(lines.firstIndex(of: "  Longroad:"))
        let app: [String] = lines[(appTarget + 1)...].prefix { $0.isEmpty || $0.hasPrefix("    ") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
        #expect(app.contains("- \"\(pictures.folder)/**\""), "the pictures would also come in through `path: App`")
        let source = try #require(app.firstIndex(of: "- path: App/\(pictures.folder)"), "the app does not bundle them")
        #expect(app[source + 1] == "buildPhase: resources", "they are not resources")
        let excluded: [[Substring]] = app.filter { $0.hasPrefix("EXCLUDED_SOURCE_FILE_NAMES:") }
            .map { $0.split { " \"".contains($0) } }
        #expect(excluded.first?.contains(Substring(pattern)) == true, "Release (the base setting) does not leave them out: \(excluded)")
        #expect(
            excluded.dropFirst().allSatisfy { names in !names.contains { $0.hasPrefix(pictures.prefix) } },
            "a test build leaves them out: \(excluded)"
        )
        // The pattern reaches the app's code too: a Swift file named so would not be compiled in Release.
        let code: [String] = try RepositorySources.swiftFiles(in: ["App", "Shared"]).map { ($0.path as NSString).lastPathComponent }
        #expect(code.filter { $0.lowercased().hasPrefix(pictures.prefix) }.isEmpty)

        let script = try String(contentsOf: root.appendingPathComponent("tools/check-release-harness.sh"), encoding: .utf8)
        let scriptLines: [String] = script.split(separator: "\n").map(String.init)
        #expect(scriptLines.contains("\(pictures.harness)_TABLE=\(pictures.table)"), "the release harness does not know the table")
        #expect(scriptLines.contains("\(pictures.harness)_FILES='\(pattern)'"), "the release harness does not know the files")
        #expect(scriptLines.contains("  \(pictures.check) \"${config}\" \"${app}\""), "the release harness does not check them")
    }

    /// The coast behind him in the drawn widget (25 December 2026, D-UI-27): `Widget/Coast/` holds its own small table and exactly the
    /// files it names; project.yml takes them in as resources from that folder alone and leaves them out of every configuration but
    /// Internal and Beta, as the drawn figure's own files are; the release harness refuses them in Release (its search there goes
    /// through the whole app) and requires them in Internal's and Beta's widget extension.
    @Test("The drawn widget's coast: exactly the files its table names, bundled by Internal's and Beta's widget alone, and the release harness checks both")
    func widgetCoastIsBetaOnly() throws {
        let root = RepositorySources.root
        let folder = root.appendingPathComponent("Widget/Coast")
        let name = "coast-widget"
        let table = try String(contentsOf: folder.appendingPathComponent("\(name).json"), encoding: .utf8)
        let named: Set<String> = Set(table.matches(of: try Regex(#""file":\s*"([^"]+)""#)).compactMap { $0.output[1].substring.map(String.init) })
        #expect(!named.isEmpty, "the table names no file")
        let present: Set<String> = Set(try FileManager.default.contentsOfDirectory(atPath: folder.path))
        #expect(present == named.union(["\(name).json"]), "the folder holds \(present.sorted()), the table names \(named.sorted())")
        #expect(present.allSatisfy { $0.hasPrefix(name) }, "a file Release would not leave out: \(present.sorted())")

        let lines = try Self.projectLines()
        let target = try #require(lines.firstIndex(of: "  LongroadWidget:"))
        let widget: [String] = lines[(target + 1)...].prefix { $0.isEmpty || $0.hasPrefix("    ") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
        #expect(widget.contains("- \"Coast/**\""), "the pictures would also come in through `path: Widget`")
        let source = try #require(widget.firstIndex(of: "- path: Widget/Coast"), "the widget does not bundle them")
        #expect(widget[source + 1] == "buildPhase: resources", "they are not resources")
        let excluded: [[Substring]] = widget.filter { $0.hasPrefix("EXCLUDED_SOURCE_FILE_NAMES:") }.map { $0.split { " \"".contains($0) } }
        #expect(excluded.first?.contains(Substring(Self.coastPattern)) == true, "Release and Debug do not leave them out: \(excluded)")
        #expect(excluded.dropFirst().allSatisfy { $0.count == 1 } && excluded.count == 3, "Internal or Beta leaves something out: \(excluded)")
        // The pattern reaches the widget's code too: a Swift file named so would not be compiled in Release.
        let code: [String] = try RepositorySources.swiftFiles(in: ["Widget", "Shared"]).map { ($0.path as NSString).lastPathComponent }
        #expect(code.filter { $0.lowercased().hasPrefix("coast") }.isEmpty)

        let script = try String(contentsOf: root.appendingPathComponent("tools/check-release-harness.sh"), encoding: .utf8)
        #expect(script.contains("\nCOAST_WIDGET_TABLE=\(name).json\n"), "the release harness does not know the widget's table")
        #expect(
            script.contains("check_home_pictures \"$1\" \"$2/${DRAWN_FIGURE_WIDGET}\" \"${COAST_WIDGET_TABLE}\" \"${COAST_FILES}\""),
            "the release harness does not look for them in the widget extension"
        )
        #expect(script.contains("found=$(find \"${app}\" -name \"${pattern}\""), "the search in Release no longer goes through the whole app")
        // The one reader, in the builds that have the drawn widget.
        let readers = try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"]).filter { $0.source.contains("\"\(name)\"") }
        #expect(readers.map(\.path) == ["Widget/DrawnFigure/DrawnFigureCoast.swift"])
        #expect(readers.allSatisfy { $0.source.hasPrefix("#if LONGROAD_FREE\n") })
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

    /// The drawn-figure prototype's loops (18 November 2026, D-UI-21; tools/widget-bake/bake.sh --drawn): their timer fonts and
    /// table ship in the Internal and Beta widget only, registered there by an Info.plist only those two read, and never in
    /// Release. In the folder: the table (`drawn-loops.json`, with a walk loop) and exactly the fonts it names; project.yml leaves
    /// them out of every configuration but Internal and Beta and points those two, and only those, at `Info-Prototype.plist`,
    /// which is `Widget/Info.plist` with exactly the table's fonts added to UIAppFonts (so Release's Info.plist names none); the
    /// release harness looks for the fonts in Release only and requires them, registered, in Internal's and Beta's widget, and
    /// refuses a stand-in loop there. Since the night of 18 November 2026 the Internal and Beta app bundles the same fonts (from
    /// `Widget/DrawnFigure/`, by pattern) and registers them in `App/Info-Prototype.plist` (`App/Info.plist` plus exactly those
    /// fonts), which only those two read; Release and Debug leave them out, and the harness requires them in the app too.
    @Test("The drawn-figure prototype's loops: fonts and table only in Internal and Beta, registered by Info.plists only those two read (Widget/Info.plist and App/Info.plist plus the fonts), and the release harness refuses them in Release and requires them, registered and drawn, in Internal's and Beta's widget and app")
    func drawnFigureLoopsAreBetaOnly() throws {
        let root: URL = RepositorySources.root
        let folder: URL = root.appendingPathComponent("Widget/DrawnFigure")
        let files: [String] = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { !$0.hasPrefix(".") }.sorted()
        let table = try #require(
            try JSONSerialization.jsonObject(with: Data(contentsOf: folder.appendingPathComponent("drawn-loops.json"))) as? [String: Any]
        )
        let loops = try #require(table["loops"] as? [String: [String: Any]], "drawn-loops.json has no loops")
        #expect(loops["walk"] != nil, "drawn-loops.json has no walk loop: the walking drawing would not move")
        // WidgetCore's `DrawnFigureLoopName`, in its order (one loop per drawing since the night of 18 November 2026). Since 20
        // November 2026 each a relay clip (the review's W-1): its drawn second twice at 10 fps, 20 lane fonts and the pulse of
        // period two, shared by every loop.
        let loopNames: [String] = ["walk", "stand", "standYawn", "seated", "seatedYawn", "knees"]
        #expect(Set(loops.keys).isSubset(of: Set(loopNames)), "\(loops.keys.sorted())")
        #expect(table["blinkFile"] == nil, "the exclusive lanes' shutter is gone with them")
        var named: [String] = []
        var pulses: [String] = []
        for name in loopNames {
            guard let loop = loops[name] else { continue }
            let fonts = try #require(loop["files"] as? [String], "\(name)")
            #expect(fonts.count == 20, "\(name): \(fonts.count) fonts")
            let pulse = try #require(loop["pulseFile"] as? String, "\(name) has no pulse shutter")
            #expect(pulse == "\(Self.drawnLoopFontPrefix)Pulse2-Regular.ttf", "\(name): \(pulse)")
            #expect(loop["standIn"] == nil, "\(name) is a stand-in")
            named += fonts
            if !pulses.contains(pulse) { pulses.append(pulse) }
        }
        // The sequences (19 November 2026; WidgetCore's `DrawnFigureSequenceName`): one relay lane and font a frame (F L), a pulse
        // shutter of the sequence's period (one font per period, however many sequences share it), sequence A required (the
        // motion test plays it), none a stand-in.
        let sequences = try #require(table["sequences"] as? [String: [String: Any]], "drawn-loops.json has no sequences")
        let sequenceNames: [String] = ["walkStopStretch", "tiredYawn"]
        #expect(sequences["walkStopStretch"] != nil, "drawn-loops.json has no walkStopStretch sequence: the motion test would play the walk loop")
        #expect(Set(sequences.keys).isSubset(of: Set(sequenceNames)), "\(sequences.keys.sorted())")
        for name in sequenceNames {
            guard let sequence = sequences[name] else { continue }
            let fonts = try #require(sequence["files"] as? [String], "\(name)")
            let fps = try #require(sequence["fps"] as? Int, "\(name)")
            let seconds = try #require(sequence["seconds"] as? Int, "\(name)")
            #expect(fonts.count == fps * seconds, "\(name): \(fonts.count) fonts for \(seconds) s at \(fps) fps")
            let pulse = try #require(sequence["pulseFile"] as? String, "\(name) has no pulse shutter")
            #expect(pulse == "\(Self.drawnLoopFontPrefix)Pulse\(seconds)-Regular.ttf", "\(name): \(pulse)")
            #expect(sequence["standIn"] == nil, "\(name) is a stand-in")
            named += fonts
            if !pulses.contains(pulse) { pulses.append(pulse) }
        }
        // The probes (23 November 2026; WidgetCore's `DrawnFigureProbeName`): clips only the motion test plays (the seated loop
        // at 15 fps), each a relay clip with a font a lane and the pulse of its period, none a stand-in.
        let probes: [String: [String: Any]] = table["probes"] as? [String: [String: Any]] ?? [:]
        #expect(Set(probes.keys).isSubset(of: Set(["seated15"])), "\(probes.keys.sorted())")
        for name in probes.keys.sorted() {
            let probe = try #require(probes[name])
            let fonts = try #require(probe["files"] as? [String], "\(name)")
            let fps = try #require(probe["fps"] as? Int, "\(name)")
            let seconds = try #require(probe["seconds"] as? Int, "\(name)")
            #expect(fonts.count == fps * seconds, "\(name): \(fonts.count) fonts for \(seconds) s at \(fps) fps")
            let pulse = try #require(probe["pulseFile"] as? String, "\(name) has no pulse shutter")
            #expect(pulse == "\(Self.drawnLoopFontPrefix)Pulse\(seconds)-Regular.ttf", "\(name): \(pulse)")
            #expect(probe["standIn"] == nil, "\(name) is a stand-in")
            named += fonts
            if !pulses.contains(pulse) { pulses.append(pulse) }
        }
        // The drawn ages (27 November 2026; tools/widget-bake/drawn-ages, `bake --ages`): optional ages[<age>][<action>], the ages
        // FigureAgeLevel's raw values, the actions open names (28 November 2026, Roger: packs of one action for one age, to be
        // added and combined freely), so the clips are read from the table, not listed here. Each a relay clip with a font a lane
        // (10 fps over its period, which divides a minute) and the pulse of its period, named LRDrawn<Age><Action><lane>-Regular,
        // none a stand-in; after the probes, the ages in this order and each age's actions sorted (drawn_bake.py's
        // `age_clip_order`), before the pulses.
        let ages: [String: [String: [String: Any]]] = table["ages"] as? [String: [String: [String: Any]]] ?? [:]
        let ageLevels: [String] = ["child", "middle", "old"]
        #expect(Set(ages.keys).isSubset(of: Set(ageLevels)), "\(ages.keys.sorted())")
        for age in ageLevels {
            let actions: [String: [String: Any]] = ages[age] ?? [:]
            for action in actions.keys.sorted() {
                let clip = try #require(actions[action])
                let name = "\(age).\(action)"
                #expect(action.first?.isLowercase == true && action.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }, "\(name)")
                let fonts = try #require(clip["files"] as? [String], "\(name)")
                let fps = try #require(clip["fps"] as? Int, "\(name)")
                let seconds = try #require(clip["seconds"] as? Int, "\(name)")
                #expect(fps == 10 && seconds >= 2 && 60 % seconds == 0, "\(name): \(seconds) s at \(fps) fps")
                #expect(fonts.count == fps * seconds, "\(name): \(fonts.count) fonts for \(seconds) s at \(fps) fps")
                let family = "\(Self.drawnLoopFontPrefix)\(age.prefix(1).uppercased())\(age.dropFirst())\(action.prefix(1).uppercased())\(action.dropFirst())"
                #expect(fonts == (0..<fonts.count).map { "\(family)\($0)-Regular.ttf" }, "\(name): \(fonts)")
                let pulse = try #require(clip["pulseFile"] as? String, "\(name) has no pulse shutter")
                #expect(pulse == "\(Self.drawnLoopFontPrefix)Pulse\(seconds)-Regular.ttf", "\(name): \(pulse)")
                #expect(clip["standIn"] == nil, "\(name) is a stand-in")
                named += fonts
                if !pulses.contains(pulse) { pulses.append(pulse) }
            }
        }
        // The cycles (2 December 2026; tools/widget-bake/drawn-cycles, `bake --cycles`): optional cycles[<age>][<action>], a
        // period of 20, 30 or 60 s at 10 fps on relay lanes of that period and hold lanes, its chain fonts
        // LRDrawnCycle<Age><Action><n>-Regular after the ages' fonts (the same order), its two shutters, the pulse of its period
        // and the window shutter, after the clips' pulses.
        let cycles: [String: [String: [String: Any]]] = table["cycles"] as? [String: [String: [String: Any]]] ?? [:]
        #expect(Set(cycles.keys).isSubset(of: Set(ageLevels)), "\(cycles.keys.sorted())")
        var cycleShutters: [String] = []
        for age in ageLevels {
            let actions: [String: [String: Any]] = cycles[age] ?? [:]
            for action in actions.keys.sorted() {
                let cycle = try #require(actions[action])
                let name = "\(age).\(action)"
                #expect(ages[age]?[action] == nil, "\(name) is a pack's name too")
                let fonts = try #require(cycle["files"] as? [String], "\(name)")
                let period: Int = (cycle["seconds"] as? Int) ?? 0
                #expect((cycle["fps"] as? Int) == 10 && [20, 30, 60].contains(period), "\(name): not a period of 20, 30 or 60 s at 10 fps")
                let family = "\(Self.drawnLoopFontPrefix)Cycle\(age.prefix(1).uppercased())\(age.dropFirst())\(action.prefix(1).uppercased())\(action.dropFirst())"
                #expect(!fonts.isEmpty && fonts == (0..<fonts.count).map { "\(family)\($0)-Regular.ttf" }, "\(name): \(fonts)")
                let pulse = try #require(cycle["pulseFile"] as? String, "\(name) has no pulse shutter")
                let window = try #require(cycle["windowFile"] as? String, "\(name) has no window shutter")
                #expect(pulse == "\(Self.drawnLoopFontPrefix)Pulse\(period)-Regular.ttf", "\(name): \(pulse)")
                #expect(window.hasPrefix("\(Self.drawnLoopFontPrefix)Window") && window.hasSuffix("-Regular.ttf"), "\(name): \(window)")
                named += fonts
                for shutter in [pulse, window] where !cycleShutters.contains(shutter) { cycleShutters.append(shutter) }
            }
        }
        named += pulses + cycleShutters.filter { !pulses.contains($0) }
        #expect(named.allSatisfy { $0.hasPrefix(Self.drawnLoopFontPrefix) && $0.hasSuffix("-Regular.ttf") }, "\(named)")
        #expect(Set(named).count == named.count, "a font named twice: \(named)")
        let inFolder: [String] = files.filter { $0.hasPrefix(Self.drawnLoopFontPrefix) }
        #expect(inFolder == named.sorted(), "the folder holds \(inFolder), the table names \(named.sorted())")
        // No other file of the widget, the app or Shared starts with the prefix, so project.yml's pattern leaves out exactly these.
        for other in ["Widget", "Shared", "App"] {
            let enumerator = FileManager.default.enumerator(atPath: root.appendingPathComponent(other).path)
            while let path = enumerator?.nextObject() as? String {
                let name: String = URL(fileURLWithPath: path).lastPathComponent
                if name.hasPrefix(Self.drawnLoopFontPrefix) {
                    #expect(path.hasPrefix("DrawnFigure/") && named.contains(name), "\(other)/\(path)")
                }
            }
        }

        // project.yml: the widget leaves the table and the fonts out (base) and only Internal and Beta take them in, with their
        // own Info.plist; Info-Prototype.plist is no resource.
        let lines = try Self.projectLines()
        let widgetTarget = try #require(lines.firstIndex(of: "  LongroadWidget:"))
        let block: [String] = lines[(widgetTarget + 1)...].prefix { $0.isEmpty || $0.hasPrefix("    ") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
        let base = try #require(block.first { $0.hasPrefix("EXCLUDED_SOURCE_FILE_NAMES: \"drawn-figure.json") })
        let baseNames: [String] = base.drop { $0 != "\"" }.dropFirst().prefix { $0 != "\"" }.split(separator: " ").map(String.init)
        #expect(baseNames.contains("drawn-loops.json") && baseNames.contains(Self.drawnLoopFontPattern), "\(baseNames)")
        #expect(block.contains("- \"DrawnFigure/Info-Prototype.plist\""), "Info-Prototype.plist would be copied as a resource")
        let plists: [String] = block.filter { $0.hasPrefix("INFOPLIST_FILE:") }
        #expect(
            plists == [
                "INFOPLIST_FILE: Widget/Info.plist", "INFOPLIST_FILE: Widget/DrawnFigure/Info-Prototype.plist",
                "INFOPLIST_FILE: Widget/DrawnFigure/Info-Prototype.plist",
            ], "\(plists)"
        )
        // The two configuration lines follow the Internal and the Beta headers (the only configurations the widget sets).
        let internalAt = try #require(block.firstIndex(of: "Internal:"))
        let betaAt = try #require(block.firstIndex(of: "Beta:"))
        #expect(block[internalAt...].dropFirst().prefix(2).contains("INFOPLIST_FILE: Widget/DrawnFigure/Info-Prototype.plist"))
        #expect(block[betaAt...].dropFirst().prefix(2).contains("INFOPLIST_FILE: Widget/DrawnFigure/Info-Prototype.plist"))

        // The app: the fonts come in from Widget/DrawnFigure by pattern, every configuration leaves them out by name but Internal
        // and Beta, which read App/Info-Prototype.plist; Info-Prototype.plist is no resource.
        let appTarget = try #require(lines.firstIndex(of: "  Longroad:"))
        let app: [String] = lines[(appTarget + 1)...].prefix { $0.isEmpty || $0.hasPrefix("    ") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
        let fontSource = try #require(app.firstIndex(of: "- path: Widget/DrawnFigure"), "the app does not bundle the loop fonts")
        #expect(Array(app[(fontSource + 1)...].prefix(2)) == ["includes:", "- \"\(Self.drawnLoopFontPattern)\""], "only the fonts")
        #expect(app.contains("- \"Info-Prototype.plist\""), "App/Info-Prototype.plist would be copied as a resource")
        let appExcluded: [String] = app.filter { $0.hasPrefix("EXCLUDED_SOURCE_FILE_NAMES:") }
        #expect(
            appExcluded == [
                "EXCLUDED_SOURCE_FILE_NAMES: \"figure-body-test_* figure-part-test_* \(Self.drawnLoopFontPattern) \(Self.drawnHomePattern) \(Self.coastPattern)\"",
                "EXCLUDED_SOURCE_FILE_NAMES: \"\(Self.drawnLoopFontPattern)\"",
                "EXCLUDED_SOURCE_FILE_NAMES: \"figure-body-test_* figure-part-test_*\"",
                "EXCLUDED_SOURCE_FILE_NAMES: \"figure-body-test_* figure-part-test_*\"",
            ], "base and Debug leave the fonts out, Internal and Beta take them in: \(appExcluded)"
        )
        let appConfigs: [String] = app.filter { ["Debug:", "Release:", "Internal:", "Beta:"].contains($0) }
        #expect(appConfigs == ["Debug:", "Internal:", "Beta:"], "\(appConfigs)")
        let appPlists: [String] = app.filter { $0.hasPrefix("INFOPLIST_FILE:") }
        #expect(
            appPlists == ["INFOPLIST_FILE: App/Info.plist", "INFOPLIST_FILE: App/Info-Prototype.plist", "INFOPLIST_FILE: App/Info-Prototype.plist"],
            "\(appPlists)"
        )
        let appInternal = try #require(app.firstIndex(of: "Internal:"))
        let appBeta = try #require(app.firstIndex(of: "Beta:"))
        #expect(app[appInternal...].dropFirst().prefix(2).contains("INFOPLIST_FILE: App/Info-Prototype.plist"))
        #expect(app[appBeta...].dropFirst().prefix(2).contains("INFOPLIST_FILE: App/Info-Prototype.plist"))

        // Info-Prototype.plist is Widget/Info.plist with exactly the table's fonts added to UIAppFonts; Widget/Info.plist names none.
        func plist(_ path: String) throws -> [String: Any] {
            let data = try Data(contentsOf: root.appendingPathComponent(path))
            return try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any], "\(path)")
        }
        var widgetInfo = try plist("Widget/Info.plist")
        var prototypeInfo = try plist("Widget/DrawnFigure/Info-Prototype.plist")
        let widgetFonts: [String] = widgetInfo.removeValue(forKey: "UIAppFonts") as? [String] ?? []
        let prototypeFonts: [String] = prototypeInfo.removeValue(forKey: "UIAppFonts") as? [String] ?? []
        #expect(!widgetFonts.contains { $0.hasPrefix(Self.drawnLoopFontPrefix) }, "Release's widget Info.plist registers \(widgetFonts)")
        #expect(prototypeFonts == widgetFonts + named, "Info-Prototype.plist registers \(prototypeFonts): rerun drawn_bake.py install")
        #expect(
            NSDictionary(dictionary: widgetInfo).isEqual(NSDictionary(dictionary: prototypeInfo)),
            "Info-Prototype.plist differs from Widget/Info.plist apart from UIAppFonts"
        )
        // App/Info-Prototype.plist is App/Info.plist with exactly the same fonts added; App/Info.plist names none.
        var appInfo = try plist("App/Info.plist")
        var appPrototypeInfo = try plist("App/Info-Prototype.plist")
        let appFonts: [String] = appInfo.removeValue(forKey: "UIAppFonts") as? [String] ?? []
        let appPrototypeFonts: [String] = appPrototypeInfo.removeValue(forKey: "UIAppFonts") as? [String] ?? []
        #expect(!appFonts.isEmpty && !appFonts.contains { $0.hasPrefix(Self.drawnLoopFontPrefix) }, "Release's app Info.plist registers \(appFonts)")
        #expect(appPrototypeFonts == appFonts + named, "App/Info-Prototype.plist registers \(appPrototypeFonts): rerun drawn_bake.py plists")
        #expect(
            NSDictionary(dictionary: appInfo).isEqual(NSDictionary(dictionary: appPrototypeInfo)),
            "App/Info-Prototype.plist differs from App/Info.plist apart from UIAppFonts: rerun drawn_bake.py plists"
        )

        // The release harness: the prefix is a Release-only needle, the check runs for Internal and Beta.
        let script = try String(contentsOf: root.appendingPathComponent("tools/check-release-harness.sh"), encoding: .utf8)
        let scriptLines: [String] = script.split(separator: "\n").map(String.init)
        let releaseOnly = try #require(scriptLines.first { $0.hasPrefix("RELEASE_ONLY_NEEDLES=(") })
        let needles = try #require(scriptLines.first { $0.hasPrefix("NEEDLES=(") })
        // One of the needles (the line's words between "RELEASE_ONLY_NEEDLES=(" and its closing parenthesis).
        let releaseNeedles: [Substring] = releaseOnly.dropFirst("RELEASE_ONLY_NEEDLES=(".count).dropLast().split(separator: " ")
        #expect(releaseOnly.hasSuffix(")") && releaseNeedles.contains(Substring(Self.drawnLoopFontPrefix)), "\(releaseOnly)")
        #expect(!needles.contains(Self.drawnLoopFontPrefix), "Beta and Internal carry the loops on purpose")
        #expect(scriptLines.contains("DRAWN_LOOPS_TABLE=drawn-loops.json"))
        #expect(scriptLines.contains("DRAWN_LOOPS_FONTS='\(Self.drawnLoopFontPrefix)*'"))
        #expect(scriptLines.contains("  check_drawn_loops \"${config}\" \"${widget}\""), "the release harness does not check the loops")
        #expect(scriptLines.contains("  check_app_loop_fonts \"${config}\" \"${app}\" \"${widget}\""), "the release harness does not check the app's fonts")
        #expect(script.contains("grep -o -E '\"\(Self.drawnLoopFontPrefix)[A-Za-z0-9]+-Regular\\.ttf\"'"), "the harness reads the table's fonts")
        #expect(script.contains("'\"standIn\"[[:space:]]*:'"), "the release harness does not refuse a stand-in loop")
        #expect(script.contains("'\"walkStopStretch\"[[:space:]]*:'"), "the release harness does not require sequence A")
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
