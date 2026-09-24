import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 阶段 4 Task 4（ModelEngine 2.5.0）：WHOOP 硬件更换的触发。规格 5.7 的 ×10 / 14 天、同日重置急性检测器与 SWC 带、
/// 滞后基线与 SWC 带只取更换行及之后的夜（`HardwareChangeFloor`），以及「增量 = 全量」与「没有更换行时与 2.4.0 同形」。
/// 2.6.0（控制者裁定 R4-4-1）：×10 只加在水平那一格，设备阶跃不再被报成长期变化，70 天静默期撤掉（本文件「长期层」两条）。
@Suite("硬件更换：引擎")
struct HardwareChangeEngineTests {

    /// 35 岁男性、非训练者、无月经记录（与 `EngineRunnerTests` 同一档案）。
    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_924
    /// 测试用校准预算：只影响 CUSUM 阈值的抽样误差（500 条约 ±0.03），下面的红 / 不红都离阈值很远。
    private let simulations = 500

    private func replay(_ rows: [FeatureRow]) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations)
    }

    private func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
        abs(a - b) <= tolerance
    }

    /// 第 c 行标为更换行。
    private func marking(_ rows: [FeatureRow], at c: Int) -> [FeatureRow] {
        rows.editing(c) { $0.hardwareChanged = true }
    }

    /// 第 c 行起（含）的 WHOOP 生理量加上一个设备偏差（新传感器的系统偏移）。
    private func shifting(
        _ rows: [FeatureRow], from c: Int,
        rhr: Double = 0, respiratoryRate: Double = 0, skinTemp: Double = 0, lnRMSSD: Double = 0
    ) -> [FeatureRow] {
        var copy = rows
        for index in c..<rows.count {
            copy = copy.editing(index) { row in
                row.sleepRHR = row.sleepRHR.map { $0 + rhr }
                row.respiratoryRate = row.respiratoryRate.map { $0 + respiratoryRate }
                row.skinTemp = row.skinTemp.map { $0 + skinTemp }
                row.lnRMSSD = row.lnRMSSD.map { $0 + lnRMSSD }
            }
        }
        return copy
    }

    /// 第 r 行起（含）睡眠 RHR 每天多加 `perDay`（第 r 行 +perDay，第 r + k 行 +(k + 1)·perDay）：真实的持续变化。
    private func ramping(_ rows: [FeatureRow], from r: Int, perDay: Double) -> [FeatureRow] {
        var copy = rows
        for index in r..<rows.count {
            copy = copy.editing(index) { row in
                row.sleepRHR = row.sleepRHR.map { $0 + perDay * Double(index - r + 1) }
            }
        }
        return copy
    }

    /// 睡眠 RHR 相对夹具均值的残差放大 `factor` 倍（夹具 SD ≈ 0.55 bpm；×5 ≈ 2.8 bpm，WHOOP 夜间 RHR 的实际量级）。
    private func scalingRHRNoise(_ rows: [FeatureRow], by factor: Double) -> [FeatureRow] {
        let mean = SyntheticRows.Channels.sleepRHR.mean
        var copy = rows
        for index in rows.indices {
            copy = copy.editing(index) { row in
                row.sleepRHR = row.sleepRHR.map { mean + ($0 - mean) * factor }
            }
        }
        return copy
    }

    // MARK: - 过程噪声

    @Test("更换后 14 天水平过程噪声 ×10，第 15 天回到 ×1：从逐日输出反推一步预测方差 Q，与步前状态按 k = 10 / 1 算出的逐日相等")
    func processNoiseInflatedForFourteenDays() throws {
        // 呼吸率是单水平块（无回归、观测噪声倍数 1）：d_t = e_t，standardizedInnovation = e_t / √Q，
        // Q = C/δ + (k − 1)·C(1/δ − 1) + S = C·(δ + k(1 − δ))/δ + S（R4-4-1：水平那一格加 (k − 1)·W_level；单水平块与 R-3-1 的
        // 等效折扣数学上相同，只差舍入；k = 1 时即 C/δ + S，与 FeatureFilterTests 同式）。
        // 更换当天 CUSUM 清零、之后 16 夜没有基线 z，统计量一直为 0，不冻结水平。
        let c = 60
        let rows = marking(makeSyntheticRows(days: 80, seed: 7), at: c)
        var snapshot = replay(Array(rows[0..<c])).snapshot
        let delta = EngineParameters.FeatureModel.levelDiscount
        #expect(EngineParameters.hardwareChangeProcessNoiseMultiplier == 10)   // 规格 5.7
        #expect(EngineParameters.hardwareChangeDurationDays == 14)             // 规格 5.7
        for day in c...(c + 14) {
            let before = try #require(snapshot.filters[.respiratoryRate])
            let output = EngineRunner.advance(&snapshot, rows: rows, at: day)
            let feature = try #require(output.features[.respiratoryRate])
            let e = try #require(feature.deviationFromLevel)
            let z = try #require(feature.standardizedInnovation)
            #expect(z != 0 && abs(z) < EngineParameters.FeatureModel.residualClip, "第 \(day) 天 z 未裁剪")
            let q = (e / z) * (e / z)
            let k = day < c + EngineParameters.hardwareChangeDurationDays ? EngineParameters.hardwareChangeProcessNoiseMultiplier : 1
            let expected = before.dlm.covariance[0] * (delta + k * (1 - delta)) / delta + before.dlm.scale
            // 相对容差 1e-9：(e/z)² 反推 Q 的舍入在 1e-15 量级；k 取错一档差约 27%（第 15 天）到数倍（第 1 天）。
            #expect(isApproximatelyEqual(q, expected, tolerance: 1e-9 * expected), "第 \(day) 天 k = \(k)")
            #expect(snapshot.filters[.respiratoryRate]?.hardwareChangeDaysRemaining == max(0, 13 - (day - c)), "第 \(day) 天")
        }
    }

    @Test("只作用于五个 WHOOP 生理键，行为键与 Apple 键不变：当天倒计时只在五键上置位，其余六键逐日输出与不标更换时逐位相同")
    func onlyWhoopPhysiologicalKeys() throws {
        // 期望的键集合在这里写死（不从常量推）：行为断言要能独立抓住「常量多列了一个键」。
        let whoopKeys: [FeatureKey] = [.lnRMSSD, .sleepRHR, .respiratoryRate, .skinTemp, .spo2]
        let untouched: [FeatureKey] = [.vo2Max, .walkingSpeed, .steps, .standHours, .sleepOnsetShift, .totalSleepTime]
        #expect(Set(whoopKeys).union(untouched) == Set(FeatureKey.allCases))
        #expect(EngineParameters.hardwareChangeFeatureKeys == whoopKeys)
        let c = 60
        let plainRows = makeSyntheticRows(days: 90, seed: 7)
        let markedRows = marking(plainRows, at: c)

        let throughChange = replay(Array(markedRows[0...c])).snapshot
        for key in FeatureKey.allCases {
            let expected = whoopKeys.contains(key) ? EngineParameters.hardwareChangeDurationDays - 1 : 0
            #expect(throughChange.filters[key]?.hardwareChangeDaysRemaining == expected, "\(key.rawValue)")
        }

        let marked = replay(markedRows)
        let plain = replay(plainRows)
        for day in 0..<plainRows.count {
            for key in untouched {
                #expect(marked.outputs[day].features[key] == plain.outputs[day].features[key], "第 \(day) 天 \(key.rawValue)")
            }
        }
        for key in untouched {
            #expect(marked.snapshot.filters[key] == plain.snapshot.filters[key], "\(key.rawValue)")
        }
        // 五个键在更换当天确实变了（×10 进了先验方差）。
        for key in whoopKeys {
            #expect(marked.outputs[c].features[key] != plain.outputs[c].features[key], "\(key.rawValue)")
        }
    }

    // MARK: - 重置

    @Test("更换日重置检测器：CUSUM 统计量归零、急性状态机回初值、lastRedDay 保留、SWC 回初值；记 engine.hardwareChange 与 hardwareChangeDays")
    func changeDayResetsDetectors() throws {
        let c = 70
        let plainRows = makeSyntheticRows(days: 80, seed: 7)
        var before = replay(Array(plainRows[0..<c])).snapshot
        #expect(before.swc != SWCState())          // 带已建立（第 28 夜起）
        #expect(before.calibration != nil)         // 第 56 个打分夜已校准
        // 造一份「检测器正忙」的快照：统计量与报警记忆、R1 待确认、R2 连续夜与次要通道、已过窗的簇、20 天前的红色。
        before.cusum.statistic = 2.5
        before.cusum.alarmDay = c - 1
        before.acute = AcuteRuleState(
            pendingExogenous: c - 1, candidateStreak: 2, lastSecondaryDay: c - 1, clusterStartDay: c - 10, lastRedDay: c - 20
        )

        var marked = before
        let output = EngineRunner.advance(&marked, rows: marking(plainRows, at: c), at: c)
        #expect(marked.cusum.statistic == 0)
        #expect(marked.cusum.alarmDay == nil)
        #expect(marked.cusum.threshold == before.cusum.threshold)
        #expect(marked.calibration == before.calibration)
        #expect(marked.lastCalibrationDay == before.lastCalibrationDay)
        #expect(marked.acute == AcuteRuleState(lastRedDay: c - 20))
        #expect(marked.relabels[c - 1] == nil)     // R1 待确认的前夜随状态机重置作废，没有被次夜确认
        #expect(marked.swc == SWCState())
        #expect(marked.hardwareChangeDays == [c])
        #expect(output.degradations.map(\.key).contains("engine.hardwareChange"))
        #expect(output.cusumStatistic == 0)
        #expect(output.band == .unavailable)

        // 对照：同一份快照、不标更换——统计量照常累积、R1 次夜确认改标、带照旧。
        var control = before
        let controlOutput = EngineRunner.advance(&control, rows: plainRows, at: c)
        #expect(control.cusum.statistic > 0)
        #expect(control.relabels[c - 1] == .exogenous)
        #expect(control.swc != SWCState())
        #expect(control.hardwareChangeDays == nil)
        #expect(!controlOutput.degradations.map(\.key).contains("engine.hardwareChange"))
    }

    // MARK: - 滞后基线的下界

    @Test("急性基线不含更换前的夜：更换后第 9 个合格夜 assess 为 nil、第 10 个非 nil，且中位数只来自新设备")
    func baselineStartsAtChange() throws {
        let c = 60
        let shifted = shifting(makeSyntheticRows(days: 100, seed: 7), from: c, rhr: 8)
        let rows = marking(shifted, at: c)
        // 窗 [t−21, t−7] 里更换后的夜 = t − 7 − c + 1：t ≤ c + 6 时一夜都没有，t = c + 15 时 9 夜。
        for t in c...(c + 15) {
            #expect(RobustBaseline.assess(rows: rows, at: t) == nil, "t = c + \(t - c)")
        }
        let tenth = try #require(RobustBaseline.assess(rows: rows, at: c + 16))
        #expect(tenth.validNights == 10)
        // 夹具 RHR = 52 ± 0.85（文件头），设备偏差 +8：中位数落在新设备的 60 附近，当夜 z 回到平静范围。
        #expect(abs(try #require(tenth.median[.sleepRHR]) - 60) < 1)
        #expect(abs(try #require(tenth.z[.sleepRHR])) < 2)

        // 对照：不标更换时，窗里还是旧设备的夜，阶跃被读成大幅偏离（这就是 R2 / CUSUM 会连报的原因）。
        let unmarked = try #require(RobustBaseline.assess(rows: shifted, at: c + 10))
        #expect(unmarked.validNights == 15)
        #expect(try #require(unmarked.z[.sleepRHR]) > 5)
    }

    @Test("皮温 60 日趋势同样从更换日起算：−0.3 °C 的设备偏差在更换后 90 夜内不凑出 z ≥ 2 的皮温，约 29 夜后皮温通道恢复")
    func skinTempTrendStartsAtChange() throws {
        // 趋势窗若仍含更换前的夜：趋势约 30 夜后才越过阶跃，其间窗内各夜减去的是旧趋势、当夜减去的是新趋势，
        // 负向偏差会在第 4–5 周凑出约 +2.7 的皮温 z（假的次要通道证据）。
        let c = 70
        let rows = marking(shifting(makeSyntheticRows(days: 160, seed: 7), from: c, skinTemp: -0.3), at: c)
        var firstAvailable: Int?
        for t in c..<rows.count {
            let z = RobustBaseline.assess(rows: rows, at: t)?.z[.skinTemp]
            if let z {
                firstAvailable = firstAvailable ?? t
                #expect(z < 2, "t = c + \(t - c)：皮温 z = \(z)")
            }
        }
        // 各夜的趋势要 c 之后 14 个值（第 c + 13 夜起），窗内这样的夜凑满 10 个要到 t − 7 ≥ c + 22。
        #expect(firstAvailable == c + 29)
    }

    // MARK: - SWC 带的下界

    @Test("SWC 带在更换日回初值、更换后凑满 14 个合格夜才重建（不用更换前的夜）；更换当夜不因旧设备的 10 日均值触发 Kiviniemi")
    func swcBandRebuildsFromChange() throws {
        // −0.1 ln：大于带宽下限 0.06、基线 z ≈ −1.2（不到 R1 的 −2，不会被判外源夜而改标出窗）。
        let c = 60
        let shifted = shifting(makeSyntheticRows(days: 100, seed: 7), from: c, lnRMSSD: -0.1)
        let marked = replay(marking(shifted, at: c)).outputs
        for day in c..<(c + 14) {
            #expect(marked[day].band == .unavailable, "c + \(day - c)")
        }
        #expect(marked[c + 14].band == .within)
        #expect(!marked[c].kiviniemiTrigger)

        // 对照：不标更换时带一直用旧设备的均值，7 日窗全换成新设备的夜后「低于」；更换当夜 Kiviniemi 触发。
        let unmarked = replay(shifted).outputs
        #expect(unmarked[c..<(c + 14)].allSatisfy { $0.band != .unavailable })
        #expect(unmarked[(c + 6)..<(c + 14)].allSatisfy { $0.band == .below })
        #expect(unmarked[c].kiviniemiTrigger)
    }

    // MARK: - 端到端

    @Test("合成 +8 bpm 设备偏移（呼吸率同向 +0.8 rpm，门开）：有标记时 21 天内无确认红、无急性黄，无标记时出红")
    func deviceOffsetDoesNotAlarm() {
        let c = 80
        let shifted = shifting(makeSyntheticRows(days: 120, seed: 7), from: c, rhr: 8, respiratoryRate: 0.8)
        let window = c..<(c + 21)
        let marked = replay(marking(shifted, at: c)).outputs
        #expect(marked[window].allSatisfy { !$0.cusumIsRed && !$0.acuteIsYellow })
        #expect(marked[window].allSatisfy { $0.activeLayers.acuteCUSUM })   // 确认层一直在跑，只是没有被阶跃骗到

        let unmarked = replay(shifted).outputs
        #expect(unmarked[window].contains { $0.cusumIsRed })
    }

    @Test("R4-4-1：睡眠 RHR 在更换日 +8 / +12 bpm（及 −8 / −12）的设备阶跃，更换后 0–120 天长期层不产生发现；夹具噪声与真实量级噪声都是；不靠静默期")
    func deviceStepIsNotALongTermChange() throws {
        // ×10 只加在水平那一格（R4-4-1）：水平在 14 天内吸收阶跃，趋势斜率不跟着放大。2.5.0 按 R-3-1 放大整个趋势块，±8 bpm 就让
        // 「56 日累计变化」在更换后第 10–56 天逐日成立，只能靠 70 天静默期挡住（已撤）。
        // 两种噪声：夹具本身（RHR 夜间 SD ≈ 0.55 bpm，可信区间最窄）与放大 5 倍（SD ≈ 2.8 bpm，WHOOP 实际量级）。
        // 两道检查：(1) 引擎排程上的评估日（210、238、266、294）一条睡眠 RHR 发现都没有；(2) 逐日探针——每天拿当天的滤波器状态直接做
        // 规格 7.2 的三道门（样本数取满窗 56，门槛最松），等于把 28 天评估节拍的所有相位都试一遍；同时记 |Δ̂| = |56·斜率| 的峰值。
        // 实测峰值（种子 7 / 11 / 23 一致到 ±0.1）：夹具噪声 +8 0.89、+12 1.64、−8 0.94、−12 1.66；×5 噪声 +8 1.45、+12 1.79、−8 1.67、
        // −12 2.10。唯一越过 MCID 2 bpm 的是「真实量级噪声 + −12 bpm」：峰值 2.1、逐日探针在更换后第 23–30 天里成立 0–5 天
        //（本种子第 29、30 天）——评估日恰好落在这几天才会报一次「静息心率 8 周下降」，属边际情形，记在 2.6.0 版本说明里。
        let c = 200
        let horizon = 120
        let spec = FeatureModelSpecs.spec(for: .sleepRHR, profile: profile)
        let mcid = try #require(EngineParameters.LongTerm.mcid[.sleepRHR])
        for noise in [1.0, 5.0] {
            let base = scalingRHRNoise(makeSyntheticRows(days: c + horizon + 1, seed: 7), by: noise)
            let prefix = replay(Array(base[0..<c])).snapshot
            for shift in [8.0, 12.0, -8.0, -12.0] {
                let rows = marking(shifting(base, from: c, rhr: shift), at: c)
                var snapshot = prefix
                var scheduled: [Int] = []
                var probed: [Int] = []
                var peak = 0.0
                for t in c...(c + horizon) {
                    let output = EngineRunner.advance(&snapshot, rows: rows, at: t)
                    if output.longTermFindings.contains(where: { $0.key == .sleepRHR }) {
                        scheduled.append(t - c)
                    }
                    let state = try #require(snapshot.filters[.sleepRHR])
                    peak = max(peak, abs(Double(EngineParameters.LongTerm.cumulativeWindowDays) * state.dlm.mean[1]))
                    if LongTermChangeTest.evaluate(
                        key: .sleepRHR, state: state.dlm, spec: spec, sampleCount56Days: 56, dayIndex: t
                    ) != nil {
                        probed.append(t - c)
                    }
                }
                let label = "噪声 ×\(noise) 偏差 \(shift)"
                #expect(scheduled.isEmpty, "\(label)：评估日报了长期变化（更换后第 \(scheduled) 天）")
                // 长期层确实在评估（第 27 周起每 28 天：210、238、266、294 天都在更换后 120 天内）。
                #expect(snapshot.lastLongTermEvalDay == 294, "\(label)")
                if noise > 1, shift == -12 {
                    // 边际情形（见上）：钉住它有多边际——峰值不到 MCID 的 1.25 倍、成立的日子只在第 20–35 天里。
                    #expect(peak < 1.25 * mcid, "\(label)：|Δ̂| 峰值 \(peak)")
                    #expect(probed.allSatisfy { (20...35).contains($0) }, "\(label)：逐日探针在更换后第 \(probed) 天成立")
                } else {
                    #expect(peak < mcid, "\(label)：|Δ̂| 峰值 \(peak)")
                    #expect(probed.isEmpty, "\(label)：逐日探针在更换后第 \(probed) 天成立")
                }
            }
        }
    }

    @Test("撤掉 70 天静默期后长期层照常检出真实的 8 周持续变化（真实量级噪声）：不换设备时 +0.1 bpm/日的持续上升报「升高」；更换（+8 bpm 阶跃）60 天后开始的同样上升也报，阶跃本身不报")
    func sustainedChangeIsStillDetected() {
        // 第 r 天起每天 +0.1 bpm（56 天累计 +5.6 bpm，远大于 MCID 2 与 MDC95_week ≈ 1.8）。评估日 182 + 28k。
        // 噪声取真实量级（夹具 RHR 残差放大 5 倍，SD ≈ 2.8 bpm）：夹具原噪声（SD ≈ 0.55）下，0.1 bpm/日的上升让滞后基线的
        // RHR z 一直 > k，确认层统计量持续 > 0 冻结 DLM 水平（门没开时不清零），趋势学不到这段上升——与更换无关、2.5.0 同样如此。
        let base = scalingRHRNoise(makeSyntheticRows(days: 330, seed: 7), by: 5)
        let plain = replay(ramping(base, from: 214, perDay: 0.1)).outputs
        let plainFindings = plain.flatMap(\.longTermFindings).filter { $0.key == .sleepRHR }
        #expect(!plainFindings.isEmpty)
        #expect(plainFindings.allSatisfy { $0.cumulativeChange > 0 && !$0.isImprovement && $0.evaluatedAtDay > 214 })

        // 更换在第 200 天（+8 bpm 阶跃），上升从第 260 天起——早已过了 14 天 ×10 期。
        let c = 200
        let changed = replay(marking(ramping(shifting(base, from: c, rhr: 8), from: 260, perDay: 0.1), at: c)).outputs
        let changedFindings = changed.flatMap(\.longTermFindings).filter { $0.key == .sleepRHR }
        #expect(!changedFindings.isEmpty)
        #expect(changedFindings.allSatisfy { $0.cumulativeChange > 0 && $0.evaluatedAtDay > 260 })
    }

    @Test("同一更换行在全量重放与逐日推进里逐位相同：在更换前、更换当天、更换后切开续跑，快照与逐日输出都与整段重放一致；两次更换取最近的下界")
    func incrementalEqualsFullWithChanges() {
        let base = shifting(makeSyntheticRows(days: 110, seed: 11), from: 40, rhr: 5, lnRMSSD: -0.2)
        let rows = marking(marking(shifting(base, from: 75, rhr: -3, skinTemp: 0.2), at: 40), at: 75)
        let full = replay(rows)
        #expect(full.snapshot.hardwareChangeDays == [40, 75])
        #expect(full.outputs.filter { $0.degradations.map(\.key).contains("engine.hardwareChange") }.map(\.dayIndex) == [40, 75])
        for split in [39, 40, 41, 60, 75, 76, 100] {
            let partial = replay(Array(rows[0..<split]))
            var snapshot = partial.snapshot
            var outputs = partial.outputs
            for t in split..<rows.count {
                outputs.append(EngineRunner.advance(&snapshot, rows: rows, at: t))
            }
            #expect(snapshot == full.snapshot, "从第 \(split) 天续跑")
            #expect(outputs == full.outputs, "从第 \(split) 天续跑")
        }
    }

    @Test("没有更换行时与 2.4.0 同形：快照 hardwareChangeDays 为 nil、JSON 不写这个键；2.4.0 形状的快照 JSON 解得开")
    func noChangesKeepsSnapshotShape() throws {
        let rows = makeSyntheticRows(days: 60, seed: 7)
        #expect(rows.allSatisfy { !$0.hardwareChanged })
        let result = replay(rows)
        #expect(result.snapshot.hardwareChangeDays == nil)
        #expect(result.outputs.allSatisfy { !$0.degradations.map(\.key).contains("engine.hardwareChange") })
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let json = try #require(JSONSerialization.jsonObject(with: encoder.encode(result.snapshot)) as? [String: Any])
        #expect(json["hardwareChangeDays"] == nil)
        // 2.4.0 的快照就是这个形状：解出来与原值相等（新字段 nil）。
        #expect(try JSONDecoder().decode(EngineSnapshot.self, from: encoder.encode(result.snapshot)) == result.snapshot)

        // 有更换时写进 JSON，往返相等。
        let marked = replay(marking(rows, at: 30)).snapshot
        let markedJSON = try #require(JSONSerialization.jsonObject(with: encoder.encode(marked)) as? [String: Any])
        #expect(markedJSON["hardwareChangeDays"] as? [Int] == [30])
        #expect(try JSONDecoder().decode(EngineSnapshot.self, from: encoder.encode(marked)) == marked)
    }
}
