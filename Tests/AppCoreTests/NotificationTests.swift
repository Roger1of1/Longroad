import FocusSession
import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import AppCore

@Suite("通知计划与急性通知闸门（规格 10.5、7.4）")
struct NotificationTests {

    @Test("走动通知：每个走动段起点一条、≤ 8、时间敏感、id 按会话与序号；运动会话为空")
    func walkNotificationsFollowPlan() throws {
        let id = UUID()
        let start = Fixture.at(day: 0, hour: 10)
        let reading = FocusSessionMachine.start(kind: .reading, at: start, statusTier: .recover, rhythm: Rhythm(readingMinutes: 5, walkingMinutes: 5), id: id)
        let specs = NotificationPlan.requests(for: reading, language: .zhHans)
        #expect(specs.count == 8, "5/5 节奏 3 h 内有 18 个走动段，封顶 8")
        #expect(specs.map(\.at) == Array(reading.plannedSegments.filter { $0.kind == .walking }.map(\.start).prefix(8)))
        #expect(specs.map(\.id) == (0..<8).map { "focus.walk.\(id.uuidString).\($0)" })
        #expect(specs.allSatisfy { $0.isTimeSensitive && $0.title == "起身走走" && $0.body == "走 5 分钟" })
        #expect(NotificationPlan.ids(for: reading) == specs.map(\.id))

        let exercise = FocusSessionMachine.start(kind: .exercise, at: start, statusTier: nil, rhythm: Rhythm.standard(for: nil), id: id)
        #expect(NotificationPlan.requests(for: exercise, language: .zhHans).isEmpty)
    }

    @Test("走动通知正文用该段自己的分钟数（实验会话每对节奏不同；兜底截短的末段按截短后的长度）")
    func walkNotificationBodyUsesOwnSegmentMinutes() {
        let id = UUID()
        let start = Fixture.at(day: 0, hour: 10)
        // 读 25 走 10 | 读 50 走 5 | 读 25 走 5 | 读 50 走 10：第 4 对的走动段 170–180 止于兜底（完整 10 分钟）。
        let rhythms = [
            Rhythm(readingMinutes: 25, walkingMinutes: 10), Rhythm(readingMinutes: 50, walkingMinutes: 5),
            Rhythm(readingMinutes: 25, walkingMinutes: 5), Rhythm(readingMinutes: 50, walkingMinutes: 10),
        ]
        let session = FocusSessionMachine.start(
            kind: .reading, at: start, statusTier: .steady, rhythms: rhythms, id: id, experimentTag: "rhythm-2x2-v1"
        )
        let specs = NotificationPlan.requests(for: session, language: .zhHans)
        #expect(specs.map(\.body) == ["走 10 分钟", "走 5 分钟", "走 5 分钟", "走 10 分钟"])
        #expect(specs.map(\.at) == FocusSessionMachine.transitionTimes(session))
        #expect(specs.map(\.id) == (0..<4).map { "focus.walk.\(id.uuidString).\($0)" })
        // 第一对节奏不代表后面各对：3.1.0 按 `rhythm.walkingMinutes` 会把后面三条都写成 10。
        #expect(session.rhythm.walkingMinutes == 10)

        // 末段走动被兜底截短：读 25 走 5 ×5 之后读 25 走 10，走动 175–180 只剩 5 分钟。
        let cut = FocusSessionMachine.start(
            kind: .reading, at: start, statusTier: .steady,
            rhythms: Array(repeating: Rhythm(readingMinutes: 25, walkingMinutes: 5), count: 5) + [Rhythm(readingMinutes: 25, walkingMinutes: 10)],
            id: id, experimentTag: nil
        )
        #expect(NotificationPlan.requests(for: cut, language: .zhHans).map(\.body) == Array(repeating: "走 5 分钟", count: 6))
    }

    @Test("急性红色通知每日 ≤ 1：第二条拒绝，跨当地日重置，计数持久化")
    func acuteRedCapPerDay() async {
        let clock = TestClock(Fixture.at(day: 0, hour: 22))
        let defaults = makeDefaults()
        let gate = AcuteNotificationGate(defaults: defaults, now: clock.closure, calendar: Fixture.calendar)

        #expect(await gate.permitAcuteRed())
        #expect(await gate.permitAcuteRed() == false)
        #expect(await gate.countToday() == 1)

        let reopened = AcuteNotificationGate(defaults: defaults, now: clock.closure, calendar: Fixture.calendar)
        #expect(await reopened.permitAcuteRed() == false, "新实例读到同一日计数")

        clock.advance(by: 3 * 3_600)   // 次日 01:00
        #expect(await reopened.permitAcuteRed())
        #expect(AppCoreConstants.Notification.dailyAcuteRedCap == 1)
    }

    @Test("SceneSnapshot 与会话段表 / 成本的编码往返相等")
    func codecRoundTrips() throws {
        let base = SceneParameters(
            slopeTier: .gentle, position: 0.42, projectedPosition: 0.6, weather: .cloudy,
            body: BodyShape(spineCurvature: 0.1, strideScale: 1, backpackWeight: 0.7, usesCane: false),
            spirit: Spirit(eyeBrightness: 0.8, headPitchDegrees: 3, footLift: 0.85, cadenceScale: 1),
            posture: .reading, keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: "", ageLine: "比实际 −3 岁", sceneVersion: "3.0.0"
        )
        let snapshot = SceneSnapshot(
            base: base, generatedAt: Fixture.at(day: 0, hour: 10),
            weatherTimeline: [WeatherTransition(at: Fixture.at(day: 0, hour: 7), weather: .rain)],
            postureTimeline: [PostureInterval(start: Fixture.at(day: 0, hour: 10), end: Fixture.at(day: 0, hour: 10.5), posture: .walking, positionDelta: 0.02)],
            eveningEntryAt: Fixture.at(day: 0, hour: 20), ageLineUntil: nil,
            eveningSubtitle: nil
        )
        let data = try SceneSnapshotCodec.encode(snapshot)
        #expect(try SceneSnapshotCodec.decode(data) == snapshot)
        #expect(try SceneSnapshotCodec.encode(snapshot) == data, "同一快照两次编码逐字节相同")

        let segments = [Segment(kind: .reading, start: Fixture.at(day: 0, hour: 10), end: Fixture.at(day: 0, hour: 10.5))]
        #expect(try FocusSessionCodec.decodeSegments(try FocusSessionCodec.encodeSegments(segments)) == segments)
        let cost = FocusCost(elevationBPM: 3.5, slopePer10Min: nil, recoveryMinutes: 4, seatedMinutes: 30, hrCoverage: 0.9)
        #expect(try FocusSessionCodec.decodeCost(try FocusSessionCodec.encodeCost(cost)) == cost)
    }

    @Test("会话记录映射：13 列往返相等；损坏的段表按无会话")
    func recordMapperRoundTrip() throws {
        var state = FocusSessionMachine.start(kind: .reading, at: Fixture.at(day: 0, hour: 10), statusTier: .care, rhythm: Rhythm.standard(for: .care), id: UUID())
        FocusSessionMachine.end(&state, at: Fixture.at(day: 0, hour: 11), reason: .user)
        state.cost = FocusCost(elevationBPM: 6, slopePer10Min: 1, recoveryMinutes: 7, seatedMinutes: 50, hrCoverage: 0.8)
        state.selfRating = SelfRating(rawValue: 5)
        let row = try FocusSessionRecordMapper.snapshot(state)
        #expect(row.hrCoverage == 0.8)
        #expect(row.statusTier == StatusTier.care.rawValue)
        #expect(FocusSessionRecordMapper.state(row) == state)

        var broken = row
        broken.segmentsPayload = Data("not json".utf8)
        #expect(FocusSessionRecordMapper.state(broken) == nil)
    }

    @Test("习惯入睡中位数跨午夜：23:30 与 00:30 的中位是 00:00，不是中午")
    func habitualBedtimeWrapsMidnight() {
        let now = Fixture.at(day: 0, hour: 10)
        var sleeps: [SleepRecord] = []
        for day in 1...4 {
            let end = Fixture.at(day: -day + 1, hour: 7)
            let bedHour: Double = day.isMultiple(of: 2) ? 23.5 : 24.5
            sleeps.append(SleepRecord(
                sleepID: SleepID("s\(day)"), start: Fixture.at(day: -day, hour: bedHour), end: end, timezoneOffset: Fixture.offset,
                isNap: false, scoreState: .scored, totalSleepTime: nil, remTime: nil, slowWaveTime: nil, awakeTime: nil,
                respiratoryRate: nil, sleepNeeded: nil, updatedAt: end
            ))
        }
        let seconds = SceneInputsBuilder.habitualBedtimeSecondsOfDay(sleeps: sleeps, now: now, calendar: Fixture.calendar)
        #expect(seconds == 0)
        let bedtime = SceneInputsBuilder.habitualBedtime(secondsOfDay: 0, now: now, calendar: Fixture.calendar)
        #expect(bedtime == Fixture.at(day: 1, hour: 0), "12:00 之前的入睡钟点按次日凌晨")
        let wake = SceneInputsBuilder.habitualWakeSecondsOfDay(sleeps: sleeps, now: now, calendar: Fixture.calendar)
        #expect(wake == TimeInterval(7 * 3_600))
    }
}
