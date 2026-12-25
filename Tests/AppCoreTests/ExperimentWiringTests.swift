import Experiment
import FocusSession
import Foundation
import Ingestion
import ModelEngine
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 组合根的实验通路装配（阶段 4 收口）：休息日按居住地假日表、生命周期每场现读、HR_base 与预报输入取自场景服务。
/// 真实内存库 + 真场景服务 + 真会话服务（`ExperimentWiring.unitService` 作 planner），假 HealthKit。
@Suite("实验通路装配：休息日、生命周期、HR_base、分段自评标签", .serialized)
struct ExperimentWiringTests {

    /// 当地（+08:00）某日某时。
    private static func local(_ year: Int, _ month: Int, _ day: Int, hour: Int = 10, minute: Int = 0) throws -> Date {
        try #require(Fixture.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)))
    }

    private static func save(_ settings: ProfileSettings, to defaults: SharedDefaults) {
        settings.save(to: defaults.defaults)
    }

    @Test("isRestDay：按居住地假日表判会话当地日——CN 国庆（周四）休、调休上班的周六不休；只判星期时反过来；设置每次现读；日界按 app 日历的时区；手机用和历也按公历查表")
    func restDayFollowsResidenceHolidayTable() throws {
        let defaults = makeDefaults()
        let restDay = ExperimentWiring.restDay(defaults: defaults, locale: Locale(identifier: "en_US"), calendar: Fixture.calendar)
        let nationalDay = try Self.local(2026, 10, 1)
        let makeUpSaturday = try Self.local(2026, 10, 10)
        let wednesday = try Self.local(2026, 9, 30)

        Self.save(ProfileSettings(lifeTableRegion: "CN"), to: defaults)
        #expect(restDay(nationalDay) == true)
        #expect(restDay(makeUpSaturday) == false)
        #expect(restDay(wednesday) == false)

        // 设置页改成只判星期（WORLD）：同一个闭包下一次调用就换表。
        Self.save(ProfileSettings(lifeTableRegion: "WORLD"), to: defaults)
        #expect(restDay(nationalDay) == false)
        #expect(restDay(makeUpSaturday) == true)

        // 设置页没选地区：跟设备地区（zh_CN → CN）。
        Self.save(ProfileSettings(), to: defaults)
        let byLocale = ExperimentWiring.restDay(defaults: defaults, locale: Locale(identifier: "zh_CN"), calendar: Fixture.calendar)
        #expect(byLocale(nationalDay) == true)

        // 日界：+08:00 的 10-01 00:30 是国庆当天；同一时刻在 UTC 日历里还是 9-30（周三）。
        Self.save(ProfileSettings(lifeTableRegion: "CN"), to: defaults)
        let justAfterMidnight = try Self.local(2026, 10, 1, hour: 0, minute: 30)
        #expect(restDay(justAfterMidnight) == true)
        let utc = ExperimentWiring.restDay(defaults: defaults, locale: Locale(identifier: "en_US"), calendar: Calendar.deterministic(offset: 0))
        #expect(utc(justAfterMidnight) == false)

        // 手机日历设成和历（令和 8 年）：时区照用，年月日按公历取——否则查的是「0008-10-01」，表外、退回只判星期（周四 = 工作日）。
        var japanese = Calendar(identifier: .japanese)
        japanese.timeZone = Fixture.calendar.timeZone
        let imperial = ExperimentWiring.restDay(defaults: defaults, locale: Locale(identifier: "en_US"), calendar: japanese)
        #expect(imperial(nationalDay) == true)
    }

    @Test("生产装配的计划：休息日与因子模式都在开会话那一刻现读（改了设置、周任务定了案，下一场就生效）")
    func plannedUnitsReadSettingsAndLifecyclePerSession() async throws {
        let scene = try await SceneServiceTests.Harness(now: Fixture.at(day: 0, hour: 10))
        try await scene.seedNormalDay()
        Self.save(ProfileSettings(lifeTableRegion: "CN"), to: scene.defaults)
        var concluded = ExperimentLifecycleState.initial
        concluded.modes = [.walkLength: .fixedHigh, .readingInterval: .fixedLow]
        try concluded.save(to: scene.defaults)
        let experiment = ExperimentWiring.unitService(
            store: scene.store, health: scene.health, scene: scene.service, defaults: scene.defaults, seed: 7,
            now: scene.clock.closure, calendar: Fixture.calendar, locale: Locale(identifier: "en_US")
        )

        let holidayPlan = await experiment.plan(
            sessionID: UUID(), start: try Self.local(2026, 10, 1), kind: .reading, tier: .steady, explicitRhythm: nil
        )
        #expect(!holidayPlan.units.isEmpty)
        #expect(holidayPlan.units.allSatisfy { $0.isRestDay == true })
        #expect(holidayPlan.units.allSatisfy { $0.timezoneOffset == 8 * 3_600 }, "记下 app 日历的时区偏移")
        // 两因子都已定案：走动 10（高）、读段 50（低），不随机化。
        #expect(holidayPlan.units.allSatisfy { $0.assignedReadingMinutes == 50 && $0.pInterval == 0 })
        #expect(holidayPlan.units.dropFirst().allSatisfy { $0.walkBeforeMinutes == 10 && $0.pWalk == 1 })

        // 周任务把状态改回随机（例如回表之后重新开始）：下一场按新状态。
        try ExperimentLifecycleState.initial.save(to: scene.defaults)
        let workdayPlan = await experiment.plan(
            sessionID: UUID(), start: try Self.local(2026, 9, 30), kind: .reading, tier: .steady, explicitRhythm: nil
        )
        #expect(workdayPlan.units.allSatisfy { $0.isRestDay == false })
        #expect(workdayPlan.units.dropFirst().allSatisfy { $0.pInterval == 0.5 || $0.readingIndex >= 6 })
        #expect(workdayPlan.units.first?.pInterval == nil, "a session's first stretch is not drawn (`rhythm-2x2-v2`)")
    }

    // MARK: - The focus button's minutes ("Focus 40 min", D-UI-25)

    /// The production planner and the length the button names, put together as the composition root does (`AppEnvironment`).
    private static func focusService(_ scene: SceneServiceTests.Harness, seed: UInt64 = 7) -> FocusSessionService {
        let experiment = ExperimentWiring.unitService(
            store: scene.store, health: scene.health, scene: scene.service, defaults: scene.defaults, seed: seed,
            now: scene.clock.closure, calendar: Fixture.calendar, locale: Locale(identifier: "en_US")
        )
        return FocusSessionService(
            store: scene.store, scene: scene.service, health: scene.health,
            activity: FakeLiveActivityPresenter(), notifications: FakeNotificationScheduler(),
            now: scene.clock.closure, idGenerator: { UUID() },
            rhythmForTier: ExperimentWiring.rhythmForTier(defaults: scene.defaults), planner: experiment, language: .en
        )
    }

    /// The minutes the button names, and those of the first stretch of the session a press then starts.
    private static func namedAndStarted(_ scene: SceneServiceTests.Harness, seed: UInt64 = 7) async throws -> (named: Int?, started: Double) {
        let focus = focusService(scene, seed: seed)
        let named = try await focus.focusMinutes()
        let session = try await focus.start(kind: nil)
        let first = try #require(session.plannedSegments.first)
        #expect(session.kind == .reading && first.kind == .reading && first.start == session.start)
        return (named, first.end.timeIntervalSince(first.start) / 60)
    }

    @Test("The minutes on the focus button are the first stretch's, on every kind of day, whichever phone draws the later stretches")
    func buttonNamesTheFirstStretch() async throws {
        let expected: [(tier: StatusTier, minutes: Int)] = [(.go, 50), (.steady, 40), (.care, 30), (.recover, 25)]
        for (tier, minutes) in expected {
            for seed in [UInt64(1), 7, 20_261_225] {
                let scene = try await SceneServiceTests.Harness(now: Fixture.at(day: 0, hour: 10))
                try await scene.seedNormalDay(settlement: try Fixture.settlement(statusTier: tier))
                let session = try await Self.namedAndStarted(scene, seed: seed)
                #expect(session.named == minutes && session.started == Double(minutes), "\(tier) \(seed)")
            }
        }
        // A morning not settled yet: a flat day's length on the button, and in the session.
        let unsettled = try await SceneServiceTests.Harness(now: Fixture.at(day: 0, hour: 10))
        let early = try await Self.namedAndStarted(unsettled)
        #expect(early.named == 40 && early.started == 40)
        // A steep day with a short-term alert, on which nothing is drawn: the hill's own length.
        let alert = try await SceneServiceTests.Harness(now: Fixture.at(day: 0, hour: 10))
        try await alert.seedNormalDay(settlement: try Fixture.settlement(statusTier: .recover))
        let output = DailyEngineOutput(
            cycleID: CycleID("cycle-0"), dayIndex: 30,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: false),
            labels: [], features: [:], baselineZ: [:], acute: .illnessCandidate, acuteIsYellow: true, cusumStatistic: 0,
            cusumIsRed: false, band: .unavailable, longTermFindings: [], behaviorFindings: [], degradations: []
        )
        try await alert.store.appendEvent(
            cycleID: "cycle-0", kind: EngineService.engineRunEventKind, detail: JSONEncoder().encode(output), at: Fixture.at(day: 0, hour: 7.5)
        )
        let steep = try await Self.namedAndStarted(alert)
        #expect(steep.named == 25 && steep.started == 25)
    }

    @Test("The minutes on the focus button follow Settings and the weekly finding, and so does the first stretch")
    func buttonFollowsOwnTimesAndTheFinding() async throws {
        let ownTime = Rhythm(readingMinutes: 35, walkingMinutes: 5)
        var found = ExperimentLifecycleState.initial
        found.modes = [.readingInterval: .fixedHigh]
        let cases: [(name: String, preferences: AppPreferences, state: ExperimentLifecycleState, minutes: Int)] = [
            ("their own time", AppPreferences(rhythmOverrides: RhythmOverrides(steady: ownTime)), .initial, 35),
            ("the comparison is off", AppPreferences(experimentEnabled: false), .initial, 40),
            ("short stretches were found to suit them", AppPreferences(), found, 25),
            ("their own time stands over the finding", AppPreferences(rhythmOverrides: RhythmOverrides(steady: ownTime)), found, 35),
        ]
        for (name, preferences, state, minutes) in cases {
            let scene = try await SceneServiceTests.Harness(now: Fixture.at(day: 0, hour: 10))
            try await scene.seedNormalDay()
            preferences.save(to: scene.defaults)
            try state.save(to: scene.defaults)
            let session = try await Self.namedAndStarted(scene)
            #expect(session.named == minutes && session.started == Double(minutes), "\(name)")
        }
    }

    @Test("The first stretch is as long as the button said, though the morning's settlement has turned the hill before the press")
    func pressKeepsWhatTheButtonSaid() async throws {
        let scene = try await SceneServiceTests.Harness(now: Fixture.at(day: 0, hour: 10))
        let focus = Self.focusService(scene)
        let said = try #require(try await focus.focusMinutes())
        #expect(said == 40, "nothing settled yet: a flat day's length")
        try await scene.seedNormalDay(settlement: try Fixture.settlement(statusTier: .recover))
        #expect(try await focus.focusMinutes() == 25, "the button's next reading")

        let session = try await focus.start(saidMinutes: said)
        #expect(session.kind == .reading && session.statusTier == .recover, "the day is the settled one")
        let stretches = session.plannedSegments.filter { $0.kind == .reading }.map { $0.end.timeIntervalSince($0.start) / 60 }
        #expect(stretches.first == 40 && session.rhythm.readingMinutes == 40)
        #expect(stretches.dropFirst().dropLast().allSatisfy { [25, 50].contains($0) }, "drawn, as on any other day")
        #expect(session.experimentArm == Experiment.protocolTag)
        let units = try await scene.store.experimentUnits(sessionID: session.id.uuidString).map { try ExperimentCodec.decodeUnit($0.payload) }
        let first = try #require(units.first { $0.readingIndex == 0 })
        #expect(first.assignedReadingMinutes == 40 && first.intervalHigh == nil && first.pInterval == nil, "in the log as it was, and not in the comparison")
    }

    @Test("With a workout recognised the focus button names no minutes: its session has no stretches")
    func buttonNamesNoMinutesDuringAWorkout() async throws {
        let scene = try await SceneServiceTests.Harness(now: Fixture.at(day: 0, hour: 10))
        try await scene.seedNormalDay()
        let since = Fixture.at(day: 0, hour: 9.75)
        ActivityRecognitionStore(defaults: scene.defaults).save(ActivityRecognitionSnapshot(
            state: ActivityRecognizerState(current: .exercising, candidate: nil, candidateBuckets: 0, exitGraceRemaining: 0,
                                           stateSince: since, lastExerciseEnd: nil, lastHeartRateAt: since)
        ))
        let focus = Self.focusService(scene)
        #expect(try await focus.focusMinutes() == nil)
        // Pressed with the minutes it still showed: the workout that is recognised now decides, and they count for nothing.
        let session = try await focus.start(saidMinutes: 25)
        #expect(session.kind == .exercise && session.rhythm == FocusConstants.Rhythms.steady)
        #expect(session.plannedSegments.map(\.kind) == [.exercising])
    }

    @Test("生产装配的收尾与分段自评：单元记下的 HR_base 就是场景服务的（与成本四量同源）；分段自评落精神预报标签、输入是场景服务此刻的")
    func sessionEndUsesSceneBaselineAndSegmentRatingRecordsLabel() async throws {
        let scene = try await SceneServiceTests.Harness(now: Fixture.at(day: 0, hour: 10))
        try await scene.seedNormalDay()
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 0, heartRate: 60)
        let experiment = ExperimentWiring.unitService(
            store: scene.store, health: scene.health, scene: scene.service, defaults: scene.defaults, seed: 7,
            now: scene.clock.closure, calendar: Fixture.calendar, locale: Locale(identifier: "en_US")
        )
        let sessionID = UUID()
        let focus = FocusSessionService(
            store: scene.store, scene: scene.service, health: scene.health,
            activity: FakeLiveActivityPresenter(), notifications: FakeNotificationScheduler(),
            now: scene.clock.closure, idGenerator: { sessionID }, planner: experiment,
            language: .zhHans
        )
        _ = try await focus.start(kind: .reading)
        scene.clock.set(Fixture.at(day: 0, hour: 10).addingTimeInterval(20 * 60))
        _ = try await focus.end(reason: .user)

        let baseline = await scene.service.heartRateBaseline()
        #expect(baseline != nil, "夹具的场景服务算得出 HR_base，比较才有意义")
        let units = try await scene.store.experimentUnits(sessionID: sessionID.uuidString).map { try ExperimentCodec.decodeUnit($0.payload) }
        let first = try #require(units.first)
        #expect(first.effectiveMinutes == 20)
        #expect(first.hrBaselineBPM == baseline)

        let rating = try #require(SelfRating(rawValue: 4))
        let at = Fixture.at(day: 0, hour: 10).addingTimeInterval(25 * 60)
        scene.clock.set(at)
        await experiment.segmentRated(sessionID: sessionID, readingIndex: 0, rating: rating, at: at)
        let events = try await scene.store.events(kind: AppCoreConstants.ForecastCalibration.labelEventKind)
        try #require(events.count == 1)
        let label = try CanonicalJSON.decode(ForecastLabel.self, from: events[0].detail)
        #expect(label.rating == 4)
        #expect(label.referenceTime == Fixture.at(day: 0, hour: 10).addingTimeInterval(20 * 60), "参考时刻 = 读段实际终点")
        #expect(label.inputs == (await scene.service.currentForecastInputs()))
    }
}
