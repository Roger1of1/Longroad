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
    /// What the Internal build alone compiles, on top of `LONGROAD_FREE`: the drawn widget's test (the motion test when the flag got its
    /// name, 17 December 2026; the touch test since 26 December 2026) and the testers' tools.
    static let motionTestFlag = "LONGROAD_MOTION_TEST"
    /// The one line that opens such code: both flags, so the test never compiles without the widget it is a test of.
    static let motionTestCondition = "#if LONGROAD_FREE && LONGROAD_MOTION_TEST"

    /// The file scopes of Widget/DrawnFigure's sources and their neighbours whose code only the Internal build compiles
    /// (`motionTestCondition`): the touch test and, since 25 December 2026 (D-UI-25: the Beta is what people see, so nothing in it
    /// says "beta"), the drawn widget's stopwatch, its diagnostic line and what a tester picks for it to play.
    static let internalOnlyFiles: [String] = [
        "Widget/DrawnFigure/TouchTestWidget.swift", "Widget/DrawnFigure/DrawnFigureDiagnostic.swift",
        "Widget/DrawnFigure/DrawnFigureStopwatchLog.swift",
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

    /// The drawn widget's touch test is a test widget (Roger of the motion test before it, 17 December 2026:
    /// "把多余的widget删掉就只剩下成品"): the build testers get, Beta, registers and compiles none of it, and the Internal build keeps
    /// it for the simulator check (tools/widget-sim-check.sh builds Internal and touches it). So its flag is set for Internal alone,
    /// beside `LONGROAD_FREE` (the test is the drawn widget over a made-up morning, and only that flag compiles the widget), always read
    /// together with `LONGROAD_FREE`: by the test, the widget's bundle and everything else that is a tester's (D-UI-25: the Beta is what
    /// people see), the drawn widget's diagnostic line and stopwatch, what a tester picks for it to play and the figure preview, in the
    /// widget and in the app's Settings. And the Linux type-check passes each configuration the conditions project.yml gives it, so the
    /// Beta without the test and the Internal with it are both type-checked before a Mac round.
    @Test("project.yml: LONGROAD_MOTION_TEST only in the Internal settings, beside LONGROAD_FREE; read only by the touch test and the testers' tools, with LONGROAD_FREE; the Linux type-check passes every configuration's conditions as project.yml sets them")
    func motionTestFlagOnlyInInternal() throws {
        let lines = try Self.projectLines()
        let flagged = try Self.configurations(setting: Self.motionTestFlag, in: lines)
        #expect(flagged == ["Internal"], "LONGROAD_MOTION_TEST must be set once, for Internal: \(flagged)")
        let settings: [String] = lines.filter { $0.contains(Self.motionTestFlag) }
        #expect(settings.allSatisfy { $0.contains(Self.freeFlag) }, "the touch test is the drawn widget: \(settings)")

        let packages = try RepositorySources.swiftFiles(in: ["Sources"]).filter { $0.source.contains(Self.motionTestFlag) }.map(\.path)
        #expect(packages.isEmpty, "package code reads the build flag: \(packages)")
        let readers = try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared"]).filter { $0.source.contains(Self.motionTestFlag) }
        let expected: Set<String> = Set(Self.internalOnlyFiles).union([
            "Widget/LongroadWidgetBundle.swift", "Widget/WidgetStoreAccess.swift", "Widget/DrawnFigure/DrawnFigureWidget.swift",
            "Widget/DrawnFigure/DrawnFigureTimelineProvider.swift", "App/Home/DrawnFigure.swift",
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

    /// Everything of the purchase-free builds that the public one has not is compiled only under the flag. In the app: `DrawnFigure.swift`
    /// (Settings' rows for the drawn widget and the figure preview, the daily age's phase 2, 11 November 2026), `HomeStyle.swift` (which
    /// Home is drawn; since 23 November 2026 those builds always draw the scene Home) and, since 26 December 2026, the Notebook's card that
    /// offers the widget, whose last step says that he answers a touch. In the widget: `WidgetStoreAccess` (the figure preview's key),
    /// `SceneWidget.swift` (the sizes the painted scene's widget offers, `hillsideWalkerSizesByBuild`), the bundle, the intent of a touch on
    /// him, and every file of `Widget/DrawnFigure/` (D-UI-21), one a subject.
    @Test("Sources: package code never reads LONGROAD_FREE (the App passes a Bool); the App reads it only in BuildVariant, DrawnFigure, HomeStyle and the widget's offer, the widget only in WidgetStoreAccess, the scene widget's sizes and the drawn widget")
    func freeFlagReadInOnePlacePerTarget() throws {
        let packages = try RepositorySources.swiftFiles(in: ["Sources"]).filter { $0.source.contains(Self.freeFlag) }.map(\.path)
        #expect(packages.isEmpty, "package code reads the build flag: \(packages)")
        let targets = try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared"])
            .filter { $0.source.contains(Self.freeFlag) }.map(\.path)
        let expected: Set<String> = [
            "App/BuildVariant.swift", "App/Home/DrawnFigure.swift", "App/Home/Scene/HomeStyle.swift", "App/Notebook/Hub/WidgetOfferCard.swift",
            "Widget/WidgetStoreAccess.swift", "Widget/SceneWidget.swift", "Widget/LongroadWidgetBundle.swift",
            "Widget/Intents/TouchHimIntent.swift", "Widget/DrawnFigure/DrawnFigureWidget.swift",
            "Widget/DrawnFigure/DrawnFigureTimelineProvider.swift", "Widget/DrawnFigure/DrawnFigurePicture.swift",
            "Widget/DrawnFigure/DrawnFigureMinuteView.swift", "Widget/DrawnFigure/DrawnFigureTouch.swift",
            "Widget/DrawnFigure/DrawnFigureLooksView.swift",
            "Widget/DrawnFigure/DrawnFigureCoast.swift", "Widget/DrawnFigure/DrawnFigureDiagnostic.swift",
            "Widget/DrawnFigure/DrawnFigureStopwatchLog.swift", "Widget/DrawnFigure/TouchTestWidget.swift",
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

    /// The clip preview for the drawn widget (28 November 2026; docs/handoffs/living-widget.md): "Widget clip (beta)" picks what he does
    /// whatever the day, a way he holds himself or a scene, or a layer left out, a tester's tool in the Internal build alone since 25
    /// December 2026 (D-UI-25). Every code line that names it (the app's `DrawnFigureClipPreviewSetting` and row, the widget's
    /// `DrawnFigureClipPreviewSwitch`, their App Group key `LongroadDrawnFigureClip`) sits under both flags, in the app's
    /// `DrawnFigure.swift`, the widget's `DrawnFigureDiagnostic.swift` and the timeline provider that asks it; the release harness looks
    /// for the type and the key in Release and in Beta; and the row offers what the widget's table holds (read from the widget extension's
    /// `drawn-clips.json`), not a list of its own.
    @Test("The drawn widget's clip preview is compiled in the Internal build alone, the release harness looks for it in Release and Beta, and the app offers what the widget's table holds")
    func drawnFigureClipPreviewIsInternalOnly() throws {
        let tokens: [String] = ["DrawnFigureClipPreview", "LongroadDrawnFigureClip"]
        let uses = try Self.uses(of: tokens)
        for use in uses {
            #expect(use.conditions.contains(Self.motionTestCondition), "\(use.path):\(use.line): \(use.conditions)")
        }
        let readers: Set<String> = [
            "App/Home/DrawnFigure.swift", "Widget/DrawnFigure/DrawnFigureDiagnostic.swift",
            "Widget/DrawnFigure/DrawnFigureTimelineProvider.swift",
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
        #expect(app.contains("LongroadWidget.appex/drawn-clips.json"), "the preview row no longer reads the widget's table")
        #expect(!app.contains("\"middle.walk\""), "the preview row spells a clip instead of reading the table")
    }

    /// The drawn widget (D-UI-21, 17 November 2026; the living one, D-UI-31, 26 December 2026) must leave no trace in the public Release
    /// build: every code line that names it sits inside `#if LONGROAD_FREE`, in the targets and in the package sources (`Sources/`, which
    /// every build links: the outside review's W-2 and W-4, 20 November 2026), its PROVENANCE.md is out of every configuration (the widget
    /// target's `excludes`), and the release harness looks for its names in Release only; its table and fonts are `drawnFigureFontsAreBetaOnly`'s.
    ///
    /// Its test (the touch test, `TouchTestWidget`; the motion test and the words test until 26 December 2026) is the Internal build's
    /// alone, compiled and registered only where `LONGROAD_MOTION_TEST` is set too (Roger, 17 December 2026: "把多余的widget删掉就只剩下成品"),
    /// and so are the testers' tools (25 December 2026, D-UI-25): the diagnostic line, the stopwatch and its page. Their names are needles
    /// for Release and Beta. The Beta keeps the emergency stop (`DrawnFigureMotionSwitch` in the widget, `DrawnFigureMotionSetting` and its
    /// row in the app), what the widget keeps of his day (`DrawnFigureRecords`, which the app's Delete All Data removes) and the name of the
    /// stopwatch's file, to delete what its older builds wrote.
    @Test("The drawn widget, its touch, its records and its kill switch are compiled only under LONGROAD_FREE, its touch test and the testers' tools only under LONGROAD_MOTION_TEST too (none of it in the package), its provenance ships in no build, and the release harness looks for the widget in Release only and for the test and the tools in Release and Beta")
    func drawnFigureWidgetIsBetaOnly() throws {
        // The touch test's own names: compiled only where both flags are set, the Internal build.
        let touchTestTokens: [String] = ["TouchTestWidget", "TouchTestCopy", "TouchTestDay", "TouchKind", "(MVP)", "words-test"]
        // The testers' tools (the Internal build's alone since 25 December 2026): the diagnostic line, the stopwatch's writer in the
        // widget, its row and page in the app.
        let testerTokens: [String] = [
            "DrawnFigureDiagnostic", "DrawnFigureStopwatchLog", "DrawnFigureStopwatchRow", "DrawnFigureStopwatchPage",
        ]
        // The drawn widget's own.
        let widgetTokens: [String] = [
            "DrawnFigureWidget", "DrawnFigureEntryView", "DrawnFigureTable", "drawn-prototype", "DrawnFigureMinuteView", "DrawnFigureStillView",
            "DrawnFigurePicture", "DrawnFigureTouch(", "TouchHimIntent", "DrawnFigureTimelineProvider", "DrawnFigureRequestLog",
            "DrawnFigureMotionSwitch", "DrawnFigureMotionSetting", "DrawnFigureMotionRow", "LongroadDrawnFigureStill",
            // What it keeps of his day in the App Group (26 December 2026), and the stopwatch's file (27 November 2026: the Beta deletes
            // what its builds before 25 December 2026 wrote).
            "DrawnFigureRecords", "DrawnFigureRecordFiles", "drawn-figure-life", "DrawnFigureStopwatchFile", "drawn-figure-stopwatch",
        ]
        var readers: Set<String> = []
        for use in try Self.uses(of: widgetTokens) {
            readers.insert(use.path)
            let compiled: Bool = use.conditions.contains { $0.hasPrefix("#if LONGROAD_FREE") }
            #expect(compiled, "\(use.path):\(use.line): \(use.conditions)")
        }
        let expectedReaders: Set<String> = [
            "App/Home/DrawnFigure.swift", "Widget/LongroadWidgetBundle.swift", "Widget/Intents/TouchHimIntent.swift",
            "Widget/DrawnFigure/DrawnFigureWidget.swift", "Widget/DrawnFigure/DrawnFigureTimelineProvider.swift",
            "Widget/DrawnFigure/DrawnFigurePicture.swift", "Widget/DrawnFigure/DrawnFigureMinuteView.swift",
            "Widget/DrawnFigure/DrawnFigureTouch.swift", "Widget/DrawnFigure/DrawnFigureDiagnostic.swift",
            "Widget/DrawnFigure/DrawnFigureStopwatchLog.swift", "Widget/DrawnFigure/TouchTestWidget.swift",
        ]
        #expect(readers == expectedReaders, "\(readers.sorted())")
        for (tokens, files) in [
            (touchTestTokens, [
                "Widget/DrawnFigure/TouchTestWidget.swift", "Widget/LongroadWidgetBundle.swift", "App/Home/DrawnFigure.swift",
            ]),
            (testerTokens, [
                "Widget/DrawnFigure/DrawnFigureDiagnostic.swift", "Widget/DrawnFigure/DrawnFigureStopwatchLog.swift",
                "Widget/DrawnFigure/DrawnFigureTimelineProvider.swift", "Widget/DrawnFigure/DrawnFigureWidget.swift",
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
            ("Widget/DrawnFigure/DrawnFigureTimelineProvider.swift", "static let prefix = \"drawn-figure-life.\""),
        ] {
            let writer = try source(path)
            #expect(writer.contains(name) && app.contains(name), "the widget and the app name the file alike: \(name)")
        }
        #expect(app.contains("static let prototypeKind = \"com.longroad.app.widget.drawn-prototype\""))
        #expect(app.contains("static let touchTestKind = \"com.longroad.app.widget.words-test\""))
        let bundle = try source("Widget/LongroadWidgetBundle.swift")
        let registered: String = [
            "        #if LONGROAD_FREE", "        DrawnFigureWidget()", "        #endif",
            "        \(Self.motionTestCondition)", "        TouchTestWidget()", "        #endif",
        ].joined(separator: "\n")
        #expect(bundle.contains(registered), "the drawn widget is registered under LONGROAD_FREE, its test under both flags")

        // The folder holds its code, its table and fonts (`drawnFigureFontsAreBetaOnly`), its Info.plist and where the drawings come from;
        // no drawing of him lies there any more (the still ones and their table went with the relay loops, 26 December 2026).
        let folder: String = RepositorySources.root.appendingPathComponent("Widget/DrawnFigure").path
        let files: [String] = try FileManager.default.contentsOfDirectory(atPath: folder)
            .filter { !$0.hasPrefix(".") && !$0.hasPrefix(Self.drawnFontPrefix) }.sorted()
        #expect(files == [
            "DrawnFigureCoast.swift", "DrawnFigureDiagnostic.swift", "DrawnFigureLooksView.swift", "DrawnFigureMinuteView.swift",
            "DrawnFigurePicture.swift", "DrawnFigureStopwatchLog.swift", "DrawnFigureTimelineProvider.swift", "DrawnFigureTouch.swift",
            "DrawnFigureWidget.swift", "Info-Prototype.plist", "PROVENANCE.md", "TouchTestWidget.swift", "drawn-clips.json",
        ])
        // PROVENANCE.md is no resource in any configuration: the widget's source `excludes`, which no configuration overrides.
        let lines = try Self.projectLines()
        let widgetTarget = try #require(lines.firstIndex(of: "  LongroadWidget:"))
        let block: ArraySlice<String> = lines[(widgetTarget + 1)...].prefix { $0.isEmpty || $0.hasPrefix("    ") }
        let sourceExcludes: [String] = block.map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.hasPrefix("- \"") }
        #expect(sourceExcludes.contains("- \"DrawnFigure/PROVENANCE.md\""), "\(sourceExcludes)")

        let script = try source("tools/check-release-harness.sh")
        let scriptLines: [String] = script.split(separator: "\n").map(String.init)
        let needles: [String] = try Self.needles("NEEDLES")
        let releaseOnly: [String] = try Self.needles("RELEASE_ONLY_NEEDLES")
        let outsideInternal: [String] = try Self.needles("RELEASE_AND_BETA_NEEDLES")
        for needle in ["drawn-prototype", "LongroadDrawnFigureStill", "drawn-figure-stopwatch", "drawn-figure-life"] {
            #expect(releaseOnly.contains(needle), "\(needle)")
            #expect(!needles.contains(needle), "Beta and Internal carry the drawn widget on purpose: \(needle) is not a needle for every build")
        }
        // The touch test and the testers' tools: looked for in Release and in Beta, in a list of their own, so Internal alone may hold
        // them. None is in the other lists (a needle twice would be reported twice, and one in NEEDLES would fail Internal, the build the
        // simulator check films).
        let internalOnly: [String] = [
            "TouchTestWidget", "(MVP)", "widget.words-test", "DrawnFigureDiagnostic", "DrawnFigureStopwatchLog", "DrawnFigureStopwatchPage",
        ]
        for needle in internalOnly {
            #expect(outsideInternal.contains(needle), "the harness no longer looks for \(needle) in Release and Beta")
            #expect(!needles.contains(needle) && !releaseOnly.contains(needle), "\(needle) is in two lists of the harness")
        }
        let searchedOutsideInternal: String = [
            "  if [ \"${config}\" != Internal ]; then", "    needles+=(\"${RELEASE_AND_BETA_NEEDLES[@]}\")", "  fi",
        ].joined(separator: "\n")
        #expect(script.contains(searchedOutsideInternal), "the harness does not search Release and Beta for what is Internal's alone")
        #expect(scriptLines.contains("DRAWN_FIGURE_WIDGET=PlugIns/LongroadWidget.appex"), "the release harness does not look in the widget")
        #expect(lines.contains("        PRODUCT_NAME: LongroadWidget"), "the widget extension is no longer LongroadWidget.appex")
        #expect(scriptLines.contains("  check_drawn_figure \"${config}\" \"${app}\""), "the release harness does not run the drawn widget's check")
    }

    /// A build whose drawn widget cannot move (25 December 2026, D-UI-25: App Review may object to how it moves, and then a Beta without
    /// it has to be made within a day): one more compilation condition, `LONGROAD_STILL_WIDGET`, on a configuration's line in project.yml.
    /// The widget's switch, the app's Settings row and, since 26 December 2026, the Notebook's offer of the widget (whose last step says
    /// that he answers a touch) read it and nothing else does. No configuration sets it today, and the still widget is the same view, so the
    /// flag has nothing else to turn off.
    @Test("project.yml sets LONGROAD_STILL_WIDGET nowhere today; the drawn widget's switch, the app's row for it and the widget's offer are its only readers, and the handbook says how to set it")
    func stillWidgetBuild() throws {
        let flag = "LONGROAD_STILL_WIDGET"
        #expect(try Self.projectLines().filter { $0.contains(flag) }.isEmpty)
        let readers = try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"]).filter { file in
            file.source.split(separator: "\n").contains { $0.trimmingCharacters(in: .whitespaces).hasPrefix("#") && $0.contains(flag) }
        }
        #expect(Set(readers.map(\.path)) == [
            "Widget/DrawnFigure/DrawnFigureWidget.swift", "App/Home/DrawnFigure.swift", "App/Notebook/Hub/WidgetOfferCard.swift",
        ])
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

    /// The file names of the drawn widget's fonts start with this (`LRDrawnLifeChildWalk0-Regular.ttf`: the PostScript names
    /// tools/widget-bake/clip_bake.py gives them), and project.yml leaves them out by this pattern.
    static let drawnFontPrefix = "LRDrawn"
    static let drawnFontPattern = "LRDrawn*.ttf"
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

    /// What the drawn widget plays from (tools/widget-bake/clip_bake.py; the relay loops' table and fonts until 26 December 2026): his
    /// clips' table and timer fonts ship in the Internal and Beta widget only, registered there by an Info.plist only those two read, and
    /// never in Release. In the folder: the table (`drawn-clips.json`, with each age's walk) and exactly the fonts it names; project.yml
    /// leaves them out of every configuration but Internal and Beta and points those two, and only those, at `Info-Prototype.plist`, which
    /// is `Widget/Info.plist` with exactly the table's fonts added to UIAppFonts (so Release's Info.plist names none); the release harness
    /// looks for them in Release only and requires them, registered, in Internal's and Beta's widget. Since the night of 18 November 2026
    /// the Internal and Beta app bundles the same fonts (from `Widget/DrawnFigure/`, by pattern) and registers them in
    /// `App/Info-Prototype.plist` (`App/Info.plist` plus exactly those fonts), which only those two read; Release and Debug leave them out,
    /// and the harness requires them in the app too. That the table's clips can be played is `DrawnFigureClipsTests`' and the bake's.
    @Test("The drawn widget's table and fonts: only in Internal and Beta, registered by Info.plists only those two read (Widget/Info.plist and App/Info.plist plus the fonts), and the release harness refuses them in Release and requires them, registered, in Internal's and Beta's widget and app")
    func drawnFigureFontsAreBetaOnly() throws {
        let root: URL = RepositorySources.root
        let folder: URL = root.appendingPathComponent("Widget/DrawnFigure")
        let files: [String] = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { !$0.hasPrefix(".") }.sorted()
        let tableData: Data = try Data(contentsOf: folder.appendingPathComponent("drawn-clips.json"))
        let table = try #require(try JSONSerialization.jsonObject(with: tableData) as? [String: Any])
        let clips = try #require(table["clips"] as? [String: [String: Any]], "drawn-clips.json has no clips")
        var named: [String] = []
        for name in clips.keys.sorted() {
            let clip: [String: Any] = try #require(clips[name])
            named += try #require(clip["files"] as? [String], "\(name)")
        }
        for age in ["child", "middle", "old"] {
            #expect(clips["\(age).walk"] != nil, "drawn-clips.json has no \(age).walk: every age is one he may look today")
        }
        for shutters in ["trains", "twice", "holds"] {
            let masks = try #require(table[shutters] as? [[String: Any]], "drawn-clips.json has no \(shutters)")
            for mask in masks { named.append(try #require(mask["file"] as? String, "\(shutters)")) }
        }
        #expect(named.allSatisfy { $0.hasPrefix(Self.drawnFontPrefix) && $0.hasSuffix("-Regular.ttf") }, "\(named)")
        #expect(Set(named).count == named.count, "a font named twice: \(named)")
        let inFolder: [String] = files.filter { $0.hasPrefix(Self.drawnFontPrefix) }
        #expect(inFolder == named.sorted(), "the folder's fonts and the table's differ: run tools/widget-bake/clip_bake.py renew")
        // No other file of the widget, the app or Shared starts with the prefix, so project.yml's pattern leaves out exactly these.
        for other in ["Widget", "Shared", "App"] {
            let enumerator = FileManager.default.enumerator(atPath: root.appendingPathComponent(other).path)
            while let path = enumerator?.nextObject() as? String {
                let name: String = URL(fileURLWithPath: path).lastPathComponent
                if name.hasPrefix(Self.drawnFontPrefix) {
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
        let excluded: [String] = block.filter { $0.hasPrefix("EXCLUDED_SOURCE_FILE_NAMES:") }
        #expect(
            excluded == [
                "EXCLUDED_SOURCE_FILE_NAMES: \"drawn-clips.json \(Self.drawnFontPattern) \(Self.coastPattern)\"",
                "EXCLUDED_SOURCE_FILE_NAMES: \"\"", "EXCLUDED_SOURCE_FILE_NAMES: \"\"",
            ], "base leaves the table and the fonts out, Internal and Beta take them in: \(excluded)"
        )
        let widgetConfigs: [String] = block.filter { ["Debug:", "Release:", "Internal:", "Beta:"].contains($0) }
        #expect(widgetConfigs == ["Internal:", "Beta:"], "\(widgetConfigs)")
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
        let fontSource = try #require(app.firstIndex(of: "- path: Widget/DrawnFigure"), "the app does not bundle the widget's fonts")
        #expect(Array(app[(fontSource + 1)...].prefix(2)) == ["includes:", "- \"\(Self.drawnFontPattern)\""], "only the fonts")
        #expect(app.contains("- \"Info-Prototype.plist\""), "App/Info-Prototype.plist would be copied as a resource")
        let appExcluded: [String] = app.filter { $0.hasPrefix("EXCLUDED_SOURCE_FILE_NAMES:") }
        #expect(
            appExcluded == [
                "EXCLUDED_SOURCE_FILE_NAMES: \"figure-body-test_* figure-part-test_* \(Self.drawnFontPattern) \(Self.drawnHomePattern) \(Self.coastPattern)\"",
                "EXCLUDED_SOURCE_FILE_NAMES: \"\(Self.drawnFontPattern)\"",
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
        #expect(!widgetFonts.contains { $0.hasPrefix(Self.drawnFontPrefix) }, "Release's widget Info.plist registers \(widgetFonts)")
        // The bake lists them in its own order (by name, its numbers as numbers), the same in the app's.
        let ours: [String] = Array(prototypeFonts.dropFirst(widgetFonts.count))
        #expect(Array(prototypeFonts.prefix(widgetFonts.count)) == widgetFonts && ours.sorted() == named.sorted(),
                "Info-Prototype.plist does not register the table's fonts: run tools/widget-bake/clip_bake.py renew")
        #expect(
            NSDictionary(dictionary: widgetInfo).isEqual(NSDictionary(dictionary: prototypeInfo)),
            "Info-Prototype.plist differs from Widget/Info.plist apart from UIAppFonts"
        )
        // App/Info-Prototype.plist is App/Info.plist with exactly the same fonts added; App/Info.plist names none.
        var appInfo = try plist("App/Info.plist")
        var appPrototypeInfo = try plist("App/Info-Prototype.plist")
        let appFonts: [String] = appInfo.removeValue(forKey: "UIAppFonts") as? [String] ?? []
        let appPrototypeFonts: [String] = appPrototypeInfo.removeValue(forKey: "UIAppFonts") as? [String] ?? []
        #expect(!appFonts.isEmpty && !appFonts.contains { $0.hasPrefix(Self.drawnFontPrefix) }, "Release's app Info.plist registers \(appFonts)")
        #expect(appPrototypeFonts == appFonts + ours, "App/Info-Prototype.plist does not register the widget's fonts: run clip_bake.py renew")
        #expect(
            NSDictionary(dictionary: appInfo).isEqual(NSDictionary(dictionary: appPrototypeInfo)),
            "App/Info-Prototype.plist differs from App/Info.plist apart from UIAppFonts: run tools/widget-bake/clip_bake.py renew"
        )

        // The release harness: the prefix is a Release-only needle, the check runs for Internal and Beta.
        let script = try String(contentsOf: root.appendingPathComponent("tools/check-release-harness.sh"), encoding: .utf8)
        let scriptLines: [String] = script.split(separator: "\n").map(String.init)
        let releaseOnly = try #require(scriptLines.first { $0.hasPrefix("RELEASE_ONLY_NEEDLES=(") })
        let needles = try #require(scriptLines.first { $0.hasPrefix("NEEDLES=(") })
        // One of the needles (the line's words between "RELEASE_ONLY_NEEDLES=(" and its closing parenthesis).
        let releaseNeedles: [Substring] = releaseOnly.dropFirst("RELEASE_ONLY_NEEDLES=(".count).dropLast().split(separator: " ")
        #expect(releaseOnly.hasSuffix(")") && releaseNeedles.contains(Substring(Self.drawnFontPrefix)), "\(releaseOnly)")
        #expect(!needles.contains(Self.drawnFontPrefix), "Beta and Internal carry the fonts on purpose")
        #expect(scriptLines.contains("DRAWN_CLIPS_TABLE=drawn-clips.json"))
        #expect(scriptLines.contains("DRAWN_CLIPS_FONTS='\(Self.drawnFontPrefix)*'"))
        #expect(scriptLines.contains("  check_drawn_clips \"${config}\" \"${widget}\""), "the release harness does not check the table")
        #expect(scriptLines.contains("  check_app_clip_fonts \"${config}\" \"${app}\" \"${widget}\""), "the release harness does not check the app's fonts")
        #expect(script.contains("grep -o -E '\"\(Self.drawnFontPrefix)[A-Za-z0-9]+-Regular\\.ttf\"'"), "the harness reads the table's fonts")
        #expect(script.contains("for age in child middle old; do"), "the release harness does not require each age's walk")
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
