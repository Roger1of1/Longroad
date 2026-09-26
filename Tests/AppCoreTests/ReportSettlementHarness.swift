import AgeEngine
import Foundation
import Ingestion
import ModelEngine
import Storage
import VitalsCore
@testable import AppCore

/// 真实结算编排器（真实 `AgeService`）+ 真实场景服务共用一个库（阶段 7 Task 19 风险名单审查第 1、2 条的端到端测试）。
///
/// 时间按 `Fixture`（+08:00）：第 d 天的周期 `cycle-d` 自第 d−1 天 23:00 起，主睡眠 `sleep-d` 于第 d 天 07:00 醒，recovery 挂在
/// `cycle-d` 上。此前 28 天的周期、睡眠与 recovery 直接落库（带能建立、7 日窗够）；WHOOP 这一页、引擎的当夜输出由各次 `settle` 给。
struct ReportSettlementHarness {
    let scene: SceneServiceTests.Harness
    let whoop = ScriptedWhoop()
    let engine = ScriptedEngine()
    let age: AgeService

    var store: VitalsStore { scene.store }

    init(now: Date) async throws {
        scene = try await SceneServiceTests.Harness(now: now)
        age = AgeService(
            store: scene.store,
            profile: UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil),
            settings: ProfileSettings(), lifeTable: try LifeTable.bundled(region: "US"), health: WornWatchSummary(),
            calendar: Fixture.calendar
        )
        let fetchedAt = Fixture.at(day: -1, hour: 12)
        for day in -28...(-1) {
            _ = try await scene.store.ingest(cycle: Fixture.cycle(startDay: day), fetchedAt: fetchedAt)
            _ = try await scene.store.ingest(sleep: Fixture.sleep(endDay: day), fetchedAt: fetchedAt)
            _ = try await scene.store.ingest(recovery: Self.recovery(day: day), fetchedAt: fetchedAt)
        }
    }

    /// 第 `day` 天清晨的 recovery（打过分）。
    static func recovery(day: Int, hrv: Double = 60, updatedAt: Date? = nil) -> RecoveryRecord {
        RecoveryRecord(
            cycleID: CycleID("cycle-\(day)"), sleepID: SleepID("sleep-\(day)"), scoreState: .scored, userCalibrating: false,
            restingHeartRate: 50, hrvRMSSD: hrv, spo2Percentage: nil, skinTempCelsius: nil,
            updatedAt: updatedAt ?? Fixture.at(day: day, hour: 7.2)
        )
    }

    /// 在 `at` 结算第 `day` 天：WHOOP 这一页 = `cycle-day`（进行中）+ `cycle-(day−1)`（刚闭合），今晨 recovery 的 HRV 与更新时刻可调
    ///（改更新时刻 = WHOOP 事后重算）；引擎当夜输出按 `band`（nil = 没有输出，报告核心没建成）与 `swcBand`。场景的步数桶从当天 07:00 起。
    func settle(
        day: Int, band: BandPosition?, swcBand: Bool = true, hrv: Double = 60, recoveryUpdatedAt: Date? = nil, at: Date
    ) async -> SettlementResult {
        scene.clock.set(at)
        await scene.setBuckets(from: Fixture.at(day: day, hour: 7), count: 36, steps: 100, heartRate: 60)
        await engine.set(band: band, swcBand: swcBand)
        await whoop.setPage(
            [Fixture.cycle(startDay: day, isOpen: true), Fixture.cycle(startDay: day - 1)],
            sleeps: [Fixture.sleep(endDay: day - 1), Fixture.sleep(endDay: day)]
        )
        await whoop.setRecovery(Self.recovery(day: day - 1))
        await whoop.setRecovery(Self.recovery(day: day, hrv: hrv, updatedAt: recoveryUpdatedAt))
        let coordinator = SettlementCoordinator(
            whoop: whoop, store: scene.store, health: WornWatchSummary(), engine: engine, age: age,
            now: scene.clock.closure, calendar: Fixture.calendar
        )
        return await coordinator.settle(trigger: .foreground)
    }
}
