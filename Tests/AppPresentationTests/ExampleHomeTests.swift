import ActionEngine
import AppCore
import FocusSession
import Foundation
import Ingestion
import Insights
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// The sample days, the classic Home's two ("See an example", Roger, 31 October 2026) and the scene Home's three (D-UI-25,
/// 24 December 2026): a day is deterministic, stands at one ordinary moment of the day and has plausible values; Home's two models
/// read all of it (Home, Notes and the detail pages) without a single write, and nothing lands in the defaults domain it is given;
/// every write a port offers is refused and changes nothing; the person in it is an Apple Watch user (no WHOOP anywhere). The
/// classic Home offers its example only until its first settled picture. What the three days say is `ExampleSampleDayTests`. The
/// calendar is UTC on the readout fixtures' day (9 October 2026), the language English.
@Suite("See an example: ExampleDay and ExampleHome")
@MainActor
struct ExampleHomeTests {

    static func calendar() throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        return calendar
    }

    /// The moment `day` stands at on the fixtures' day.
    static func instant(_ day: ExampleHome.Day) throws -> Date {
        ExampleHome.instant(for: day, on: ReadoutFixtures.now, calendar: try calendar())
    }

    /// A volatile defaults domain of the test's own; `persistentDomain(forName:)` shows whether anything was written to it.
    @MainActor
    final class Domain {
        let name: String
        let defaults: UserDefaults

        init() throws {
            let suite = "ExampleHomeTests." + UUID().uuidString
            name = suite
            defaults = try #require(UserDefaults(suiteName: suite))
        }

        var shared: SharedDefaults { SharedDefaults(defaults) }

        /// Nothing was written.
        var isEmpty: Bool { defaults.persistentDomain(forName: name)?.isEmpty ?? true }

        func remove() {
            defaults.removePersistentDomain(forName: name)
        }
    }

    /// What `onWrite` heard.
    @MainActor
    final class Heard {
        var writes: [ExampleHome.Write] = []
    }

    /// The example on `day` whose writes fail the test: a write anywhere is a finding (the "store double" of this suite).
    static func strictHome(_ day: ExampleHome.Day, domain: Domain) throws -> ExampleHome {
        ExampleHome(day: day, at: try instant(day), calendar: try calendar(), language: .en, defaults: domain.shared) { write in
            Issue.record("the example tried to write: \(write.rawValue)")
        }
    }

    /// Home's two models on `home`, loaded as Home loads them, with every detail page read once.
    static func loadEverything(_ home: ExampleHome) async throws -> (scene: SceneScreenModel, readouts: HomeReadoutsModel) {
        let scene = home.sceneModel()
        let readouts = home.readoutsModel(calendar: try calendar())
        await scene.load()
        await readouts.load()
        for page in HomeLayout.Entry.allCases {
            await readouts.loadDetail(page)
        }
        return (scene, readouts)
    }

    // MARK: - Determinism, the moment and plausibility

    @Test("Deterministic: the same day, instant, calendar and language give the same sample; no two days are alike")
    func deterministic() throws {
        let calendar = try Self.calendar()
        for day in ExampleHome.Day.allCases {
            let at = try Self.instant(day)
            let first = ExampleDay.make(day.script, at: at, calendar: calendar, language: .en)
            let second = ExampleDay.make(day.script, at: at, calendar: calendar, language: .en)
            #expect(first == second, "\(day)")
        }
        let at = try Self.instant(.classic(.calm))
        let days: [ExampleDay] = ExampleHome.Day.allCases.map { ExampleDay.make($0.script, at: at, calendar: calendar, language: .en) }
        #expect(days.count == 5)
        for (index, day) in days.enumerated() {
            #expect(days[(index + 1)...].allSatisfy { $0 != day }, "\(ExampleHome.Day.allCases[index])")
        }
        #expect(ExampleHome.ClassicDay.allCases.map(\.other) == [.steepRain, .calm])
    }

    @Test("One ordinary moment: the calm day and the three sample days at 10:30 (bed 23:30), the steep, rainy day at 15:00 (woken 7:30, bed 23:00); the models' clock holds it")
    func standsAtOneMoment() async throws {
        let calendar = try Self.calendar()
        let expected: [ExampleHome.Day: (now: [Int], wake: [Int], bed: [Int])] = [
            .classic(.calm): ([10, 30], [7, 0], [23, 30]),
            .classic(.steepRain): ([15, 0], [7, 30], [23, 0]),
            .sample(.rested): ([10, 30], [7, 0], [23, 30]),
            .sample(.usual): ([10, 30], [7, 0], [23, 30]),
            // Woken early: the short night's one cause.
            .sample(.wornOut): ([10, 30], [5, 30], [23, 30]),
        ]
        let domain = try Domain()
        defer { domain.remove() }
        for day in ExampleHome.Day.allCases {
            let home = try Self.strictHome(day, domain: domain)
            let times = try #require(expected[day])
            func clock(_ date: Date) -> [Int] { [calendar.component(.hour, from: date), calendar.component(.minute, from: date)] }
            #expect(calendar.isDate(home.now, inSameDayAs: ReadoutFixtures.now), "\(day): today")
            #expect(clock(home.now) == times.now, "\(day)")
            #expect(clock(home.sample.todayDetail.since) == times.wake, "\(day): woken")
            #expect(clock(try #require(home.sample.todayDetail.habitualBedtime)) == times.bed, "\(day): bedtime")
            let (scene, readouts) = try await Self.loadEverything(home)
            #expect(readouts.today == LocalDay(date: home.now, calendar: calendar))
            #expect(scene.drawnSnapshot?.generatedAt == home.now.addingTimeInterval(-5 * 60), "\(day): recorded five minutes before")
        }
    }

    @Test("Plausible values on every day: HRV, sleeping heart rate, sleep, bedtimes and steps in everyday ranges")
    func plausible() throws {
        let calendar = try Self.calendar()
        for day in ExampleHome.Day.allCases {
            let sample = ExampleDay.make(day.script, at: try Self.instant(day), calendar: calendar, language: .en)
            let hrv: [Double] = try #require(sample.series[.hrv]).points.compactMap(\.value)
            #expect(hrv.count >= 20 && hrv.allSatisfy { (25...70).contains($0) }, "\(day): HRV \(hrv)")
            let heartRates: [Double] = try #require(sample.series[.sleepingHeartRate]).points.compactMap(\.value)
            #expect(!heartRates.isEmpty && heartRates.allSatisfy { (45...70).contains($0) }, "\(day): \(heartRates)")
            let lastNight = try #require(sample.reports.last)
            let asleep = try #require(lastNight.coverage.asleepHours)
            #expect((5...8.5).contains(asleep), "\(day): asleep \(asleep)")
            // Local minutes: from 21:00 to 03:00.
            let bedtimes: [Double] = try #require(sample.series[.bedtime]).points.compactMap(\.value)
            #expect(bedtimes.count >= 20 && bedtimes.allSatisfy { $0 >= 21 * 60 || $0 <= 3 * 60 }, "\(day): bedtimes \(bedtimes)")
            let steps = try #require(sample.todayDetail.stepsNow)
            #expect((1_000...10_000).contains(steps), "\(day): steps \(steps)")
            #expect((sample.todayDetail.projectedSteps ?? 0) <= sample.todayDetail.stepCap)
            #expect(sample.ageWeekly != nil && sample.scorecard != nil)
            #expect(!sample.snapshotIsUnsettled && sample.backfillProgress.phase == .completed)
        }
    }

    @Test("The calm day's last seven days fill the Notebook's ledger: sleep and steps with a usual, a short night, a low day, one missing night")
    func calmDayLedger() throws {
        let calendar = try Self.calendar()
        let now = try Self.instant(.classic(.calm))
        let sample = ExampleDay.make(ExampleHome.Day.classic(.calm).script, at: now, calendar: calendar, language: .en)
        let today = LocalDay(date: now, calendar: calendar)
        let week = NotebookWeek.make(
            today: today, tiers: [:], sleep: sample.series(.sleepDuration, days: NotebookWeek.sleepRange(today: today)),
            steps: sample.series(.steps, days: NotebookWeek.stepsRange(today: today))
        )
        let sleep = try #require(week.sleep)
        let steps = try #require(week.steps)
        #expect(sleep.usual == 7.6 && steps.usual == 8_400)
        #expect(sleep.values.filter { $0 == nil }.count == 1, "one night with no record: the dash")
        #expect(sleep.values.last == ExampleDay.Script.calibrated.asleepHours, "today's column is last night")
        #expect(steps.values.last == ExampleDay.Script.calibrated.steps, "today's column is today's steps so far")
        #expect(steps.values.allSatisfy { $0 != nil })
        let nights: [Double] = sleep.values.compactMap { $0 }
        #expect(nights.allSatisfy { (5.5...8.5).contains($0) } && nights.contains { $0 < 6.5 }, "a short night among usual ones")
        let days: [Double] = steps.values.compactMap { $0 }
        #expect(days.contains { $0 < 5_000 } && days.contains { $0 > 11_000 }, "a low day and a long walk")
        // The steep, rainy day has neither series: its ledger keeps the recovery row only.
        let rain = ExampleDay.make(ExampleHome.Day.classic(.steepRain).script, at: now, calendar: calendar, language: .en)
        #expect(rain.series[.sleepDuration] == nil && rain.series[.steps] == nil)
    }

    @Test("Every day's picture carries what its sentence asks for, and its report why, so that the pages ask for the same (`DayCall`, `StepsPage`)")
    func pagesKnowTheDaysAdvice() async throws {
        let domain = try Domain()
        defer { domain.remove() }
        for day in ExampleHome.Day.allCases {
            let (scene, readouts) = try await Self.loadEverything(try Self.strictHome(day, domain: domain))
            let step = try #require(day.script.action)
            #expect(step.source.action == step.id, "\(day): a reason the engine has for it")
            guard case .subtitle(let sentence) = scene.chrome, let drawn = scene.drawnSnapshot else {
                Issue.record("\(day): the words are the day's sentence, not \(scene.chrome)")
                continue
            }
            #expect(sentence == ActionCopy.render(step.id, parameters: step.parameters, variant: step.variant, language: .en), "\(day)")
            let walk: DayAdvice? = step.parameters.walkMinutes.map { minutes in DayAdvice.walk(minutes: minutes) }
            #expect(drawn.base.advice == (step.id == .walk ? walk : .easyDay), "\(day)")
            let action = try #require(readouts.action(drawn: drawn), "\(day)")
            #expect(action.actionKey == step.id.rawValue && action.sourceKey == step.source.rawValue, "\(day)")
        }
    }

    // MARK: - Read-only

    @Test("Home and all its detail pages read without a single write; nothing lands in the defaults domain")
    func readsWithoutWriting() async throws {
        let domain = try Domain()
        defer { domain.remove() }
        for day in ExampleHome.Day.allCases {
            let home = try Self.strictHome(day, domain: domain)
            let (scene, readouts) = try await Self.loadEverything(home)
            #expect(scene.snapshot == home.sample.snapshot)
            #expect(readouts.isLoaded)
            for page in HomeLayout.Entry.allCases {
                _ = readouts.dataSources(for: page)
            }
            #expect(home.refusedWrites.isEmpty, "\(day): \(home.refusedWrites)")
        }
        #expect(domain.isEmpty, "the example wrote to its defaults domain")
    }

    @Test("Every write a port offers is refused, reported once, and changes nothing the example reads")
    func writesAreRefused() async throws {
        let domain = try Domain()
        defer { domain.remove() }
        let heard = Heard()
        let home = ExampleHome(
            day: .classic(.calm), at: try Self.instant(.classic(.calm)), calendar: try Self.calendar(), language: .en, defaults: domain.shared
        ) {
            heard.writes.append($0)
        }
        let before = home.sample
        let sessionID = UUID()
        let rating = try #require(SelfRating(rawValue: 4))

        await #expect(throws: ExampleRefusal(write: .startFocus)) { try await home.startFocus(minutes: nil) }
        #expect(try await home.endFocus() == nil)
        await #expect(throws: ExampleRefusal(write: .rateSession)) { try await home.rateSession(rating, sessionID: sessionID) }
        await home.rateSegment(sessionID: sessionID, readingIndex: 0, rating: rating)
        await home.remindOfWalks()
        await home.recordNotificationFeedback(notificationID: "weekly.1", useful: true)
        await #expect(throws: ExampleRefusal(write: .readProducts)) { try await home.entitlementProducts() }
        await #expect(throws: ExampleRefusal(write: .purchase)) { try await home.purchase(.unlock) }
        await #expect(throws: ExampleRefusal(write: .restorePurchases)) { try await home.restorePurchases() }
        home.updatePreferences { $0.bodyAgeOptOut = true }
        home.updateProfileSettings(ProfileSettings(nightSource: .whoop))
        home.updateNotificationReadiness([.acute])
        #expect(await home.applyVO2Calibration(42) == .outOfRange)
        await #expect(throws: ExampleRefusal(write: .whoopCredentials)) {
            try await home.saveWhoopCredentials(clientID: "id", clientSecret: "secret")
        }
        await #expect(throws: ExampleRefusal(write: .whoopConnection)) { try await home.connectWhoop() }
        await home.requestHealthAccess()
        let days = Self.dayRange(home)
        await #expect(throws: ExampleRefusal(write: .export)) {
            try await home.exportWellness(audience: ExportAudience.allCases[0], days: days, passphrase: "passphrase")
        }

        let expected: [ExampleHome.Write] = [
            .startFocus, .endFocus, .rateSession, .rateSegment, .walkReminders, .notificationFeedback, .readProducts, .purchase,
            .restorePurchases, .preferences, .profileSettings, .notificationReadiness, .vo2Calibration, .whoopCredentials,
            .whoopConnection, .healthRequest, .export,
        ]
        #expect(home.refusedWrites == expected)
        #expect(heard.writes == expected)
        #expect(home.sample == before)
        #expect(try await home.currentSession() == nil)
        #expect(home.preferences == AppPreferences(onboardingCompleted: true))
        #expect(home.profileSettings.nightSource == .appleWatch)
        #expect(home.notificationReadiness.isEmpty)
        #expect(home.entitlement == .unlocked && home.whoopState == .notConfigured)
        #expect(await home.latestAgeWeekly() == before.ageWeekly, "body age stays on: the opt-out was refused")
        #expect(domain.isEmpty)
    }

    @Test("Home's Start focus in the example starts nothing: the port does not let a session begin, so no write is asked for")
    func startFocusStartsNothing() async throws {
        let domain = try Domain()
        defer { domain.remove() }
        let home = try Self.strictHome(.classic(.calm), domain: domain)
        let scene = home.sceneModel()
        await scene.load()
        await scene.startFocus()
        #expect(scene.session == nil && !scene.isSessionActive)
        #expect(scene.endSheet == nil && !scene.paywallRequested)
        #expect(home.refusedWrites.isEmpty)
        scene.noticeTask?.cancel()
    }

    // MARK: - What it shows

    @Test("The calm day: a gentle slope at Steady, HRV inside the usual range, clear now, body age out of calibration, the walk on the verdict line")
    func calmDay() async throws {
        let domain = try Domain()
        defer { domain.remove() }
        let home = try Self.strictHome(.classic(.calm), domain: domain)
        let (scene, readouts) = try await Self.loadEverything(home)
        let drawn = try #require(scene.drawnSnapshot)
        #expect(scene.hasSettledSnapshot)
        guard case .reading(let slope)? = readouts.slope(drawn: drawn, firstRun: false, hrv: readouts.series(.hrv)) else {
            Issue.record("the slope has a reading")
            return
        }
        #expect(slope.tier == .steady && slope.slope == .steady && slope.bandWord == .within)
        guard case .forecast(let weather)? = readouts.weather(drawn: drawn, at: home.now) else {
            Issue.record("the weather has a forecast")
            return
        }
        #expect(weather.current == .clear && !weather.next.isEmpty)
        guard case .released? = readouts.bodyAge(drawn: drawn) else {
            Issue.record("body age is out of calibration")
            return
        }
        guard case .subtitle(let line) = scene.chrome else {
            Issue.record("the verdict is the day's action: \(scene.chrome)")
            return
        }
        #expect(!line.isEmpty)
        #expect(readouts.forecastScorecardLines?.isEmpty == false)
        #expect(readouts.sleepWindow(drawn: drawn) != nil && readouts.sleepingHeartRate(drawn: drawn) != nil)
    }

    @Test("The steep, rainy day: a steep slope at Recover, HRV under the usual range, raining now, a short night")
    func steepRainyDay() async throws {
        let domain = try Domain()
        defer { domain.remove() }
        let home = try Self.strictHome(.classic(.steepRain), domain: domain)
        let (scene, readouts) = try await Self.loadEverything(home)
        let drawn = try #require(scene.drawnSnapshot)
        guard case .reading(let slope)? = readouts.slope(drawn: drawn, firstRun: false, hrv: readouts.series(.hrv)) else {
            Issue.record("the slope has a reading")
            return
        }
        #expect(slope.tier == .recover && slope.slope == .recover && slope.bandWord == .below)
        guard case .forecast(let weather)? = readouts.weather(drawn: drawn, at: home.now) else {
            Issue.record("the weather has a forecast")
            return
        }
        #expect(weather.current == .rain)
        #expect((readouts.sleptHours(drawn: drawn) ?? 24) < 6)
    }

    @Test("An Apple Watch person: the night source, the cycles and every detail page's sources name no WHOOP")
    func appleWatchOnly() async throws {
        let domain = try Domain()
        defer { domain.remove() }
        for day in ExampleHome.Day.allCases {
            let home = try Self.strictHome(day, domain: domain)
            let (_, readouts) = try await Self.loadEverything(home)
            #expect(readouts.nightSource == .appleWatch)
            #expect(home.sample.reports.allSatisfy { $0.cycleID.rawValue.hasPrefix("aw-") })
            for page in HomeLayout.Entry.allCases {
                #expect(!readouts.showsDataByWhoop(for: page), "\(day) \(page)")
                #expect(readouts.dataSources(for: page).allSatisfy { $0.source != .whoop }, "\(day) \(page)")
            }
        }
    }

    // MARK: - Where it is offered

    @Test("Home offers the example before its first settled picture (open or locked), never while the entitlement is pending or in a focus session")
    func offeredOnHome() {
        for access in [HomeLayout.Access.open, .pendingEntitlement, .locked] {
            for settled in [false, true] {
                for stage in HomeLayout.SessionStage.allCases {
                    let offers = ExampleEntry.offersOnHome(access: access, hasSettledSnapshot: settled, stage: stage)
                    #expect(offers == (access != .pendingEntitlement && !settled && stage == .idle), "\(access) \(settled) \(stage)")
                }
            }
        }
    }

    /// The sample's own days, for the calls that take a range.
    private static func dayRange(_ home: ExampleHome) -> ClosedRange<LocalDay> {
        let days = home.sample.reports.map(\.day)
        return (days.first ?? ReadoutFixtures.today)...(days.last ?? ReadoutFixtures.today)
    }
}
