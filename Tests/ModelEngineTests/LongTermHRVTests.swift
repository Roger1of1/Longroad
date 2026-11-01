import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import ModelEngine

/// 裁定 R-F2（2026-09-24，ModelEngine 2.11.0）：长期层加 ln rMSSD。日常 DLM 不动，长期层从专用趋势滤波器（`LongTermTrendFilter`）的
/// 斜率后验推 8 周累计变化；方向「升高为好转」、MCID 0.075、样本门槛同睡眠 RHR。这里钉住：检出与方向、标签剔除、硬件更换、
/// 规格 12 兜底、快照与「增量 = 全量」，以及「日常输出与 2.10.0 逐位相同」。
@Suite("长期层 ln rMSSD（R-F2）")
struct LongTermHRVTests {

    /// 35 岁男性、非训练者、无月经记录（与 `EngineVersionFingerprintTests` 同一档案）。
    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_918
    /// 测试用校准预算：只影响确认层阈值（下面的判定都不看确认层）。
    private let simulations = 500

    private func replay(
        _ rows: [FeatureRow], profile: UserProfile? = nil, tuning: AcuteTuning = .production
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        EngineRunner.replay(
            rows: rows, profile: profile ?? self.profile, seed: seed, calibrationSimulations: simulations, tuning: tuning
        )
    }

    private func hrvFindings(_ outputs: [DailyEngineOutput]) -> [LongTermFinding] {
        outputs.flatMap(\.longTermFindings).filter { $0.key == .lnRMSSD }
    }

    // MARK: - 夹具

    /// 夹具的 ln rMSSD 残差（相对 4.0）放大 `factor` 倍：夹具 SD ≈ 0.055，×2.7 ≈ 0.15（规格 5.6 的观测噪声初值、WHOOP 夜间量级）。
    static func scalingLnRMSSDNoise(_ rows: [FeatureRow], by factor: Double) -> [FeatureRow] {
        let mean = SyntheticRows.Channels.lnRMSSD.mean
        return rows.map { row in
            var mutable = MutableRow(row)
            mutable.lnRMSSD = mutable.lnRMSSD.map { mean + ($0 - mean) * factor }
            return mutable.row
        }
    }

    /// 第 r 行起 ln rMSSD 线性爬坡 `rampDays` 天到 `total`，之后保持（与回放实验室 `SlowChange` 同形）。
    static func rampingLnRMSSD(_ rows: [FeatureRow], from r: Int, total: Double, rampDays: Int = 56) -> [FeatureRow] {
        rows.enumerated().map { index, row in
            guard index >= r else { return row }
            var mutable = MutableRow(row)
            let progress = min(Double(index - r + 1) / Double(rampDays), 1)
            mutable.lnRMSSD = mutable.lnRMSSD.map { $0 + total * progress }
            return mutable.row
        }
    }

    /// 长期层启用后的两条 300 天序列（指纹用）：平静；第 200 行起 ln rMSSD −0.2、睡眠 RHR +4 bpm 同时 8 周爬坡后保持。
    /// 两条序列的构造与 2.10.0 源码上算指纹时逐字相同（见 `everythingButHRVLongTermMatchesTwoPointTen`）。
    static func fingerprintSequences() -> [[FeatureRow]] {
        let calm = makeSyntheticRows(days: 300, seed: 7)
        let drifting = makeSyntheticRows(days: 300, seed: 11).enumerated().map { index, row -> FeatureRow in
            guard index >= 200 else { return row }
            var mutable = MutableRow(row)
            let progress = min(Double(index - 199) / 56, 1)
            mutable.lnRMSSD = mutable.lnRMSSD.map { $0 - 0.2 * progress }
            mutable.sleepRHR = mutable.sleepRHR.map { $0 + 4 * progress }
            return mutable.row
        }
        return [calm, drifting]
    }

    // MARK: - 常量与布局

    @Test("R-F2 常量：ln rMSSD 升高为好转、MCID 0.075（< 单次 MDC95 0.23，> WHOOP 一致性界 ln 1.059）、样本门槛同睡眠 RHR；长期层键 ln rMSSD 在末尾")
    func constants() throws {
        typealias P = EngineParameters.LongTerm
        #expect(P.higherIsBetter(for: .lnRMSSD) == true)
        let mcid = try #require(P.mcid[.lnRMSSD])
        #expect(mcid == 0.075)
        #expect(mcid == 0.5 * EngineParameters.FeatureModel.observationNoiseSD(for: .lnRMSSD), "SWC = 0.5 × 典型日间 SD（规格 5.6 噪声初值）")
        #expect(mcid > log(1.059), "高于 WHOOP 对 ECG 的 ±5.9%")
        let mdcSingle = try #require(P.mdc95Single[.lnRMSSD])
        #expect(mcid < mdcSingle)
        // n_week 最多 7（56 天天天有观测）：MDC95_week 的下限仍高于 MCID——实际幅度门由 MDC 决定。
        #expect(mdcSingle / 7.0.squareRoot() > mcid)
        #expect(LongTermChangeTest.effectiveWeeklySampleCount(key: .lnRMSSD, sampleCount56Days: 31) == nil)
        #expect(LongTermChangeTest.effectiveWeeklySampleCount(key: .lnRMSSD, sampleCount56Days: 32) == 4)
        #expect(EngineParameters.Runner.longTermKeys == [.vo2Max, .walkingSpeed, .sleepRHR, .lnRMSSD, .walkingHeartRate, .heartRateRecovery])
        #expect(P.trendFilterKeys == [.lnRMSSD])
    }

    @Test("专用滤波器布局：男性 trend + regression(3) = 5 维，女性有经期记录 + fourier = 9 维；先验水平与 β 与日常滤波器相同，斜率 N(0, (SD/56)²)")
    func trendFilterLayout() throws {
        let male = FeatureModelSpecs.longTermTrendSpec(for: .lnRMSSD, profile: profile)
        #expect(male.stateDimension == 5)
        guard case .trend(let discount)? = male.blocks.first else {
            Issue.record("首块应为趋势")
            return
        }
        #expect(discount == EngineParameters.FeatureModel.trendDiscount)
        let daily = FeatureModelSpecs.prior(for: .lnRMSSD, profile: profile, warmup: [])
        let trend = FeatureModelSpecs.longTermTrendPrior(for: .lnRMSSD, profile: profile)
        #expect(trend.mean[0] == daily.mean[0])
        #expect(trend.mean[1] == 0)
        #expect(Array(trend.mean[2...]) == Array(daily.mean[1...]))
        let levelVariance = daily.covariance[0]
        let slopeSD = levelVariance.squareRoot() / EngineParameters.FeatureModel.slopeHorizonDays
        #expect(abs(trend.covariance[1 * 5 + 1] - slopeSD * slopeSD) <= 1e-15)
        #expect(trend.scale == daily.scale)

        let female = UserProfile(sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: 28)
        #expect(FeatureModelSpecs.longTermTrendSpec(for: .lnRMSSD, profile: female).stateDimension == 9)
        let snapshot = EngineSnapshot.initial(profile: female, seed: seed, calibrationSimulations: simulations)
        #expect(snapshot.longTermTrends[.lnRMSSD]?.filter.dlm.mean.count == 9)
        #expect(Set(snapshot.longTermTrends.keys) == [.lnRMSSD])
        // 首块本来就是趋势的键：原样返回日常布局。
        #expect(FeatureModelSpecs.longTermTrendSpec(for: .sleepRHR, profile: profile) == FeatureModelSpecs.spec(for: .sleepRHR, profile: profile))
    }

    // MARK: - 检出与方向

    @Test("8 周下降 −0.2（真实量级噪声 SD ≈ 0.15）：长期层报 ln rMSSD「恶化」（isImprovement false），Δ̂ < −MCID；平静序列不报")
    func declineIsReportedAsWorsening() throws {
        let base = Self.scalingLnRMSSDNoise(makeSyntheticRows(days: 330, seed: 7), by: 2.7)
        let calm = hrvFindings(replay(base).outputs)
        #expect(calm.isEmpty, "平静序列报了 \(calm)")

        let declining = hrvFindings(replay(Self.rampingLnRMSSD(base, from: 214, total: -0.2)).outputs)
        let first = try #require(declining.first)
        #expect(declining.allSatisfy { !$0.isImprovement })
        #expect(first.cumulativeChange < -EngineParameters.LongTerm.mcid[.lnRMSSD, default: 0])
        #expect(first.credibleInterval.upperBound < 0)
        #expect(first.exceedsMDC && first.exceedsMCID)
        #expect(first.evaluatedAtDay > 214 && first.evaluatedAtDay <= 214 + 112)
    }

    @Test("8 周上升 +0.2：报「好转」（isImprovement true）——方向语义是升高为好")
    func riseIsReportedAsImprovement() throws {
        let base = Self.scalingLnRMSSDNoise(makeSyntheticRows(days: 330, seed: 7), by: 2.7)
        let rising = hrvFindings(replay(Self.rampingLnRMSSD(base, from: 214, total: 0.2)).outputs)
        let first = try #require(rising.first)
        #expect(rising.allSatisfy { $0.isImprovement })
        #expect(first.cumulativeChange > 0 && first.credibleInterval.lowerBound > 0)
    }

    @Test("幅度门：夹具噪声下 −0.06 的 8 周下降（< MDC95_week，也 < MCID）不报；−0.2 报——可信区间再窄，幅度不过门就不报")
    func smallDeclineBelowGatesIsNotReported() {
        // 夹具噪声 SD ≈ 0.055：可信区间窄，−0.06 的斜率本身可以显著，挡住它的是幅度门。
        let base = makeSyntheticRows(days: 330, seed: 7)
        #expect(hrvFindings(replay(Self.rampingLnRMSSD(base, from: 214, total: -0.06)).outputs).isEmpty)
        #expect(!hrvFindings(replay(Self.rampingLnRMSSD(base, from: 214, total: -0.2)).outputs).isEmpty)
    }

    @Test("长期层节拍：第 182 天首次评估，每 28 天一次；ln rMSSD 发现只出现在评估日")
    func findingsOnlyOnEvaluationDays() {
        let rows = Self.rampingLnRMSSD(makeSyntheticRows(days: 330, seed: 7), from: 190, total: -0.25)
        let outputs = replay(rows).outputs
        let days = outputs.filter { $0.longTermFindings.contains { $0.key == .lnRMSSD } }.map(\.dayIndex)
        #expect(!days.isEmpty)
        #expect(days.allSatisfy { $0 >= 182 && ($0 - 182) % 28 == 0 }, "\(days)")
    }

    // MARK: - 标签剔除（规格 5.2 / 7.2）

    /// 第 214 行起每 3 夜里有 2 夜 ln rMSSD 按 8 周爬坡压低到 −0.3（之后保持）并带 `label`；第 3 夜不动、不带标签。
    /// 不带标签时，滤波器看到的是平均约 −0.2 的 8 周下降；带标签时它只看到不动的那 1/3 夜（TRAVEL 夜观测在、不入滤波；
    /// EXOGENOUS / TRANSIENT_IMMUNE 夜观测视为缺失，56 天里只剩约 19 夜，样本门槛也不过）。
    private func labelledDecline(_ rows: [FeatureRow], label: ContextLabel?) -> [FeatureRow] {
        rows.enumerated().map { index, row in
            guard index >= 214, (index - 214) % 3 != 2 else { return row }
            var mutable = MutableRow(row)
            let progress = min(Double(index - 213) / 56, 1)
            mutable.lnRMSSD = mutable.lnRMSSD.map { $0 - 0.3 * progress }
            if let label { mutable.labels.insert(label) }
            return mutable.row
        }
    }

    @Test("标签剔除：压低的夜带 TRAVEL（不入滤波）或 EXOGENOUS / TRANSIENT_IMMUNE（观测视为缺失）时长期层不报；同样的夜不带标签时报恶化",
          arguments: [ContextLabel.travel, .exogenous, .transientImmune])
    func labelledNightsAreExcluded(label: ContextLabel) {
        let base = makeSyntheticRows(days: 330, seed: 7)
        let unlabelled = hrvFindings(replay(labelledDecline(base, label: nil)).outputs)
        #expect(unlabelled.contains { !$0.isImprovement }, "对照：不带标签的压低夜是一段下降")
        let labelled = hrvFindings(replay(labelledDecline(base, label: label)).outputs)
        #expect(labelled.isEmpty, "\(label.rawValue) 夜进了长期层：\(labelled)")
    }

    // MARK: - 硬件更换（规格 5.7，R4-4-1）

    @Test("设备阶跃 ±0.15 ln（真实量级噪声）登记为硬件更换：更换后 120 天长期层不报 ln rMSSD；不登记时报")
    func deviceStepIsNotALongTermChange() {
        let c = 200
        let base = Self.scalingLnRMSSDNoise(makeSyntheticRows(days: c + 121, seed: 7), by: 2.7)
        var unmarkedSteps: [Double] = []
        for step in [0.15, -0.15] {
            func shifted(marked: Bool) -> [FeatureRow] {
                base.enumerated().map { index, row -> FeatureRow in
                    guard index >= c else { return row }
                    var mutable = MutableRow(row)
                    mutable.lnRMSSD = mutable.lnRMSSD.map { $0 + step }
                    mutable.hardwareChanged = marked && index == c
                    return mutable.row
                }
            }
            let marked = replay(shifted(marked: true))
            #expect(marked.snapshot.hardwareChangeDays == [c])
            #expect(hrvFindings(marked.outputs).isEmpty, "阶跃 \(step)：\(hrvFindings(marked.outputs))")
            // 对照：不登记时水平不放大，阶跃有一部分进了斜率。
            let unmarked = hrvFindings(replay(shifted(marked: false)).outputs)
            if unmarked.contains(where: { ($0.cumulativeChange > 0) == (step > 0) }) {
                unmarkedSteps.append(step)
            }
        }
        #expect(!unmarkedSteps.isEmpty, "对照：至少一个方向的阶跃在不登记时被报成 8 周变化（否则本测试没有牙齿）")
    }

    // MARK: - 日常输出不动（指纹）

    /// 2.11.0 只加了长期层读的专用滤波器：主滤波器、急性、确认、SWC 带、行为层的逐日输出与快照、以及另三个特征的长期发现，
    /// 都与 2.10.0 逐位相同。两个常量是 2.10.0 源码（main 6e12f17）在同一夹具上用 `EngineFingerprint.of` 算出的（跑两次相同后钉住）；
    /// 2.11.0 上用同一份指纹、只去掉 ln rMSSD 的长期发现。前提另断言：两条序列长期层都评估过，第二条确实报了 ln rMSSD 与睡眠 RHR 的发现。
    @Test("2.11.0 除 ln rMSSD 的长期发现外与 2.10.0 逐位相同：两条 300 天序列（长期层已启用）去掉 ln rMSSD 长期发现的指纹等于 2.10.0 源码的值")
    func everythingButHRVLongTermMatchesTwoPointTen() throws {
        // 2.14.0（A3 采纳，裁定 R-P7-C13）只改急性层的设置；这条历史对照（与更早版本逐位相同）在 A3 之前的急性层上核，
        // `AcuteTuning.legacy` 在当前源码上与上一版逐位相同由 `AcuteTuningParityTests` 钉住。
        var hashes: [UInt64] = []
        let sequences = Self.fingerprintSequences()
        for (index, rows) in sequences.enumerated() {
            let result = replay(rows, tuning: .legacy)
            #expect(result.snapshot.lastLongTermEvalDay == 294)
            if index == 1 {
                let keys = Set(result.outputs.flatMap(\.longTermFindings).map(\.key))
                #expect(keys.isSuperset(of: [.lnRMSSD, .sleepRHR]), "\(keys)")
            }
            hashes.append(try EngineFingerprint.withoutLongTermFindings(for: [.lnRMSSD], result))
        }
        #expect(hashes == Self.twoPointTenFingerprints)
    }

    /// `everythingButHRVLongTermMatchesTwoPointTen` 的常量：2.10.0 源码上 `EngineFingerprint.of` 的值。
    /// TS-4 (1 November 2026): the macOS values stay the authority; the glibc values beside them (`PlatformFingerprint`) were
    /// computed on Linux from the ModelEngine 2.19.0 source and only guard the Linux check.
    static let twoPointTenFingerprints: [UInt64] = PlatformFingerprint.expected(
        macOS: [9_320_766_679_158_551_457, 7_072_665_650_724_810_198],
        linux: [3_427_474_555_655_115_113, 10_069_744_464_031_654_730]
    )

    /// 专用滤波器与 ln rMSSD 长期发现本身的指纹（2.11.0 源码上跑两次相同后钉住）：以后改动专用滤波器的数值路径会在这里翻红。
    @Test("专用滤波器的指纹：两条 300 天序列的 `longTermTrends` 快照与 ln rMSSD 长期发现")
    func trendFilterFingerprint() throws {
        var hashes: [UInt64] = []
        for rows in Self.fingerprintSequences() {
            hashes.append(try EngineFingerprint.longTermTrend(replay(rows)))
        }
        // TS-4: macOS values (the authority) and the glibc values computed on Linux from the 2.19.0 source (`PlatformFingerprint`);
        // the calm sequence's trend fingerprint has the same bits on both platforms.
        let macOS: [UInt64] = [4_278_486_736_836_630_164, 1_972_153_997_936_321_121]
        let linux: [UInt64] = [4_278_486_736_836_630_164, 13_940_241_318_116_716_682]
        #expect(hashes == PlatformFingerprint.expected(macOS: macOS, linux: linux))
    }

    // MARK: - 快照、增量 = 全量

    @Test("增量 = 全量（含专用滤波器）：重放到第 300 天 == 重放到第 280 天再 advance 20 次；快照 JSON 往返 ==，往返后继续推进结果不变")
    func incrementalEqualsReplay() throws {
        let rows = Self.fingerprintSequences()[1]
        let full = replay(rows)
        var partial = replay(Array(rows[0..<280])).snapshot
        var tail: [DailyEngineOutput] = []
        for t in 280..<300 {
            tail.append(EngineRunner.advance(&partial, rows: rows, at: t))
        }
        #expect(partial == full.snapshot)
        #expect(tail == Array(full.outputs[280..<300]))

        let data = try JSONEncoder().encode(partial)
        let decoded = try JSONDecoder().decode(EngineSnapshot.self, from: data)
        #expect(decoded == partial)
        var fromHalf = replay(Array(rows[0..<250])).snapshot
        let roundTripped = try JSONDecoder().decode(EngineSnapshot.self, from: JSONEncoder().encode(fromHalf))
        var continued = roundTripped
        for t in 250..<300 {
            _ = EngineRunner.advance(&fromHalf, rows: rows, at: t)
            _ = EngineRunner.advance(&continued, rows: rows, at: t)
        }
        #expect(continued == fromHalf)
    }

    @Test("2.10.0 的快照 JSON（没有 longTermTrends 键）照常解码：解出按档案建的冷启动初值，其余字段不变")
    func oldSnapshotDecodes() throws {
        let snapshot = replay(makeSyntheticRows(days: 40, seed: 7)).snapshot
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(snapshot)) as? [String: Any])
        #expect(object["longTermTrends"] != nil)
        object.removeValue(forKey: "longTermTrends")
        let legacy = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(EngineSnapshot.self, from: legacy)
        #expect(decoded.longTermTrends == LongTermTrendFilter.initial(profile: profile))
        #expect(decoded.filters == snapshot.filters && decoded.stateGuards == snapshot.stateGuards)
    }

    @Test("专用滤波器与主滤波器同计数、同 R-4-6：第 15 个打分夜两份的水平先验都换成前 14 夜均值；冷启动重置两份的打分夜计数都归零")
    func countsAndPriorReplacementMirrorMainFilter() throws {
        let rows = makeSyntheticRows(days: 20, seed: 7)
        var snapshot = EngineSnapshot.initial(profile: profile, seed: seed, calibrationSimulations: simulations)
        for t in 0..<14 {
            _ = EngineRunner.advance(&snapshot, rows: rows, at: t)
        }
        let main = try #require(snapshot.filters[.lnRMSSD])
        let trend = try #require(snapshot.longTermTrends[.lnRMSSD])
        #expect(trend.filter.scoredNightCount == main.scoredNightCount)
        #expect(trend.filter.scoredNightCount == 14)
        _ = EngineRunner.advance(&snapshot, rows: rows, at: 14)
        let mainAfter = try #require(snapshot.filters[.lnRMSSD])
        let trendAfter = try #require(snapshot.longTermTrends[.lnRMSSD])
        #expect(trendAfter.filter.scoredNightCount == 15)
        // 第 15 夜替换后两份都以前 14 夜均值为水平先验再更新一步：水平离均值都不远（夹具 SD ≈ 0.055）。
        let mean = (0..<14).compactMap { rows[$0].lnRMSSD }.reduce(0, +) / 14
        #expect(abs(mainAfter.dlm.mean[0] - mean) < 0.05)
        #expect(abs(trendAfter.filter.dlm.mean[0] - mean) < 0.05)

        snapshot.resetColdStart()
        #expect(snapshot.longTermTrends[.lnRMSSD]?.filter.scoredNightCount == 0)
    }

    // MARK: - 规格 12 兜底（专用滤波器自己的记录）

    @Test("专用滤波器状态损坏：当天记 lnRMSSD.longTermTrend.nonFinite，连续 3 天后回退或重新初始化；主滤波器的输出与状态不受牵连")
    func corruptedTrendFilterRecoversIndependently() throws {
        let rows = makeSyntheticRows(days: 60, seed: 7)
        let clean = replay(rows)
        var snapshot = replay(Array(rows[0..<40])).snapshot
        var trend = try #require(snapshot.longTermTrends[.lnRMSSD])
        trend.filter.dlm.mean[1] = .nan
        snapshot.longTermTrends[.lnRMSSD] = trend
        var outputs: [DailyEngineOutput] = []
        for t in 40..<60 {
            outputs.append(EngineRunner.advance(&snapshot, rows: rows, at: t))
        }
        let keys = outputs.map { Set($0.degradations.map(\.key)) }
        #expect(keys[0].contains("lnRMSSD.longTermTrend.nonFinite"))
        #expect(!keys[0].contains("lnRMSSD.nonFinite"))
        #expect(keys[2].contains("lnRMSSD.longTermTrend.restored") || keys[2].contains("lnRMSSD.longTermTrend.reinitialized"))
        #expect(!keys[3].contains("lnRMSSD.longTermTrend.nonFinite"), "兜底之后恢复正常")
        let recovered = try #require(snapshot.longTermTrends[.lnRMSSD])
        #expect(recovered.filter.dlm.mean.allSatisfy { $0.isFinite })
        // 主滤波器与日常输出逐日与没坏过的一样。
        #expect(snapshot.filters == clean.snapshot.filters)
        for (index, output) in outputs.enumerated() {
            #expect(output.features == clean.outputs[40 + index].features)
        }
    }

    @Test("专用滤波器重新初始化后的 56 天「校准中」：长期层不评估 ln rMSSD（其余特征照常），过期后恢复")
    func recalibratingTrendFilterIsSkipped() throws {
        let rows = Self.rampingLnRMSSD(makeSyntheticRows(days: 330, seed: 7), from: 190, total: -0.25)
        let reference = hrvFindings(replay(rows).outputs)
        let evaluationDay = try #require(reference.first?.evaluatedAtDay)
        var snapshot = replay(Array(rows[0..<evaluationDay])).snapshot
        var trend = try #require(snapshot.longTermTrends[.lnRMSSD])
        trend.stateGuard.reinitializedAtDay = evaluationDay - 1
        snapshot.longTermTrends[.lnRMSSD] = trend
        let output = EngineRunner.advance(&snapshot, rows: rows, at: evaluationDay)
        #expect(!output.longTermFindings.contains { $0.key == .lnRMSSD })
        #expect(snapshot.lastLongTermEvalDay == evaluationDay)
    }
}
