import Foundation
import Testing

/// No means no, and no answer is not a yes (D-UI-25, 25 December 2026; `HealthConsent`). After "Delete all data" iOS still allows Health, so
/// it is the app that has to hold: before the first screen is answered, and while "Look around first" stands, nothing is read, whatever
/// wakes the app. The composition root compiles on the Mac alone; what holds it there is read from its source.
@Suite("Source: every way to Health passes the consent")
struct HealthConsentGuardTests {

    private static let root = "App/AppEnvironment.swift"

    /// The code of a file by line, without its comments.
    private static func code(_ source: Substring) -> [String] {
        source.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.hasPrefix("//") }
    }

    private static func body(of function: String, in path: String = root) throws -> [String] {
        code(try DeletionGuardTests.body(of: function, in: path))
    }

    @Test("One way into the trigger hub, and it asks: the hub that was built is named where it is made, where it goes, and there")
    func oneWayIntoTheHub() throws {
        let source = try String(contentsOf: RepositorySources.root.appendingPathComponent(Self.root), encoding: .utf8)
        #expect(Self.code(source[...]).filter { $0.contains("builtHub") } == [
            "@ObservationIgnored private var builtHub: TriggerHub?",
            "var hub: TriggerHub? { admitsHealthReading ? builtHub : nil }",
            "builtHub = nil",
            "if builtHub == nil {",
            "builtHub = nil",
            "builtHub = hub",
        ])
        let makers = try RepositorySources.swiftFiles(in: ["App"]).filter { file in Self.code(file.source[...]).contains { $0.contains("TriggerHub(") } }
        #expect(makers.map(\.path) == [Self.root], "one hub, built in one place")
    }

    @Test("Every door that reads asks first", arguments: ["ensureHealthReady", "reloadHealthFacts", "vo2MaxSamples", "continueBackfill"])
    func theDoorsAsk(door: String) throws {
        let first = try Self.body(of: door).first { $0.hasPrefix("guard ") }
        #expect(first?.hasPrefix("guard admitsHealthReading") == true, "\(door): \(first ?? "no guard")")
    }

    @Test("The probe reads only where Health was requested, and that says no where nothing may be read")
    func theProbeAsks() throws {
        let probe = try Self.body(of: "probeNightHistory", in: "App/AppEnvironment+FirstDay.swift")
        let asked = try #require(probe.firstIndex { $0.contains("await healthAuthorizationRequested()") })
        let ready = try #require(probe.firstIndex { $0.contains("await ensureHealthReady()") })
        let read = try #require(probe.firstIndex { $0.contains("health.") && !$0.contains("func ") })
        #expect(asked < ready && ready < read)
        #expect(try Self.body(of: "healthAuthorizationRequested").contains { $0.contains("admitsReading: admitsHealthReading") })
    }

    @Test("An unlock does nothing before the first screen is answered: the question comes before everything else in its handler")
    func theUnlockAsks() throws {
        let handler = try Self.body(of: "startLifecycleObservation")
        let asks = try #require(handler.firstIndex { $0 == "guard self.admitsHealthReading else { continue }" })
        let acts = try #require(handler.firstIndex { $0.hasPrefix("await self.") })
        #expect(asks < acts)
    }

    /// The functions of the app target that call the HealthKit source or the profile reader. The rest of the app reads Health through the
    /// hub, the backfill or a focus session, which reads through the source lists alone (`forgetHealth` empties them).
    @Test("Nobody else in the app reads Health: a new reader is named here, together with what holds it")
    func nobodyElseReads() throws {
        var readers: Set<String> = []
        for file in try RepositorySources.swiftFiles(in: ["App"]) where !file.path.hasPrefix("App/Debug/") {
            var function = ""
            for line in file.source.components(separatedBy: "\n") {
                let code: String = line.trimmingCharacters(in: .whitespaces)
                if code.hasPrefix("//") { continue }
                if let name = line.components(separatedBy: "func ").dropFirst().first, line.hasPrefix("    "), !line.hasPrefix("     ") {
                    function = String(name.prefix { $0 != "(" })
                }
                let reads: Bool = [" health.", "profileReader."].contains { code.contains($0) } && !code.hasPrefix("import")
                if reads { readers.insert(function) }
            }
        }
        #expect(readers == [
            // Doors, or behind one.
            "vo2MaxSamples", "reloadHealthFacts", "prepareHealth", "readWheelchairUse", "menstrualCycleLength", "refreshWhoopStepWrites",
            "probeNightHistory",
            // The engine's cycle, asked by the hub's settlement.
            "cycleProvider", "reproductiveStatus",
            // The report a person shares reads through the source lists; the calendar and the end of the consent read nothing.
            "diagnosticsReport", "adoptCalendar", "forgetHealth",
        ], "\(readers.sorted())")
    }

    @Test("\"Delete all data\" and \"Look around first\" forget the same: the hub, the profile, the request, the probe and the source lists")
    func bothForget() throws {
        #expect(try Self.body(of: "resetAfterErasure").contains("forgetHealth()"))
        let change = try Self.body(of: "updatePreferences")
        #expect(change.contains("if admittedHealth, !admitsHealth {") && change.contains("forgetHealth()"))
        let forgotten = try Self.body(of: "forgetHealth")
        for line in [
            "_ = pipelineGate.issueGeneration()", "engine = nil", "coordinator = nil", "notificationCoordinator = nil", "insightsSlot.set(nil)",
            "builtHub = nil", "backgroundRefresh = nil", "profile = nil", "healthFacts = nil", "healthReady = false", "healthGate.reset()",
            "authorization = nil", "healthRequestAnswered = nil", "nightHistoryProbe = nil", "Task { await health.forgetSources() }",
        ] {
            #expect(forgotten.contains(line), "\(line)")
        }
    }

    /// A night counts with a score, and a score needs heart rate. Whoever allowed sleep alone reads "No nights found yet", and this page.
    @Test("\"What do I need?\" names both kinds of data a night needs, in both languages")
    func theNeedsNameHeartRate() throws {
        let key = "detail.firstRun.needs.heartRate"
        let words = try #require(try UIStringCatalogTests.catalog().entries[key])
        #expect(["sleep", "heart rate"].allSatisfy { words.en?.value.contains($0) == true })
        #expect(["睡眠", "心率"].allSatisfy { words.zhHans?.value.contains($0) == true })
        let page = RepositorySources.root.appendingPathComponent("App/Home/Detail/FirstRunDetailPage.swift")
        #expect(try String(contentsOf: page, encoding: .utf8).contains("Text(\"\(key)\")"))
    }

    /// `SampleDayTests.testASheetWithoutAnAnswerComesBackByTheButton` runs it on the Mac.
    @Test("Apple's sheet gone without an answer: the request is forgotten, a return to the app asks nothing, and both buttons ask again")
    func anUnansweredSheet() throws {
        let request = try Self.body(of: "requestHealthAuthorizationOnce")
        #expect(request.first { $0.hasPrefix("guard ") } == "guard admitsHealth, healthRequestAnswered != false else { return }")
        #expect(request.contains("await self.learnHealthAnswer()"), "asked as soon as the sheet has gone")
        let answer = try Self.body(of: "learnHealthAnswer")
        #expect(answer.contains("guard healthRequestAnswered == false else { return }") && answer.contains("authorization = nil"))
        let buttons = [("startUsingHealth", Self.root), ("requestHealthAccess", "App/Ports/AppEnvironment+HealthAccessPort.swift")]
        for (button, path) in buttons {
            let taps = try Self.body(of: button, in: path)
            let again = try #require(taps.firstIndex(of: "askForHealthAgain()"), "\(button)")
            let asks = try #require(taps.firstIndex(of: "await requestHealthAuthorizationOnce()"), "\(button)")
            #expect(again < asks, "\(button)")
        }
    }
}
