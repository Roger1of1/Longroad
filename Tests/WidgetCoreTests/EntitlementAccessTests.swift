import AppCore
import Foundation
import SceneEngine
import Storage
import Testing
@testable import WidgetCore

/// 组件的锁定呈现（阶段 5 B 线，裁定 R-P5-B6）。
@Suite("组件读权益：锁定时不显示场景")
struct EntitlementAccessTests {

    @Test("与主 app 同一份 JSON：EntitlementAccessCache 存进 App Group 的，组件读得出来；没存过或解不开为 nil")
    func readsTheAppsCache() throws {
        let defaults = Fixture.makeDefaults()
        #expect(EntitlementAccess.load(from: defaults) == nil)
        #expect(EntitlementAccess.defaultsKey == AppCoreConstants.Entitlement.accessDefaultsKey)

        let shared = SharedDefaults(defaults)
        let start = Fixture.at(hour: 8)
        let endsAt = Fixture.at(day: 10, hour: 9)
        func subscription(willRenew: Bool?, grace: Date? = nil) -> EntitlementState {
            .subscribed(EntitlementSubscription(
                product: .yearly, periodStart: start, expiresAt: endsAt, isTrial: true, gracePeriodEndsAt: grace, willRenew: willRenew
            ))
        }
        // A plan that does not renew (auto-renew off, or not known): the widget locks itself at its end.
        for state in [subscription(willRenew: false), subscription(willRenew: nil)] {
            try EntitlementAccessCache(state: state, recordedAt: start).save(to: shared)
            #expect(EntitlementAccess.load(from: defaults) == .until(endsAt: endsAt))
        }
        // A plan that renews: drawn unlocked; the app rewrites the cache when it next runs.
        try EntitlementAccessCache(state: subscription(willRenew: true), recordedAt: start).save(to: shared)
        #expect(EntitlementAccess.load(from: defaults) == .unlocked)
        // In a billing grace period: until the grace period's end, renewing or not.
        let graceEnd = endsAt.addingTimeInterval(16 * 86_400)
        try EntitlementAccessCache(state: subscription(willRenew: true, grace: graceEnd), recordedAt: start).save(to: shared)
        #expect(EntitlementAccess.load(from: defaults) == .until(endsAt: graceEnd))
        try EntitlementAccessCache(state: .unlocked, recordedAt: Fixture.at(hour: 8)).save(to: shared)
        #expect(EntitlementAccess.load(from: defaults) == .unlocked)
        for locked: EntitlementState in [.neverSubscribed, .expired(endedAt: endsAt, wasTrial: true), .revoked(at: endsAt)] {
            try EntitlementAccessCache(state: locked, recordedAt: Fixture.at(hour: 8)).save(to: shared)
            #expect(EntitlementAccess.load(from: defaults) == .locked)
        }
        defaults.set(Data("not json".utf8), forKey: EntitlementAccess.defaultsKey)
        #expect(EntitlementAccess.load(from: defaults) == nil)
    }

    @Test("Purchase-free build: unlocked without reading the cache, even when an earlier install left it locked; otherwise the cache")
    func purchaseFreeBuildIgnoresTheCache() throws {
        let defaults = Fixture.makeDefaults()
        try EntitlementAccessCache(state: .expired(endedAt: Fixture.at(hour: 8), wasTrial: true), recordedAt: Fixture.at(hour: 8))
            .save(to: SharedDefaults(defaults))
        let reads = Counter()
        let cached: () -> EntitlementAccess? = {
            reads.increment()
            return EntitlementAccess.load(from: defaults)
        }
        #expect(EntitlementAccess.current(purchasesAvailable: false, cached: cached) == .unlocked)
        #expect(reads.count == 0, "the purchase-free widget never reads the cache")
        #expect(EntitlementAccess.current(purchasesAvailable: true, cached: cached) == .locked)
        #expect(reads.count == 1)
        #expect(EntitlementAccess.current(purchasesAvailable: false) { nil } == .unlocked, "no cache at all: still unlocked")
    }

    @Test("锁定：不打开库，给一条锁定条目（占位原因 locked、线稿、没有按钮、不能点小人），不自己再要")
    func lockedLoaderDoesNotOpenStore() async throws {
        let now = Fixture.at(hour: 10)
        let opens = Counter()
        let row = try Fixture.row(Fixture.snapshot())
        let loader = SceneWidgetLoader(
            gate: { .ready },
            open: {
                opens.increment()
                return FakeSource(snapshotRow: .success(row))
            },
            ageLineFlag: { nil },
            access: { .locked },
            now: { now },
            calendar: Fixture.calendar
        )
        let timeline = await loader.timeline()
        #expect(opens.count == 0)
        #expect(timeline.policy == .never)
        #expect(timeline.entries.count == 1)
        let entry = try #require(timeline.entries.first)
        #expect(entry.isLocked)
        #expect(entry.placeholder == .locked)
        #expect(entry.parameters == SceneWidgetPlaceholder.parameters)
        #expect(!entry.showsFocusButton)
        #expect(!entry.allowsAgeLineTap)
    }

    @Test("A plan that does not renew: the timeline turns into a locked entry at its end; entries before stay; an end past the span → unchanged")
    func trialCapsTimeline() async throws {
        let now = Fixture.at(hour: 10)
        let row = try Fixture.row(Fixture.snapshot())
        func loader(_ access: EntitlementAccess?) -> SceneWidgetLoader {
            SceneWidgetLoader(
                gate: { .ready }, open: { FakeSource(snapshotRow: .success(row)) }, ageLineFlag: { nil },
                access: { access }, now: { now }, calendar: Fixture.calendar
            )
        }
        let full = await loader(.unlocked).timeline()
        let unknown = await loader(nil).timeline()
        #expect(unknown == full, "没判定过按没锁")
        let lastDate = try #require(full.entries.last?.date)
        #expect(lastDate > now)

        let endsAt = now.addingTimeInterval(lastDate.timeIntervalSince(now) / 2)
        let capped = await loader(.until(endsAt: endsAt)).timeline()
        #expect(capped.policy == .never)
        #expect(capped.entries.last == SceneWidgetEntry.locked(at: endsAt))
        #expect(capped.entries.last?.placeholder == .locked)
        #expect(capped.entries.last?.date == endsAt)
        #expect(Array(capped.entries.dropLast()) == full.entries.filter { $0.date < endsAt })
        #expect(capped.entries.dropLast().allSatisfy { !$0.isLocked })

        let far = await loader(.until(endsAt: lastDate.addingTimeInterval(86_400 * 5))).timeline()
        #expect(far == full)

        let expired = await loader(.until(endsAt: now)).timeline()

        #expect(expired == .locked(at: now))
    }
}
