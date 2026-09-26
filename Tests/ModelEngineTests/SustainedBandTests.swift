import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 阶段 7 Task 16（ModelEngine 2.13.0，裁定 R-P7-26、R-P7-H1、R-P7-H2）：坡度档滞回的持续带位置。
/// 7 日均值越过带沿外 m 个半宽、连续 n 个可评估日才换档；回带内要进到带沿内 m 个半宽、同样 n 日；不可评估日不推进也不清零；
/// 硬件更换与冷启动重置清回带内；(0, 1) 与逐日带位置逐日相同；状态随快照持久化，检查点续跑 = 全量。
@Suite("持续带位置（坡度档滞回，阶段 7 Task 16）")
struct SustainedBandTests {

    // 带：中心 C = 4，半宽 w = 0.25（二进制精确），m = 0.2 → 外沿 C ± 0.3、内沿 C ± 0.2。
    private static let center = 4.0
    private static let halfWidth = 0.25
    private static let m02n2 = SustainedBandSettings(marginHalfWidths: 0.2, requiredEvaluableDays: 2)

    /// 以带沿为 0 点、按半宽计的位置：`edge(+1.25)` = 越过上沿 0.25 个半宽；`edge(-0.75)` = 在下沿内 0.25 个半宽（从带下回来的方向）。
    private func x(_ halfWidths: Double) -> Double {
        Self.center + halfWidths * Self.halfWidth
    }

    private func advance(_ state: inout SustainedBandState, _ values: [Double], settings: SustainedBandSettings = m02n2) -> [BandPosition] {
        values.map { state.advance(rolling7Mean: $0, center: Self.center, halfWidth: Self.halfWidth, settings: settings) }
    }

    // MARK: - 规则

    @Test("m = 0.2、n = 2：越沿 0.25 半宽一天 → 不换；两天 → 换（两侧都是）；越沿 0.15 半宽（在外沿内）连续多天也不换")
    func crossingNeedsMarginAndDays() {
        var state = SustainedBandState.initial
        #expect(advance(&state, [x(-1.25)]) == [.within])
        #expect(state.pendingPosition == .below && state.pendingDays == 1)
        #expect(advance(&state, [x(-1.25)]) == [.below])
        #expect(state.pendingPosition == nil && state.pendingDays == 0)

        var up = SustainedBandState.initial
        #expect(advance(&up, [x(1.25), x(1.25)]) == [.within, .above])

        var shallow = SustainedBandState.initial
        #expect(advance(&shallow, Array(repeating: x(-1.15), count: 6)) == Array(repeating: .within, count: 6))
        #expect(shallow.pendingPosition == nil)
    }

    @Test("回带内同样对称：进到带沿内 0.25 半宽一天不换、两天换；只进到带沿内 0.15 半宽（没过内沿）不换")
    func returningIsSymmetric() {
        var below = SustainedBandState(current: .below)
        #expect(advance(&below, [x(-0.75)]) == [.below])
        #expect(advance(&below, [x(-0.75)]) == [.within])

        var above = SustainedBandState(current: .above)
        #expect(advance(&above, [x(0.75), x(0.75)]) == [.above, .within])

        var stuck = SustainedBandState(current: .below)
        #expect(advance(&stuck, Array(repeating: x(-0.85), count: 5)) == Array(repeating: .below, count: 5))
    }

    @Test("候选断了就清零：越沿一天、回来一天、再越沿一天 → 仍不换（同一候选要连续 n 个可评估日）")
    func streakMustBeConsecutive() {
        var state = SustainedBandState.initial
        #expect(advance(&state, [x(-1.25), x(0), x(-1.25)]) == [.within, .within, .within])
        #expect(state.pendingDays == 1)
        #expect(advance(&state, [x(-1.25)]) == [.below])
    }

    @Test("候选按方向累计（R-P7-H1）：带下 → 带内 1 天 → 带上，n = 2 时持续带经过带内再到带上，不跳 Care→Go；一路都在带上时直接换")
    func movesThroughWithinWhenRawDid() {
        var state = SustainedBandState(current: .below)
        // 带内一天（候选「回带内」1 日）、带上一天（回带内 2 日满 → 带内；带上尾段 1 日带进下一档）、带上一天（带上 2 日满 → 带上）。
        #expect(advance(&state, [x(0), x(1.25), x(1.25)]) == [.below, .within, .above])

        var jump = SustainedBandState(current: .below)
        // 逐日带位置自己就从带下直接到带上、连着 n 天：持续带也直接换（这一跳是数据给的，不是滞回造的）。
        #expect(advance(&jump, [x(1.25), x(1.25)]) == [.below, .above])

        var mirror = SustainedBandState(current: .above)
        #expect(advance(&mirror, [x(0), x(-1.25), x(-1.25)]) == [.above, .within, .below])
    }

    @Test("(m, n) = (0, 1)：每天都直接换到当天的逐日位置（含恰在带沿、从带下一步跳到带上）")
    func noHysteresisFollowsRaw() {
        var state = SustainedBandState.initial
        let values = [x(-1.01), x(-1), x(1), x(1.01), x(-2), x(3), x(0), x(-1.5)]
        let raw: [BandPosition] = [.below, .within, .within, .above, .below, .above, .within, .below]
        #expect(advance(&state, values, settings: .noHysteresis) == raw)
        #expect(state.pendingPosition == nil && state.pendingDays == 0 && state.pendingFartherDays == 0)
    }

    @Test("设定的边界：m ∈ [0, 1)、n ≥ 1；网格 12 个点按 (m, n) 升序，(0, 1) 在头；离 (0, 1) 的步数")
    func settingsGrid() {
        #expect(SustainedBandSettings.grid.count == 12)
        #expect(SustainedBandSettings.grid.first == .noHysteresis)
        #expect(SustainedBandSettings.grid == SustainedBandSettings.grid.sorted())
        #expect(SustainedBandSettings(marginHalfWidths: 0.3, requiredEvaluableDays: 3).gridSteps == 5)
        #expect(SustainedBandSettings.noHysteresis.gridSteps == 0)
        #expect(SustainedBandSettings.grid.contains(.production))
        #expect(Self.m02n2.description == "(0.2, 2)" && SustainedBandSettings.noHysteresis.description == "(0, 1)")
    }

    // MARK: - SWCBand 里的推进（可评估日）

    /// 合成夹具的一行，换成第 `day` 天（周期号与开始时刻按天推），ln rMSSD、打分与标签按参数。
    private func row(_ day: Int, ln: Double?, isScored: Bool = true, labels: Set<ContextLabel> = []) -> FeatureRow {
        makeSyntheticRows(days: 1, seed: 3).editing(0) {
            $0.cycleID = CycleID("s\(day)")
            $0.cycleStart = SyntheticRows.epoch.addingTimeInterval(Double(day) * 86_400)
            $0.lnRMSSD = ln
            $0.isScored = isScored
            $0.labels = labels
        }[0]
    }

    /// 带建立期（0…64）ln rMSSD 在 3.8 ± 0.3 之间交替（全打分）；65…68 未打分；69、70 低（2.0）；71 未打分；72、73 低。
    /// 第 71 天 7 日窗 65…71 里只剩 69、70 两个有效夜（第 56 天起要 ≥ 3）→ 不可评估。
    private func gapRows() -> [FeatureRow] {
        (0...73).map { i -> FeatureRow in
            switch i {
            case 0...64: row(i, ln: i % 2 == 0 ? 4.1 : 3.5)
            case 65...68, 71: row(i, ln: nil, isScored: false)
            default: row(i, ln: 2.0)
            }
        }
    }

    @Test("不可评估日不推进也不清零：n = 3 时候选 2 日、中间一天 7 日窗不足（持续带 .unavailable），下一个可评估日满 3 日换档")
    func unevaluableDayKeepsPending() {
        let rows = gapRows()
        let settings = SustainedBandSettings(marginHalfWidths: 0, requiredEvaluableDays: 3)
        var state = SWCState()
        var steps: [Int: SWCStep] = [:]
        for t in rows.indices {
            steps[t] = SWCBand.step(&state, rows: rows, at: t, sustainedSettings: settings)
        }
        // 夹具的前提：69、70、72 逐日位置在带下，71 不可评估。
        #expect(steps[69]?.position == .below && steps[70]?.position == .below && steps[72]?.position == .below)
        #expect(steps[71]?.position == .unavailable && steps[71]?.rolling7Mean == nil)
        #expect(steps[69]?.sustainedPosition == .within && steps[70]?.sustainedPosition == .within)
        #expect(steps[71]?.sustainedPosition == .unavailable)
        #expect(steps[72]?.sustainedPosition == .below)
        #expect(steps[73]?.sustainedPosition == .below)
    }

    @Test("带未建立的前 28 天与 SWC 层之外：持续带 .unavailable、状态停在初值")
    func unestablishedBandIsUnavailable() {
        let rows = gapRows()
        var state = SWCState()
        for t in 0..<28 {
            let step = SWCBand.step(&state, rows: rows, at: t)
            #expect(step.position == .unavailable && step.sustainedPosition == .unavailable)
        }
        #expect(state.sustained == .initial)
    }

    /// 起伏序列：合成夹具的 ln rMSSD 加 ±0.25 的 40 天正弦与 ±0.15 的确定性抖动（7 日均值会在带下、带内、带上之间来回，也会在带沿
    /// 附近进进出出），每 11 行出行、每 17 行外源、每 19 行未打分。
    private func wavyRows(days: Int, seed: UInt64) -> [FeatureRow] {
        var rows = makeSyntheticRows(days: days, seed: seed)
        for i in rows.indices {
            rows = rows.editing(i) { row in
                // 确定性的「抖动」：(i × 7919) mod 13 映到 ±0.15，让 7 日均值在带沿附近来回。
                let jitter = 0.15 * (Double((i * 7_919) % 13) - 6) / 6
                row.lnRMSSD = row.lnRMSSD.map { $0 + 0.25 * sin(2 * Double.pi * Double(i) / 40) + jitter }
                if i % 11 == 0 { row.labels.insert(.travel) }
                if i % 17 == 0 { row.labels.insert(.exogenous) }
                if i % 19 == 0 { row.isScored = false }
            }
        }
        return rows
    }

    @Test("(m, n) = (0, 1) 与 2.12.0 的逐日带位置逐日相同：起伏序列（出行、外源、未打分夜）、平静序列与缺口序列")
    func noHysteresisMatchesBandDayByDay() {
        var seen: Set<BandPosition> = []
        for rows in [wavyRows(days: 240, seed: 11), makeSyntheticRows(days: 180, seed: 5), gapRows()] {
            var state = SWCState()
            for t in rows.indices {
                let step = SWCBand.step(&state, rows: rows, at: t, sustainedSettings: .noHysteresis)
                #expect(step.sustainedPosition == step.position, "第 \(t) 天")
                seen.insert(step.position)
            }
        }
        // 前提：三种位置与不可评估都出现过，逐日相同不是在比较一条直线。
        #expect(seen == [.below, .within, .above, .unavailable])
    }

    @Test("在带沿附近来回的 7 日均值：逐日位置天天翻，(0.2, 2) 的持续带一次不翻；越过外沿站稳两天才换，之后同样不跟着抖")
    func hysteresisAbsorbsEdgeFlicker() {
        var raw = SustainedBandState.initial
        var sustained = SustainedBandState.initial
        let flicker = (0..<12).map { x($0 % 2 == 0 ? -1.05 : -0.95) }
        let rawPositions = advance(&raw, flicker, settings: .noHysteresis)
        #expect(zip(rawPositions, rawPositions.dropFirst()).filter { $0 != $1 }.count == 11)
        #expect(advance(&sustained, flicker) == Array(repeating: .within, count: 12))
        // 站到外沿外两天 → 带下；之后在下沿内外 ±0.05 个半宽来回（没进内沿）→ 一直带下。
        #expect(advance(&sustained, [x(-1.3), x(-1.3)]) == [.within, .below])
        #expect(advance(&sustained, flicker) == Array(repeating: .below, count: 12))
    }

    // MARK: - 快照：重置、增量 = 全量、编码

    @Test("带重建日清零：硬件更换与冷启动重置把持续带换回带内、候选清空；检测器重置不动它")
    func resetsClearSustained() {
        let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        var snapshot = EngineSnapshot.initial(profile: profile, seed: 1, calibrationSimulations: 50)
        let dirty = SustainedBandState(current: .below, pendingPosition: .within, pendingDays: 2, pendingFartherDays: 1)
        snapshot.swc = SWCState(bandHalfWidth: 0.1, baselineMean: 4, lastRecomputeDay: 40, sustained: dirty)
        var detectors = snapshot
        detectors.resetDetectors()
        #expect(detectors.swc.sustained == dirty)
        var hardware = snapshot
        hardware.applyHardwareChange(at: 41)
        #expect(hardware.swc == SWCState() && hardware.swc.sustained == .initial)
        var cold = snapshot
        cold.resetColdStart()
        #expect(cold.swc.sustained == .initial)
    }

    @Test("持续带进快照：带着未决候选的 SWC 状态 JSON 往返后续跑 = 一口气跑完（n = 3，逐日相同）")
    func checkpointResumeEqualsFullRunInSWC() throws {
        let rows = gapRows()
        let settings = SustainedBandSettings(marginHalfWidths: 0.1, requiredEvaluableDays: 3)
        var full = SWCState()
        var fullSteps: [SWCStep] = []
        for t in rows.indices {
            fullSteps.append(SWCBand.step(&full, rows: rows, at: t, sustainedSettings: settings))
        }
        var partial = SWCState()
        for t in 0...70 {
            _ = SWCBand.step(&partial, rows: rows, at: t, sustainedSettings: settings)
        }
        #expect(partial.sustained.pendingDays > 0, "检查点上要有未决的候选，续跑才有东西可丢")
        var resumed = try JSONDecoder().decode(SWCState.self, from: JSONEncoder().encode(partial))
        #expect(resumed == partial)
        var tail: [SWCStep] = []
        for t in 71..<rows.count {
            tail.append(SWCBand.step(&resumed, rows: rows, at: t, sustainedSettings: settings))
        }
        #expect(resumed == full)
        #expect(tail == Array(fullSteps[71...]))
    }

    @Test("引擎：检查点续跑 = 全量（整个快照 JSON 往返，含 swc.sustained；逐日输出含 sustainedBand）")
    func engineCheckpointResumeEqualsReplay() throws {
        let profile = UserProfile(sex: .female, ageYears: 31, isRegularlyTrained: true, menstrualCycleLengthDays: 29)
        let rows = makeSyntheticRows(days: 200, seed: 23)
        let full = EngineRunner.replay(rows: rows, profile: profile, seed: 9, calibrationSimulations: 200)
        for cut in [90, 141] {
            let prefix = EngineRunner.replay(rows: Array(rows[0..<cut]), profile: profile, seed: 9, calibrationSimulations: 200)
            var resumed = try JSONDecoder().decode(EngineSnapshot.self, from: JSONEncoder().encode(prefix.snapshot))
            #expect(resumed == prefix.snapshot)
            var tail: [DailyEngineOutput] = []
            for t in cut..<rows.count {
                tail.append(EngineRunner.advance(&resumed, rows: rows, at: t))
            }
            #expect(resumed == full.snapshot)
            #expect(tail == Array(full.outputs[cut...]))
        }
        // 2.13.0 起每天都有持续带；SWC 层激活且可评估的日子它是带内 / 带下 / 带上之一。
        #expect(full.outputs.allSatisfy { $0.sustainedBand != nil })
        #expect(full.outputs.contains { $0.sustainedBand != .unavailable })
        #expect(full.outputs.allSatisfy { ($0.sustainedBand == .unavailable) == ($0.band == .unavailable) })
    }

    @Test("2.12.0 的 SWCState JSON（没有 sustained 键）解出初值；新状态往返相等、带未决候选的键名固定")
    func swcStateDecoding() throws {
        let legacy = #"{"bandHalfWidth":0.1,"baselineMean":3.8,"lastRecomputeDay":28}"#
        let decoded = try JSONDecoder().decode(SWCState.self, from: Data(legacy.utf8))
        #expect(decoded.sustained == .initial)
        let state = SWCState(
            bandHalfWidth: 0.1, baselineMean: 3.8, lastRecomputeDay: 28,
            sustained: SustainedBandState(current: .above, pendingPosition: .within, pendingDays: 1, pendingFartherDays: 0)
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let json = String(decoding: try encoder.encode(state.sustained), as: UTF8.self)
        #expect(json == #"{"current":"above","pendingDays":1,"pendingFartherDays":0,"pendingPosition":"within"}"#)
        #expect(try JSONDecoder().decode(SWCState.self, from: encoder.encode(state)) == state)
    }

    @Test("DailyEngineOutput：2.12.0 的 engineRun JSON（没有 sustainedBand）解出 nil；新输出往返相等；每天的体积增量是一个短键")
    func outputDecodingAndSize() throws {
        let rows = makeSyntheticRows(days: 60, seed: 7)
        let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let output = try #require(EngineRunner.replay(rows: rows, profile: profile, seed: 1, calibrationSimulations: 50).outputs.last)
        #expect(output.sustainedBand != nil)
        let data = try JSONEncoder().encode(output)
        #expect(try JSONDecoder().decode(DailyEngineOutput.self, from: data) == output)
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "sustainedBand")
        let legacyData = try JSONSerialization.data(withJSONObject: object)
        let legacy = try JSONDecoder().decode(DailyEngineOutput.self, from: legacyData)
        #expect(legacy.sustainedBand == nil && legacy.band == output.band)
        // engineRun 体积增量：`"sustainedBand":"within",` 这一段（≤ 30 字节 / 天，约 11 KB / 年）。
        let withoutKey = DailyEngineOutput(
            cycleID: output.cycleID, dayIndex: output.dayIndex, activeLayers: output.activeLayers, labels: output.labels,
            features: output.features, baselineZ: output.baselineZ, acute: output.acute, acuteIsYellow: output.acuteIsYellow,
            cusumStatistic: output.cusumStatistic, cusumIsRed: output.cusumIsRed, cusumGateWithheld: output.cusumGateWithheld,
            cusumThreshold: output.cusumThreshold, band: output.band, sustainedBand: nil, swcRolling7Mean: output.swcRolling7Mean,
            kiviniemiTrigger: output.kiviniemiTrigger, longTermFindings: output.longTermFindings,
            behaviorFindings: output.behaviorFindings, degradations: output.degradations,
            discountReselection: output.discountReselection, recalibratingFeatures: output.recalibratingFeatures
        )
        let delta = data.count - (try JSONEncoder().encode(withoutKey)).count
        #expect(delta > 0 && delta <= 30, "增量 \(delta) 字节")
    }

    // MARK: - 个人范围（C5 变体与 T20 共用）

    @Test("RollingPersonalRange：不足最少个数 → nil（nil 不算数）；中心是中位；半宽 = max(倍数 × 样本 SD, 下限)，下限生效")
    func rollingPersonalRange() throws {
        let thirteen: [Double?] = (0..<13).map { Double(50 + $0 % 3) } + [nil, nil]
        #expect(RollingPersonalRange.range(values: thirteen, halfWidthSDMultiplier: 0.5, floor: 1, minimumCount: 14) == nil)
        // 14 个值：7 × 50、7 × 54 → 中位 52、样本 SD = √(14·4/13) ≈ 2.0755 → 0.5 × SD ≈ 1.0377 > 1。
        let wide: [Double?] = (0..<14).map { $0 % 2 == 0 ? 50 : 54 }
        let spread = try #require(RollingPersonalRange.range(values: wide, halfWidthSDMultiplier: 0.5, floor: 1, minimumCount: 14))
        let sd = (14.0 * 4 / 13).squareRoot()
        #expect(spread.center == 52)
        #expect(abs(spread.range.upperBound - (52 + 0.5 * sd)) <= 1e-12 && abs(spread.range.lowerBound - (52 - 0.5 * sd)) <= 1e-12)
        // 作息极规律：全 52 → SD 0，下限 1 bpm 撑住。
        let flat: [Double?] = Array(repeating: 52, count: 20)
        let floored = try #require(RollingPersonalRange.range(values: flat, halfWidthSDMultiplier: 0.5, floor: 1, minimumCount: 14))
        #expect(floored.range == 51...53)
        // 生产常量：28 行窗、0.5 × SD、1 bpm、14 个值、剔除与 SWC 带相同。
        typealias P = EngineParameters.SleepRHRRange
        #expect(P.windowCycles == 28 && P.halfWidthSDMultiplier == 0.5 && P.minimumHalfWidth == 1 && P.minimumCount == 14)
        #expect(P.excludedLabels == EngineParameters.SWC.excludedLabels)
    }
}
