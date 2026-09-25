import Foundation
import Ingestion
import Insights
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 结算 → 报告 → 画面，走真实的结算编排器（真实 `AgeService`）与真实的场景服务（阶段 7 Task 19 风险名单审查第 1、2 条）。
///
/// 第 1 条：时钟带亚毫秒零头时，报告的 `generatedAt` 经 `CanonicalJSON` 往返会比结算行的 `settledAt` 小一点点，画面就找不到「这行结算
/// 自己的报告」——不记上屏（之后的修正粘不住）、没有档的报告被列上的旧档顶替。结算时刻截到整毫秒、比较留 1 ms 容差后两处都对。
/// 第 2 条：报告核心没建成（引擎没有当夜输出——真实 `AgeService` 此时状态项也没有档）时，上过屏的周期列保持上屏的档。
@Suite("结算 → 报告 → 画面（真实编排器与场景服务、亚毫秒时钟）", .serialized)
struct ReportSettlementSceneTests {

    /// 亚毫秒的零头。选的是让 `Fixture` 里这几个结算时刻经 `CanonicalJSON` 往返变小的那种；各测试先断言这一点（前提不成立时自己会红）。
    static let fraction: TimeInterval = 0.002_345_677_3

    /// `date` 经 `CanonicalJSON`（1970 起的秒）往返之后的值。
    static func roundTrip(_ date: Date) throws -> Date {
        try #require(try CanonicalJSON.decode([Date].self, from: CanonicalJSON.encode([date])).first)
    }

    static func morning(day: Int) -> Date { Fixture.at(day: day, hour: 7.5).addingTimeInterval(fraction) }

    // MARK: - 第 1 条

    @Test("亚毫秒时钟：结算后场景找到这行结算自己的报告并记上屏；WHOOP 事后重算、档变 Care → 列、报告与画面都粘在上屏的 Go")
    func fractionalClockFindsOwnReportAndPins() async throws {
        let first = Self.morning(day: 0)
        #expect(try Self.roundTrip(first) < first, "前提：这个时刻经 CanonicalJSON 往返会变小")
        let harness = try await ReportSettlementHarness(now: first)
        #expect(await harness.settle(day: 0, band: .above, at: first) == .settled(CycleID("cycle-0")))
        let settlement = try #require(try await harness.store.settlement(forCycle: CycleID("cycle-0")))
        #expect(settlement.settledAt == SettlementCoordinator.settlementInstant(first))
        #expect(settlement.statusTier == StatusTier.go.rawValue)
        // 查找与画面都用软断言：修复退回时每一处用户看得到的后果都各自报红（找不到报告 → 不记上屏 → 修正粘不住）。
        let report = try await DailyReportLog.current(store: harness.store, settlement: settlement)
        #expect(report?.displayTier == .go, "找得到这行结算自己的报告")

        try await harness.scene.service.refreshAfterSettlement()
        #expect(try await harness.scene.latestSnapshot().snapshot.base.slopeTier == .flat)
        let mark = try await DailyReportLog.shownMark(store: harness.store, cycleID: CycleID("cycle-0"))
        #expect(mark?.displayTier == .go, "场景记了上屏")
        let generatedAt = try #require(try await DailyReportLog.latest(store: harness.store, cycleID: CycleID("cycle-0"))).generatedAt
        #expect(mark.map { abs($0.reportGeneratedAt.timeIntervalSince1970 - generatedAt.timeIntervalSince1970) } ?? .infinity
            <= ReportStickiness.generatedAtTolerance)

        let second = first.addingTimeInterval(3_660)
        #expect(try Self.roundTrip(second) < second, "前提：这个时刻经 CanonicalJSON 往返会变小")
        let result = await harness.settle(
            day: 0, band: .below, hrv: 40, recoveryUpdatedAt: Fixture.at(day: 0, hour: 8.4), at: second
        )
        #expect(result == .corrected(CycleID("cycle-0")))
        let corrected = try #require(try await harness.store.settlement(forCycle: CycleID("cycle-0")))
        #expect(corrected.statusTier == StatusTier.go.rawValue, "列粘在上屏的 Go")
        let pinned = try #require(try await DailyReportLog.latest(store: harness.store, cycleID: CycleID("cycle-0")))
        #expect(pinned.displayTier == .go)
        #expect(pinned.revision?.shownTier == .go && pinned.revision?.recomputedTier == .care && pinned.revision?.reason == .whoopRescored)
        #expect(try await DailyReportLog.current(store: harness.store, settlement: corrected) == pinned)
        try await harness.scene.service.refreshAfterSettlement()
        #expect(try await harness.scene.latestSnapshot().snapshot.base.slopeTier == .flat, "画面仍是上屏的 Go")
        #expect(try await harness.store.events(kind: ReportShown.eventKind).count == 1)
    }

    @Test("亚毫秒时钟：报告说没有档（带层没激活 → haze 全）→ 画面是虚线坡 + Steady，不画列上沿用的昨天的 Go；也不记上屏")
    func noTierReportNeverDrawsStaleColumn() async throws {
        let harness = try await ReportSettlementHarness(now: Self.morning(day: 0))
        #expect(await harness.settle(day: 0, band: .above, at: Self.morning(day: 0)) == .settled(CycleID("cycle-0")))
        try await harness.scene.service.refreshAfterSettlement()
        #expect(try await harness.scene.latestSnapshot().snapshot.base.slopeTier == .flat)

        let next = Self.morning(day: 1)
        #expect(try Self.roundTrip(next) < next, "前提：这个时刻经 CanonicalJSON 往返会变小")
        #expect(await harness.settle(day: 1, band: .unavailable, swcBand: false, at: next) == .settled(CycleID("cycle-1")))
        let settlement = try #require(try await harness.store.settlement(forCycle: CycleID("cycle-1")))
        #expect(settlement.statusTier == StatusTier.go.rawValue, "没有档时列保持上次结算的值（昨天的 Go）")
        let report = try #require(try await DailyReportLog.latest(store: harness.store, cycleID: CycleID("cycle-1")))
        #expect(report.displayTier == nil && report.haze.isFull && report.haze.reasons.contains(.bandNotEstablished))
        #expect(try await DailyReportLog.current(store: harness.store, settlement: settlement) == report, "找得到这行结算自己的报告")

        try await harness.scene.service.refreshAfterSettlement()
        let base = try await harness.scene.latestSnapshot().snapshot.base
        #expect(base.slopeTier == .gentle, "Steady，不是列上的 Go")
        #expect(base.sketch.contains(.dashedGround))
        #expect(try await DailyReportLog.shownMark(store: harness.store, cycleID: CycleID("cycle-1")) == nil)
    }

    // MARK: - 第 2 条

    @Test("报告核心没建成、这个周期没上过屏（真实 AgeService：引擎没有输出时状态项也没有档）→ 列保持这个周期上次的值；落 reportFailed；画面按结算画")
    func failureBeforeShownKeepsColumn() async throws {
        let harness = try await ReportSettlementHarness(now: Self.morning(day: 0))
        #expect(await harness.settle(day: 0, band: .above, at: Self.morning(day: 0)) == .settled(CycleID("cycle-0")))
        let later = Self.morning(day: 0).addingTimeInterval(3_660)
        let result = await harness.settle(day: 0, band: nil, hrv: 40, recoveryUpdatedAt: Fixture.at(day: 0, hour: 8.4), at: later)
        #expect(result == .corrected(CycleID("cycle-0")))
        let settlement = try #require(try await harness.store.settlement(forCycle: CycleID("cycle-0")))
        #expect(settlement.settledAt == SettlementCoordinator.settlementInstant(later))
        #expect(settlement.statusTier == StatusTier.go.rawValue)
        #expect(try await harness.scene.degradedCount(key: SettlementDegradation.reportFailed) == 1)
        #expect(try await DailyReportLog.current(store: harness.store, settlement: settlement) == nil)
        #expect(try await DailyReportLog.reports(store: harness.store, cycleID: CycleID("cycle-0")).count == 1)

        try await harness.scene.service.refreshAfterSettlement()
        #expect(try await harness.scene.latestSnapshot().snapshot.base.slopeTier == .flat)
        #expect(try await harness.store.events(kind: ReportShown.eventKind).isEmpty, "按结算画不记上屏")
    }

    @Test("报告核心没建成、这个周期上过屏（记号指向 Go 那份，列此刻是后落的未上屏修正 Care）→ 列取上屏的 Go，不取这个周期上次的 Care；画面画 Go")
    func failureAfterShownKeepsShownTier() async throws {
        let harness = try await ReportSettlementHarness(now: Self.morning(day: 0))
        #expect(await harness.settle(day: 0, band: .above, at: Self.morning(day: 0)) == .settled(CycleID("cycle-0")))
        let shown = try #require(try await DailyReportLog.latest(store: harness.store, cycleID: CycleID("cycle-0")))
        // 场景读到这份（Go）画上屏；它的上屏记号落下之前，WHOOP 事后重算的修正（Care）先落了——那时还没有记号，修正直接替换、列变 Care。
        let correctedAt = Self.morning(day: 0).addingTimeInterval(1_800)
        #expect(await harness.settle(
            day: 0, band: .below, hrv: 40, recoveryUpdatedAt: Fixture.at(day: 0, hour: 7.9), at: correctedAt
        ) == .corrected(CycleID("cycle-0")))
        #expect(try await harness.store.settlement(forCycle: CycleID("cycle-0"))?.statusTier == StatusTier.care.rawValue)
        #expect(try await DailyReportLog.markShown(shown, at: correctedAt.addingTimeInterval(1), store: harness.store))

        let later = Self.morning(day: 0).addingTimeInterval(3_660)
        let result = await harness.settle(day: 0, band: nil, hrv: 38, recoveryUpdatedAt: Fixture.at(day: 0, hour: 8.4), at: later)
        #expect(result == .corrected(CycleID("cycle-0")))
        let settlement = try #require(try await harness.store.settlement(forCycle: CycleID("cycle-0")))
        #expect(settlement.statusTier == StatusTier.go.rawValue, "列取上屏的档")
        #expect(try await harness.scene.degradedCount(key: SettlementDegradation.reportFailed) == 1)
        #expect(try await DailyReportLog.current(store: harness.store, settlement: settlement) == nil)
        try await harness.scene.service.refreshAfterSettlement()
        #expect(try await harness.scene.latestSnapshot().snapshot.base.slopeTier == .flat)
    }
}
