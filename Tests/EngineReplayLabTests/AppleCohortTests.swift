import Foundation
import Ingestion
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// 阶段 7 车道 I Task 29：只戴 Apple Watch 的成对队列（引擎未改）。结构性质与缩小版；完整规模的数在 `docs/replay-results.md` 第 23 节。
@Suite("Apple 单持队列（车道 I Task 29）")
struct AppleCohortTests {

    private static let seed: UInt64 = 20_260_923

    private func user(_ index: Int, days: Int = 420) -> SyntheticUser {
        SyntheticUser.generate(populationSeed: Self.seed, userIndex: index, dayRange: days...days)
    }

    @Test("生理：Apple 口径与「RHR 不取整」逐夜只差 WHOOP 的缺失（SpO2 / 皮温），其余逐位相同")
    func physiologyMatchesUnrounded() {
        for index in 0..<4 {
            let u = user(index)
            let apple = PhysiologyModel.observe(user: u, effects: [], data: .appleWatch)
            let unrounded = PhysiologyModel.observe(user: u, effects: [], data: .unroundedRHR)
            #expect(apple.count == unrounded.count)
            for (a, w) in zip(apple, unrounded) {
                #expect(a.restingHeartRate == w.restingHeartRate)
                #expect(a.hrvRMSSD == w.hrvRMSSD && a.respiratoryRate == w.respiratoryRate)
                #expect(a.onset == w.onset && a.sleepEnd == w.sleepEnd && a.totalSleepMinutes == w.totalSleepMinutes)
                #expect(a.spo2 != nil && a.skinTemp != nil)
                if let spo2 = w.spo2 { #expect(a.spo2 == spo2) }
            }
        }
    }

    @Test("WHOOP 口径不受影响：生产口径的 RHR 仍取整")
    func whoopVariantsUnchanged() {
        let u = user(1)
        let production = PhysiologyModel.observe(user: u, effects: [], data: .production)
        let unrounded = PhysiologyModel.observe(user: u, effects: [], data: .unroundedRHR)
        for (p, w) in zip(production, unrounded) {
            #expect(p.restingHeartRate == w.restingHeartRate.rounded())
        }
    }

    @Test("手表档：同一个人每次抽到同一只表；机型决定 RMSSD、腕温与 SpO2 有无")
    func deviceProfileDeterministic() {
        var seen: Set<AppleDeviceClass> = []
        for index in 0..<60 {
            let u = user(index, days: 60)
            let profile = AppleDeviceProfile.sample(user: u)
            #expect(profile == AppleDeviceProfile.sample(user: u))
            #expect(AppleMeasurementParameters.wearRate.contains(profile.wearRate))
            if !profile.deviceClass.hasSpO2 { #expect(!profile.spo2Readable) }
            seen.insert(profile.deviceClass)
        }
        #expect(seen == Set(AppleDeviceClass.allCases))
    }

    @Test("读数：没戴的夜为 nil；只有 Series 12 有 RMSSD；腕温前 5 个戴表夜没有、SE 恒没有；两次生成逐位相同")
    func readingsShape() throws {
        for index in 0..<12 {
            let u = user(index)
            let observations = PhysiologyModel.observe(user: u, effects: [], data: .appleWatch)
            let profile = AppleDeviceProfile.sample(user: u)
            let readings = AppleReadingModel.readings(user: u, observations: observations, effects: [], profile: profile)
            #expect(readings == AppleReadingModel.readings(user: u, observations: observations, effects: [], profile: profile))
            let worn = readings.compactMap { $0 }
            #expect(worn.count > readings.count / 3 && worn.count < readings.count)
            #expect(worn.allSatisfy { ($0.rmssd != nil) == profile.deviceClass.hasRMSSD })
            #expect(worn.prefix(AppleMeasurementParameters.wristTemperatureWarmupNights).allSatisfy { $0.wristTemperature == nil })
            if profile.deviceClass.hasWristTemperature {
                #expect(worn.dropFirst(AppleMeasurementParameters.wristTemperatureWarmupNights).allSatisfy { $0.wristTemperature != nil })
            } else {
                #expect(worn.allSatisfy { $0.wristTemperature == nil })
            }
            #expect(worn.allSatisfy { ($0.spo2 != nil) == profile.spo2Readable })
            #expect(worn.allSatisfy { $0.sleepRHR == ($0.sleepRHR * 10).rounded() / 10 })
        }
    }

    @Test("记录：周期号 aw-、没戴的夜不出周期、Apple 日聚合的键与窗、strain 恒 nil；经生产建行后有占位行")
    func recordsShape() throws {
        let u = user(2)
        let observations = PhysiologyModel.observe(user: u, effects: [], data: .appleWatch)
        let output = AppleRecordAssembler.assemble(user: u, observations: observations, effects: [])
        let records = output.records
        let worn = output.readings.compactMap { $0 }.count
        #expect(!records.cycles.isEmpty && records.cycles.count <= worn)
        #expect(records.cycles.allSatisfy { AppleNightRecord.isAppleNight($0.cycleID) && $0.strain == nil })
        #expect(Set(records.appleDailies.keys) == Set(records.cycles.map(\.cycleID)))
        #expect(records.appleDailies.values.allSatisfy { $0.coversSingleWakingDay })
        #expect(records.nightByCycle.count == records.cycles.count)
        let rows = UserReplay.rows(records: records, anchor: nil)
        #expect(rows.contains { $0.cycleID.rawValue.hasPrefix(FeatureRowBuilder.missingCycleIDPrefix) })
        #expect(rows.contains { $0.isScored })
    }

    @Test("急性簇前后强制戴着（与 WHOOP 口径一样量检出、不量缺失）")
    func acuteClustersForceWear() {
        let u = user(3, days: 700)
        let effects = EffectSchedule.effects(for: .appleAcute, user: u)
        let observations = PhysiologyModel.observe(user: u, effects: effects, data: .appleWatch)
        let readings = AppleReadingModel.readings(
            user: u, observations: observations, effects: effects, profile: AppleDeviceProfile.sample(user: u)
        )
        let forced = observations.indices.filter { EffectLoad(effects: effects, night: $0).forcesWorn }
        #expect(!forced.isEmpty)
        #expect(forced.allSatisfy { readings[$0] != nil })
    }

    @Test("T33a（ModelEngine 2.14.0）：Apple 口径的档案带 nightSource，两列协变量建立得起来，睡眠 RHR 入滤波（2.13.0 从不入，第 23 节）")
    func appleProfileFiltersRHR() {
        var memo = CalibrationMemo()
        let u = user(4, days: 300)
        let trace = UserReplay.run(
            user: u, scenario: .appleNull, effects: [], calibrationSimulations: 100, memo: &memo
        )
        #expect(!trace.days.isEmpty)
        #expect(trace.rows.allSatisfy { AppleNightRecord.isAppleNight($0.cycleID) || $0.cycleID.rawValue.hasPrefix("missing-") })
        let rhrUpdates = trace.days.filter { $0.rhrUpdated }.count
        #expect(rhrUpdates > trace.days.count / 2)
        // 缺列的下标按 WHOOP 三列口径记：Apple 的 strain 列是结构性没有，不算缺。
        #expect(trace.days.allSatisfy { !($0.missingCovariateColumns ?? []).contains(0) })
        // 同一个人的 WHOOP 口径照旧（档案不带 nightSource）。
        var whoopMemo = CalibrationMemo()
        let whoop = UserReplay.run(user: u, scenario: .null, effects: [], calibrationSimulations: 100, memo: &whoopMemo)
        #expect(whoop.days.contains { $0.rhrUpdated })
    }

    @Test("消融（车道 I T33c）：取数照旧、逐夜成对——每夜都戴则每夜有读数；RHR / 呼吸率无噪声只动那一项；腕温到处都有且没有空窗；其余逐位相同")
    func ablationsArePaired() {
        let u = user(5, days: 200)
        let observations = PhysiologyModel.observe(user: u, effects: [], data: .appleWatch)
        let profile = AppleDeviceProfile.sample(user: u)
        func readings(_ ablation: AppleAblation) -> [AppleNightReading?] {
            AppleReadingModel.readings(user: u, observations: observations, effects: [], profile: profile, ablation: ablation)
        }
        let base = readings(.baseline)
        #expect(base == AppleReadingModel.readings(user: u, observations: observations, effects: [], profile: profile))
        #expect(readings(.fullWear).allSatisfy { $0 != nil })
        let quietRHR = readings(.quietRHR)
        let quietRespiration = readings(.quietRespiration)
        let wrist = readings(.wristTemperatureEverywhere)
        for night in observations.indices {
            guard let b = base[night] else {
                #expect(quietRHR[night] == nil && quietRespiration[night] == nil)
                continue
            }
            let r = quietRHR[night]
            #expect(r?.sleepRHR == ((observations[night].restingHeartRate + profile.sleepRHROffset) * 10).rounded() / 10)
            #expect(r?.respiratoryRate == b.respiratoryRate && r?.sdnn == b.sdnn && r?.totalSleepMinutes == b.totalSleepMinutes)
            let q = quietRespiration[night]
            #expect(q?.respiratoryRate == observations[night].respiratoryRate && q?.sleepRHR == b.sleepRHR)
        }
        let firstWorn = base.firstIndex { $0 != nil }
        #expect(firstWorn.map { wrist[$0]?.wristTemperature != nil || observations[$0].skinTemp == nil } ?? true)
    }

    @Test("消融预设：WHOOP 一对 + 六种 Apple 口径各一对；数据口径与消融一一对应，只有 Apple 口径算 Apple")
    func ablationPreset() {
        let scenarios = ReplayConfiguration.appleAblation.scenarios
        #expect(scenarios.count == 2 + 2 * AppleAblation.allCases.count)
        #expect(scenarios.contains(.null) && scenarios.contains(.acute) && scenarios.contains(.appleNull))
        for ablation in AppleAblation.allCases {
            #expect(ablation.dataVariant.appleAblation == ablation)
            #expect(scenarios.contains(ReplayScenario.apple(ablation, effects: .acute)))
        }
        // 车道 I T33b 的三个负荷口径（L∅ / L0 / L1）也是 Apple 口径，测量层同原口径（消融 = baseline）。
        let loadVariants: [ReplayScenario.DataVariant] = [.appleWatchLoadNone, .appleWatchLoadStrain, .appleWatchLoadColumn]
        // The TS-6 realism variants' Apple forms (V1a, V7a, V7ar) are Apple data too, with the original measurement layer.
        let realismVariants: [ReplayScenario.DataVariant] = [.appleWatchRealismWear, .appleWatchRealismAll, .appleWatchRealismAllRealWear]
        #expect(ReplayScenario.DataVariant.allCases.filter { $0.isAppleWatch }.count
            == AppleAblation.allCases.count + loadVariants.count + realismVariants.count)
        #expect(realismVariants.allSatisfy { $0.appleAblation == .baseline })
        #expect(loadVariants.allSatisfy { $0.appleAblation == .baseline })
        #expect(!ReplayScenario.DataVariant.production.isAppleWatch)
        #expect(ReplayScenario.apple(.baseline, effects: .none) == .appleNull)
    }

    @Test("预设：apple 与 apple-holdout 只差种子；Apple 急性注入配 Apple 空跑")
    func presets() {
        #expect(ReplayConfiguration.apple.scenarios == [.null, .acute, .appleNull, .appleAcute].sorted())
        #expect(ReplayConfiguration.apple.populationSeeds == ReplayConfiguration.tuningSeeds)
        #expect(ReplayConfiguration.appleHoldout.populationSeeds == ReplayConfiguration.holdoutSeeds)
        #expect(ReplayConfiguration.appleHoldout.scenarios == ReplayConfiguration.apple.scenarios)
        #expect(ReplayScenario.appleAcute.pairedNull == .appleNull)
        #expect(ReplayScenario.appleNull.title.contains("Apple Watch"))
    }

    @Test("缩小版成对回放：两口径都跑、手表档与覆盖入账、AG–AI 三张表都出；确定性")
    func smallPairedRun() throws {
        let configuration = ReplayConfiguration(
            populationSeeds: [Self.seed], usersPerSeed: SlowTests.scale(quick: 2, full: 6), dayRange: 380...390,
            calibrationSimulations: 100, scenarios: [.null, .acute, .appleNull, .appleAcute]
        )
        let results = ReplayLab.runSequentially(configuration)
        #expect(results.outcomes.allSatisfy { $0.appleDevice != nil && $0.nullTallies[.appleNull] != nil })
        #expect(results.appleCoverage.total.users == results.outcomes.count)
        let markdown = ReplayReport.appleMarkdown(results, command: "test", section: .p7AppleCohort)
        #expect(markdown.contains("### 23.AG.") && markdown.contains("### 23.AH.") && markdown.contains("### 23.AI."))
        #expect(!markdown.contains("AJ."))
        // 第 24 节（T33a）多一张 AJ 验收表；留出子表的红色预算放宽到 3.15。
        let t33 = ReplayReport.appleMarkdown(results, command: "test", section: .p7AppleDevice)
        #expect(t33.contains("### 24.AG.") && t33.contains("### 24.AJ."))
        #expect(t33.contains("(ii) 协变量已建立的天（全体）") && t33.contains("≥ 90%"))
        let holdout = ReplayReport.appleMarkdown(results, command: "test", section: .p7AppleDeviceHoldout)
        #expect(holdout.contains("### 24h.AJ."))
        #expect(ReplayLab.runSequentially(configuration) == results)
    }
}
