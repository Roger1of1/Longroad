import Foundation
import Ingestion
import Storage
import Synchronization
import Testing
import VitalsCore
@testable import AppCore

/// 规格 6.3「高血压提示事件 … 同时触发一次『建议测血压』提示」（2026-10-08）：结算之后读近 90 天最新一次 Apple Watch 血压提示，
/// 比上次提示过的新才预约一条；同一次事件只提一次（按整秒比）；超过 7 天的旧事件只记下不提；没有事件、没注入都不提。
@Suite("通知协调器：建议测血压（规格 6.3）", .serialized)
struct BloodPressurePromptTests {

    /// 可变的「最新一次血压提示事件」。
    final class NoticeBox: Sendable {
        private let value = Mutex<Date?>(nil)
        var current: Date? { value.withLock { $0 } }
        func set(_ date: Date?) { value.withLock { $0 = date } }
    }

    static func coordinator(
        notice: NoticeBox?, clock: TestClock, defaults: SharedDefaults
    ) throws -> (coordinator: NotificationCoordinator, scheduler: FakeNotificationScheduler) {
        let store = try Fixture.makeStore()
        let engine = EngineService(store: store, profile: NotificationCoordinatorTests.profile, seed: 1, now: clock.closure)
        let scheduler = FakeNotificationScheduler()
        let gate = AcuteNotificationGate(defaults: defaults, now: clock.closure, calendar: Fixture.calendar)
        var source: (@Sendable (Date) async -> Date?)?
        if let notice {
            source = { _ in notice.current }
        }
        let coordinator = NotificationCoordinator(
            store: store, engine: engine, scheduler: scheduler, gate: gate, defaults: defaults,
            now: clock.closure, calendar: Fixture.calendar, isForeground: { false },
            latestBloodPressureNotice: source, language: .zhHans
        )
        return (coordinator, scheduler)
    }

    static func prompts(_ scheduler: FakeNotificationScheduler) async -> [NotificationRequestSpec] {
        let all = await scheduler.scheduled
        return all.filter { $0.id.hasPrefix(AppCoreConstants.Notification.bloodPressureIDPrefix) }
    }

    @Test("有新事件 → 时段内立即预约一条（不带反馈类别、不加急）；同一次事件不再提；更新的事件再提一次")
    func promptsOncePerEvent() async throws {
        let clock = TestClock(Fixture.at(day: 5, hour: 9))
        let notice = NoticeBox()
        let event = Fixture.at(day: 4, hour: 21)
        notice.set(event)
        let (coordinator, scheduler) = try Self.coordinator(notice: notice, clock: clock, defaults: makeDefaults())

        await coordinator.afterSettlement()
        let first = await Self.prompts(scheduler)
        let copy = NotificationCopy.bloodPressurePrompt(language: .zhHans)
        #expect(first == [NotificationRequestSpec(
            id: "bloodPressure.\(Int(event.timeIntervalSince1970))", at: Fixture.at(day: 5, hour: 9),
            title: copy.title, body: copy.body, isTimeSensitive: false
        )])
        #expect(copy.title == "可以量一次血压")

        clock.advance(by: 3_600)
        await coordinator.afterSettlement()
        #expect(await Self.prompts(scheduler).count == 1, "同一次事件只提一次")

        let later = Fixture.at(day: 5, hour: 9.5)
        notice.set(later)
        await coordinator.afterSettlement()
        let all = await Self.prompts(scheduler)
        #expect(all.count == 2)
        #expect(all.last?.id == "bloodPressure.\(Int(later.timeIntervalSince1970))")
    }

    @Test("22:00 之后的结算：顺延到次日 07:00；记号在同一个 App Group 里，新建的协调器也不再提同一次事件")
    func defersAtNightAndRemembersAcrossInstances() async throws {
        let clock = TestClock(Fixture.at(day: 5, hour: 23))
        let defaults = makeDefaults()
        let notice = NoticeBox()
        notice.set(Fixture.at(day: 5, hour: 20))
        let (coordinator, scheduler) = try Self.coordinator(notice: notice, clock: clock, defaults: defaults)
        await coordinator.afterSettlement()
        #expect(await Self.prompts(scheduler).map(\.at) == [Fixture.at(day: 6, hour: 7)])

        let (again, secondScheduler) = try Self.coordinator(notice: notice, clock: clock, defaults: defaults)
        await again.afterSettlement()
        #expect(await Self.prompts(secondScheduler).isEmpty)
    }

    @Test("事件时刻带毫秒：记号按整秒比，下一次结算不再提（存日期的话编码取整到秒，解回来可能比原值早、每次都重提）")
    func fractionalSecondEventIsPromptedOnce() async throws {
        for fraction in [0.25, 0.4, 0.5, 0.75] {
            let clock = TestClock(Fixture.at(day: 5, hour: 9))
            let notice = NoticeBox()
            let event = Fixture.at(day: 4, hour: 21).addingTimeInterval(fraction)
            notice.set(event)
            let (coordinator, scheduler) = try Self.coordinator(notice: notice, clock: clock, defaults: makeDefaults())
            await coordinator.afterSettlement()
            clock.advance(by: 3_600)
            await coordinator.afterSettlement()
            let prompts = await Self.prompts(scheduler)
            #expect(prompts.map(\.id) == ["bloodPressure.\(Int(event.timeIntervalSince1970))"], "小数 \(fraction)")
        }
    }

    @Test("事件结束超过 7 天才读到（升级后第一次结算读到旧事件）：只记下、不提；之后的新事件照常提一次")
    func staleEventIsRecordedWithoutPrompt() async throws {
        let clock = TestClock(Fixture.at(day: 12, hour: 9))
        let notice = NoticeBox()
        notice.set(Fixture.at(day: 4, hour: 21))
        let (coordinator, scheduler) = try Self.coordinator(notice: notice, clock: clock, defaults: makeDefaults())
        await coordinator.afterSettlement()
        #expect(await Self.prompts(scheduler).isEmpty, "7.5 天前的事件不提")

        clock.advance(by: 3_600)
        await coordinator.afterSettlement()
        #expect(await Self.prompts(scheduler).isEmpty, "记下了，也不补发")

        let fresh = Fixture.at(day: 12, hour: 8)
        notice.set(fresh)
        await coordinator.afterSettlement()
        #expect(await Self.prompts(scheduler).map(\.id) == ["bloodPressure.\(Int(fresh.timeIntervalSince1970))"])
    }

    @Test("没有事件、或没注入事件来源 → 不提")
    func noEventNoPrompt() async throws {
        let clock = TestClock(Fixture.at(day: 5, hour: 9))
        let empty = NoticeBox()
        let (withSource, scheduler) = try Self.coordinator(notice: empty, clock: clock, defaults: makeDefaults())
        await withSource.afterSettlement()
        #expect(await Self.prompts(scheduler).isEmpty)

        let (withoutSource, other) = try Self.coordinator(notice: nil, clock: clock, defaults: makeDefaults())
        await withoutSource.afterSettlement()
        #expect(await Self.prompts(other).isEmpty)
    }
}
