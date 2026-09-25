import Foundation
import Ingestion
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

@Suite("合成人群：确定性、空假设的形状、注入效应只改该改的")
struct SyntheticUserTests {

    private static let seed: UInt64 = 20_260_923

    private func user(_ index: Int, days: Int = 400) -> SyntheticUser {
        SyntheticUser.generate(populationSeed: Self.seed, userIndex: index, dayRange: days...days)
    }

    @Test("同一 (种子, 序号) 两次生成逐位相同；换序号不同；三条随机流互不干扰")
    func generationIsDeterministic() {
        #expect(user(3) == user(3))
        #expect(user(3) != user(4))
        let streams = ReplaySeed.Stream.allCases.map { ReplaySeed.derive(population: Self.seed, user: 3, stream: $0) }
        #expect(Set(streams).count == streams.count)
    }

    @Test("空假设的形状：前 7 夜必戴、缺失率合理、周末夜 2/7、女性才有黄体期、无记录的女性没有锚点")
    func nullShape() {
        var femaleTracked = 0
        var femaleUntracked = 0
        for index in 0..<12 {
            let u = user(index)
            #expect(u.nights.prefix(LifePlanner.forcedWornNights).allSatisfy { $0.isRecorded })
            let recorded = Double(u.nights.filter(\.isRecorded).count) / Double(u.nights.count)
            #expect(recorded > 0.6 && recorded < 0.995)
            let weekend = Double(u.nights.filter { $0.nightWeekday == 4 || $0.nightWeekday == 5 }.count) / Double(u.nights.count)
            #expect(abs(weekend - 2.0 / 7.0) < 0.01)
            switch u.traits.cohort {
            case .male:
                #expect(u.nights.allSatisfy { $0.lutealWeight == 0 })
                #expect(u.anchor == nil && u.profile.menstrualCycleLengthDays == nil)
            case .femaleTracked:
                femaleTracked += 1
                // 阶段 7 人群：激素避孕没有黄体生理（撤退性出血照样登记，锚点照有）。
                #expect(u.nights.contains { $0.lutealWeight == 1 } == (u.traits.reproductive?.hasCyclePhysiology ?? true))
                #expect(u.anchor != nil && u.profile.menstrualCycleLengthDays != nil)
            case .femaleUntracked:
                femaleUntracked += 1
                #expect(u.nights.contains { $0.lutealWeight == 1 } == (u.traits.reproductive?.hasCyclePhysiology ?? true))
                #expect(u.anchor == nil && u.profile.menstrualCycleLengthDays == nil)
            }
            #expect(u.profile.ageYears == u.profile.ageYears.rounded())
        }
        #expect(femaleTracked + femaleUntracked > 0)
    }

    /// 空假设不许有系统性的长期变化：季节是周期的、慢波动是平稳 OU、生活扰动按固定概率出现。任何混进来的单调趋势
    /// 都会在长期层与行为层变成「误报」，抬高误报率、冤枉方法。容差远小于各层的实际意义阈
    ///（睡眠 RHR MCID 2 bpm / 8 周 ≈ 13 bpm / 年；VO2 max 1.0 / 8 周；步数 1,000 步 / 8 周 ≈ 10% / 8 周）。
    @Test("空假设没有长期趋势：12 人 × 1,000 夜，RHR、VO2 max、ln 步数对夜序的斜率平均接近 0")
    func nullHasNoSecularTrend() {
        var rhr: [Double] = []
        var vo2: [Double] = []
        var steps: [Double] = []
        for index in 0..<12 {
            let u = user(index, days: 1_000)
            let observations = Array(PhysiologyModel.observe(user: u, effects: []).enumerated())
            rhr.append(Self.slopePerYear(observations.map { (Double($0.offset), $0.element.restingHeartRate) }))
            vo2.append(Self.slopePerYear(observations.compactMap { item in item.element.vo2Max.map { (Double(item.offset), $0) } }))
            steps.append(Self.slopePerYear(observations.compactMap { item in item.element.steps.map { (Double(item.offset), log($0)) } }))
        }
        func mean(_ values: [Double]) -> Double { values.reduce(0, +) / Double(values.count) }
        // 种子 20260923 的实测：RHR 0.05、VO2 0.03、ln 步数 −0.001（单人 RHR −0.19…0.44，季节相位与 AR 噪声所致）。
        #expect(abs(mean(rhr)) < 0.3)     // bpm / 年
        #expect(abs(mean(vo2)) < 0.3)     // mL/kg/min / 年
        #expect(abs(mean(steps)) < 0.03)  // ln 步数 / 年（约 3%）
    }

    /// 最小二乘斜率，折成每年。
    private static func slopePerYear(_ points: [(Double, Double)]) -> Double {
        let n = Double(points.count)
        let meanX = points.reduce(0) { $0 + $1.0 } / n
        let meanY = points.reduce(0) { $0 + $1.1 } / n
        let sxy = points.reduce(0) { $0 + ($1.0 - meanX) * ($1.1 - meanY) }
        let sxx = points.reduce(0) { $0 + ($1.0 - meanX) * ($1.0 - meanX) }
        return sxy / sxx * 365.25
    }

    @Test("生产路径建行：没戴的夜变成占位行、周五六夜打 WEEKEND、有经期记录的女性才打 LUTEAL")
    func productionRows() throws {
        for index in 0..<6 {
            let u = user(index)
            let records = RecordAssembler.assemble(user: u, observations: PhysiologyModel.observe(user: u, effects: []))
            let rows = UserReplay.rows(records: records, anchor: u.anchor)
            let nights = UserReplay.nights(rows: rows, records: records)
            #expect(records.cycles.count == u.nights.filter(\.isRecorded).count)
            let placeholders = rows.filter { $0.cycleID.rawValue.hasPrefix(FeatureRowBuilder.missingCycleIDPrefix) }
            #expect(rows.count == records.cycles.count + placeholders.count)
            #expect(zip(nights, nights.dropFirst()).allSatisfy { $0 <= $1 })
            for (row, night) in zip(rows, nights) where records.nightByCycle[row.cycleID] != nil {
                let weekday = u.nights[night].nightWeekday
                #expect(row.labels.contains(.weekend) == (weekday == 4 || weekday == 5))
                #expect(row.labels.contains(.luteal) ? u.traits.cohort == .femaleTracked : true)
            }
            // 前 4 个记录到的夜是 WHOOP 校准期（其中偶有未打分的夜，所以是 ≤）。
            let calibrating = rows.filter(\.isCalibrating).count
            #expect(calibrating > 0 && calibrating <= RecordAssembler.calibratingNights)
        }
    }

    @Test("急性注入：簇外观测与空跑逐夜相同，簇内 RHR 抬高、呼吸率与皮温同向")
    func acuteInjectionIsLocal() throws {
        let u = user(1, days: 700)
        let effects = EffectSchedule.acute(for: u)
        #expect(!effects.isEmpty)
        let null = PhysiologyModel.observe(user: u, effects: [])
        let injected = PhysiologyModel.observe(user: u, effects: effects)
        let touched = effects.compactMap(\.forcedWornNights).reduce(into: Set<Int>()) { $0.formUnion($1) }
        for night in u.nights.indices where !touched.contains(night) {
            #expect(null[night] == injected[night])
        }
        for effect in effects {
            guard case .acute(let cluster) = effect else { continue }
            let peak = (cluster.startNight...cluster.lastNight).max { cluster.shape(atNight: $0) < cluster.shape(atNight: $1) }
            let night = try #require(peak)
            #expect(injected[night].restingHeartRate - null[night].restingHeartRate >= cluster.peakRHR * 0.6 - 1)
            #expect(injected[night].respiratoryRate > null[night].respiratoryRate)
            #expect(injected[night].hrvRMSSD < null[night].hrvRMSSD)
            #expect((cluster.startNight - 3...cluster.lastNight + 3).allSatisfy { injected[$0].isRecorded })
        }
    }

    @Test("慢变化注入：开始前逐夜相同；VO2 与步数按爬坡下降、8 周后保持")
    func slowInjectionRamps() {
        let u = user(2, days: 800)
        let effects = EffectSchedule.slow(for: u, magnitude: .large)
        let null = PhysiologyModel.observe(user: u, effects: [])
        let injected = PhysiologyModel.observe(user: u, effects: effects)
        let first = effects.map(\.startNight).min() ?? 0
        #expect(Array(null[..<first]) == Array(injected[..<first]))
        for effect in effects {
            guard case .slow(let change) = effect else { continue }
            let late = change.startNight + EffectSchedule.slowRampDays + 10
            #expect(change.amount(atNight: late) == change.total)
            #expect(change.amount(atNight: change.startNight - 1) == 0)
            switch change.kind {
            case .vo2MaxDecline:
                if let a = null[late].vo2Max, let b = injected[late].vo2Max {
                    #expect(abs((b - a) - change.total) < 1e-9)
                }
            case .stepsDecline:
                if let a = null[late].steps, let b = injected[late].steps, b > 200 {
                    #expect(abs((b - a) - change.total) < 1e-6)
                }
            case .sleepIrregularity:
                #expect(null[late].onset != injected[late].onset || u.nights[late].noise.irregularity == 0)
            case .restingHeartRateRise, .hrvDecline, .hrvFastDecline, .hrvRise:
                Issue.record("慢变化场景不注入 RHR 上升与 HRV 变化（它们单独成场景）")
            }
        }
    }

    @Test("缓慢 RHR 上升注入（R4-5-1）：一次、第 236–264 夜开始；开始前逐夜相同；RHR 按 +0.1 bpm/日爬坡、8 周后 +5.6 保持（不取整时逐夜精确，取整后差 < 1），其余通道一夜不动")
    func restingHeartRateRiseRamps() throws {
        let u = user(2, days: 800)
        let effects = EffectSchedule.restingHeartRateRise(for: u)
        #expect(effects.count == 1)
        guard case .slow(let change) = try #require(effects.first) else {
            Issue.record("应是慢变化")
            return
        }
        #expect(change.kind == .restingHeartRateRise)
        #expect((236...264).contains(change.startNight))
        #expect(change.rampDays == 56 && abs(change.total - 5.6) < 1e-12)
        #expect(EffectSchedule.effects(for: .restingHeartRateRise, user: u) == effects)
        let null = PhysiologyModel.observe(user: u, effects: [])
        let injected = PhysiologyModel.observe(user: u, effects: effects)
        let nullExact = PhysiologyModel.observe(user: u, effects: [], data: .unroundedRHR)
        let injectedExact = PhysiologyModel.observe(user: u, effects: effects, data: .unroundedRHR)
        #expect(Array(null[..<change.startNight]) == Array(injected[..<change.startNight]))
        for night in change.startNight..<(change.startNight + 120) {
            let expected = change.amount(atNight: night)
            let exact = injectedExact[night].restingHeartRate - nullExact[night].restingHeartRate
            #expect(abs(exact - expected) < 1e-9, "第 \(night) 夜")
            // 生产口径两边各自取整：差与注入量相差不到 1 bpm。
            #expect(abs((injected[night].restingHeartRate - null[night].restingHeartRate) - expected) < 1, "第 \(night) 夜")
            #expect(injected[night].respiratoryRate == null[night].respiratoryRate)
            #expect(injected[night].skinTemp == null[night].skinTemp)
            #expect(injected[night].hrvRMSSD == null[night].hrvRMSSD)
            #expect(injected[night].isRecorded == null[night].isRecorded)
        }
        #expect(abs(change.amount(atNight: change.startNight) - 0.1) < 1e-12)
        #expect(change.amount(atNight: change.startNight + 55) == change.total)
        // 回放太短放不下（开始 + 112 夜检出窗）就不注入。
        #expect(EffectSchedule.restingHeartRateRise(for: user(2, days: 300)).isEmpty)
    }

    @Test("缓慢 HRV 下降注入（实地核对 1 的追加验证 (b)）：一次、第 236–264 夜开始；开始前逐夜相同；ln rMSSD 按 −0.12 / 56 每夜爬坡、8 周后 −0.12 保持，其余通道一夜不动")
    func hrvDeclineRamps() throws {
        let u = user(2, days: 800)
        let effects = EffectSchedule.hrvDecline(for: u)
        #expect(effects.count == 1)
        guard case .slow(let change) = try #require(effects.first) else {
            Issue.record("应是慢变化")
            return
        }
        #expect(change.kind == .hrvDecline)
        #expect((236...264).contains(change.startNight))
        #expect(change.rampDays == 56 && change.total == -0.12)
        #expect(EffectSchedule.effects(for: .hrvDecline, user: u) == effects)
        let null = PhysiologyModel.observe(user: u, effects: [])
        let injected = PhysiologyModel.observe(user: u, effects: effects)
        #expect(Array(null[..<change.startNight]) == Array(injected[..<change.startNight]))
        for night in change.startNight..<(change.startNight + 120) {
            let expected = change.amount(atNight: night)
            #expect(abs(log(injected[night].hrvRMSSD) - log(null[night].hrvRMSSD) - expected) < 1e-9, "第 \(night) 夜")
            #expect(injected[night].restingHeartRate == null[night].restingHeartRate)
            #expect(injected[night].respiratoryRate == null[night].respiratoryRate)
            #expect(injected[night].skinTemp == null[night].skinTemp)
            #expect(injected[night].isRecorded == null[night].isRecorded)
        }
        #expect(change.amount(atNight: change.startNight + 55) == change.total)
        #expect(EffectSchedule.hrvDecline(for: user(2, days: 300)).isEmpty)
    }

    @Test("HRV 较快下降与回升注入（裁定 R-F2 的验证）：与缓慢下降同一开始夜，−0.24 / +0.12 在 8 周里爬坡后保持；回升让 ln rMSSD 变大；其余通道一夜不动",
          arguments: [ReplayScenario.hrvFastDecline, .hrvRise])
    func hrvFastDeclineAndRiseRamp(scenario: ReplayScenario) throws {
        let u = user(2, days: 800)
        let effects = EffectSchedule.effects(for: scenario, user: u)
        #expect(effects.count == 1)
        guard case .slow(let change) = try #require(effects.first),
              case .slow(let slow) = try #require(EffectSchedule.hrvDecline(for: u).first) else {
            Issue.record("应是慢变化")
            return
        }
        #expect(change.startNight == slow.startNight && change.rampDays == 56)
        switch scenario.effects {
        case .hrvFastDecline:
            #expect(change.kind == .hrvFastDecline && change.total == -0.24)
        case .hrvRise:
            #expect(change.kind == .hrvRise && change.total == 0.12)
        default:
            Issue.record("意外的场景")
        }
        let null = PhysiologyModel.observe(user: u, effects: [])
        let injected = PhysiologyModel.observe(user: u, effects: effects)
        #expect(Array(null[..<change.startNight]) == Array(injected[..<change.startNight]))
        for night in change.startNight..<(change.startNight + 120) {
            let expected = change.amount(atNight: night)
            #expect(abs(log(injected[night].hrvRMSSD) - log(null[night].hrvRMSSD) - expected) < 1e-9, "第 \(night) 夜")
            #expect(injected[night].restingHeartRate == null[night].restingHeartRate)
            #expect(injected[night].respiratoryRate == null[night].respiratoryRate)
        }
        #expect(EffectSchedule.effects(for: scenario, user: user(2, days: 300)).isEmpty)
    }

    @Test("数据口径：只有噪声时饮酒不改 RHR、没有缺失；RHR 不取整时保留小数；Apple 窗生产口径只含起床那一天（≤ 18 h），旧口径跨多天累加")
    func dataVariants() {
        let u = user(0)
        let production = PhysiologyModel.observe(user: u, effects: [])
        let noiseOnly = PhysiologyModel.observe(user: u, effects: [], data: .noiseOnly)
        let unrounded = PhysiologyModel.observe(user: u, effects: [], data: .unroundedRHR)
        #expect(noiseOnly.allSatisfy { $0.isRecorded && !$0.isRecoveryUnscored && $0.spo2 != nil && $0.skinTemp != nil })
        #expect(production.allSatisfy { $0.restingHeartRate == $0.restingHeartRate.rounded() })
        #expect(unrounded.contains { $0.restingHeartRate != $0.restingHeartRate.rounded() })
        let p = u.traits.physiology
        for (night, observation) in noiseOnly.enumerated() {
            let expected = (p.rhrMean + p.rhrSD * u.nights[night].noise.rhr).rounded()
            #expect(observation.restingHeartRate == expected)
        }
        // 生产口径（2026-09-24 起，与 `DayBoundary.daytimeWindow` 同一规则）：窗 ≤ 18 h，步数只是起床那一天的；
        // 旧口径：行值把延长周期跨过的白天累加进来（窗口字段仍是截短窗，建行才不会把累加值当旧记录丢掉）。
        let current = RecordAssembler.assemble(user: u, observations: production)
        let legacy = RecordAssembler.assemble(user: u, observations: production, data: .legacyAppleWindows)
        let cycleOfNight = Dictionary(uniqueKeysWithValues: current.nightByCycle.map { ($0.value, $0.key) })
        let recordedNights = current.nightByCycle.values.sorted()
        var sawMultiDayWindow = false
        for (index, night) in recordedNights.enumerated() {
            let next = index + 1 < recordedNights.count ? recordedNights[index + 1] : night + 1
            let covered = (night..<next).compactMap { production[$0].steps }
            guard let cycleID = cycleOfNight[night], let daily = current.appleDailies[cycleID],
                  let old = legacy.appleDailies[cycleID] else { continue }
            #expect(daily.coversSingleWakingDay)
            #expect(daily.windowEnd.timeIntervalSince(daily.windowStart) <= DayBoundary.maximumDaytimeLength)
            #expect(daily.steps == production[night].steps)
            if !covered.isEmpty, let total = old.steps {
                #expect(abs(total - covered.reduce(0, +)) < 1e-6)
            }
            #expect(old.coversSingleWakingDay)
            if next - night > 1, covered.count > 1 {
                sawMultiDayWindow = true
            }
        }
        #expect(sawMultiDayWindow)
        // 旧口径的累加值原样进行（与第 8 节那次回放同一行值）：生产建行不会把它当旧记录按缺失处理。
        let legacyRows = UserReplay.rows(records: legacy, anchor: u.anchor)
        let legacyDailies = legacy.appleDailies
        for row in legacyRows {
            guard let daily = legacyDailies[row.cycleID] else { continue }
            #expect(row.steps == daily.steps)
            #expect(row.standHours == daily.standHours)
        }
    }
}
