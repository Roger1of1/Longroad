import Experiment
import Foundation
import Ingestion
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 周分析输入整理的接缝（阶段 4 收口）：单元按 `plannedStart` 重新定位周期（M1）、有效标签含快照改标（M2）、
/// 「当夜」要求相邻周期 ≤ 36 h、单元按记下的时区归日。
@Suite("周分析输入整理：周期定位、有效标签、相邻周期、时区（阶段 4 收口）")
struct ExperimentAnalysisInputsTests {
    static let seed: UInt64 = 0x5EED_0000_0000_0024

    /// `start` 开始的一场读书会话的单元（缓坡、两因子随机化）；前 3 个读段读满、未兜底，其余没读。`cycleID` 是计划时记下的周期。
    static func units(start: Date, cycleID: String, timezoneOffset: TimeInterval? = nil, session: UInt8 = 1) -> [ExperimentUnit] {
        let context = ExperimentContextBuilder.context(
            kind: .reading, tier: .steady, explicitRhythm: nil, preferences: AppPreferences(), latestOutput: nil,
            cycleID: cycleID, seed: seed, factorModes: [:], isRestDay: false, timezoneOffset: timezoneOffset
        )
        let sessionID = UUID(uuid: (0x0E, 0x5E, 0x7A, 0x24, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, session))
        return ExperimentPlanner.plan(sessionID: sessionID, start: start, context: context).units.map { planned in
            var unit = planned
            unit.truncatedByTimeout = false
            unit.effectiveMinutes = unit.readingIndex < 3 ? unit.plannedEnd.timeIntervalSince(unit.plannedStart) / 60 : 0
            return unit
        }
    }

    /// 一夜的引擎输出：R2 候选即黄；`deviation` 是 ln rMSSD 的 `deviationFromLevel`（nil = 没有该特征）。
    static func output(
        cycle: String, dayIndex: Int = 0, labels: Set<ContextLabel> = [], acute: AcuteVerdict = .none, deviation: Double?
    ) -> DailyEngineOutput {
        DailyEngineOutput(
            cycleID: CycleID(cycle), dayIndex: dayIndex,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: false),
            labels: labels,
            features: deviation.map {
                [.lnRMSSD: FeatureDailyOutput(level: 4, levelInterval: 3.9...4.1, deviationFromLevel: $0, standardizedInnovation: nil, logPredictiveDensity: nil)]
            } ?? [:],
            baselineZ: [:], acute: acute, acuteIsYellow: acute == .illnessCandidate, cusumStatistic: 0, cusumIsRed: false,
            band: .unavailable, longTermFindings: [], behaviorFindings: [], degradations: []
        )
    }

    // MARK: - M1

    @Test("结算前开的会话（M1）：按 plannedStart 归到当天周期——标签、急性候选、当晨取当天的，远端取会话之后那一夜")
    func unitMapsToOwningCycleByPlannedStart() throws {
        // cycle-d 从 day d−1 23:00 起。会话在 day 1 10:00 开始，计划时最新结算还是昨天的 cycle-0，单元记下了 cycle-0。
        let cycles = (0..<4).map { Fixture.cycle(startDay: $0, id: "cycle-\($0)") }
        let units = Self.units(start: Fixture.at(day: 1, hour: 10), cycleID: "cycle-0")
        #expect(units.allSatisfy { $0.cycleID == "cycle-0" }, "前提：单元记下的是昨天的周期")
        let outputs = [
            // 昨天：R2 黄、带 TRAVEL（误用昨天的周期，单元全不合格）。
            "cycle-0": Self.output(cycle: "cycle-0", labels: [.travel], acute: .illnessCandidate, deviation: 0.01),
            "cycle-1": Self.output(cycle: "cycle-1", labels: [.late], deviation: 0.02),
            "cycle-2": Self.output(cycle: "cycle-2", deviation: 0.03),
        ]
        #expect(ExperimentAnalysisInputsBuilder.neededCycles(units: units, cycles: cycles) == ["cycle-1", "cycle-2"])

        let inputs = ExperimentAnalysisInputsBuilder.inputs(units: units, outputs: outputs, cycles: cycles, calendar: Fixture.calendar)
        #expect(units.allSatisfy { inputs.cycleID(of: $0) == "cycle-1" && inputs.unitCycleID[$0.unitID] == "cycle-1" })
        #expect(inputs.dayLabels == ["cycle-1": [.late]])
        #expect(inputs.acuteCandidateCycles.isEmpty)
        #expect(inputs.morningDeviation == ["cycle-1": 0.02])
        #expect(inputs.nextCycleDeviation == ["cycle-1": 0.03], "远端 = 会话之后那一夜（cycle-2），不是会话之前那一夜（cycle-1）")

        // 分析：读满的 3 个读段合格（按昨天的周期会因 R2 黄与 TRAVEL 全不合格），远端有这一天的一行。
        let analysis = ExperimentAnalyzer.analyze(inputs, asOf: Fixture.at(day: 7, hour: 0))
        #expect(analysis.eligibleUnits == 3)
        #expect(analysis.distal?.n == 1)

        // 周期表里取不到（库里没有那一段，或起点早于会话 14 天以上）：退回单元记下的周期。
        let far = ExperimentAnalysisInputsBuilder.inputs(
            units: units, outputs: outputs, cycles: [Fixture.cycle(startDay: -20, id: "cycle-old")], calendar: Fixture.calendar
        )
        #expect(units.allSatisfy { far.cycleID(of: $0) == "cycle-0" })
        #expect(ExperimentAnalysisInputsBuilder.owningRow(of: Fixture.at(day: 1, hour: 10), in: cycles)?.cycleID == CycleID("cycle-1"))
        #expect(ExperimentAnalysisInputsBuilder.owningRow(of: Fixture.at(day: -1, hour: 22), in: cycles) == nil, "早于第一个周期")
        #expect(ExperimentAnalysisInputsBuilder.owningRow(of: Fixture.at(day: 1, hour: 23), in: cycles)?.cycleID == CycleID("cycle-2"), "起点当刻属于新周期")
    }

    // MARK: - R4-C-3：按引擎的行对齐

    /// 第 0 天夜里没戴 WHOOP：a（第 −1 天 23:00 起）拉长到 c（第 1 天 23:00 起），相距 48 h，引擎在第 0 天 23:00 插占位行；
    /// d 紧接 c。占位行号按前一周期（+08:00）的本地日：2026-03-01。
    static let unwornNight: [CycleRecord] = [
        Fixture.cycle(startDay: 0, id: "a"), Fixture.cycle(startDay: 2, id: "c"), Fixture.cycle(startDay: 3, id: "d"),
    ]
    static let placeholderID = "missing-2026-03-01"

    @Test("没戴 WHOOP 那晚之后那天的会话归到占位日（R4-C-3）：不套用拉长的前一周期的标签与急性；无信息 → 按现有口径合格；远端取占位的下一行")
    func sessionAfterUnwornNightBelongsToPlaceholderRow() throws {
        let cycles = Self.unwornNight
        #expect(FeatureRowBuilder.rows(cycles: cycles, sleeps: [], recoveries: [:], appleDailies: [:], labels: [:]).map(\.cycleID.rawValue)
            == ["a", Self.placeholderID, "c", "d"], "前提：与引擎的行表一致")
        // 第 1 天 10:00 的会话：WHOOP 的周期 a 还没结束（没戴的那一夜没有入睡），按周期归属会挂到 a 上。
        let units = Self.units(start: Fixture.at(day: 1, hour: 10), cycleID: "a")
        let outputs = [
            // 前一晚（a）：R2 黄、带 TRAVEL——挂到 a 上时全不合格。
            "a": Self.output(cycle: "a", labels: [.travel], acute: .illnessCandidate, deviation: 0.01),
            "c": Self.output(cycle: "c", labels: [.late], deviation: 0.03),
            "d": Self.output(cycle: "d", deviation: 0.04),
        ]
        #expect(ExperimentAnalysisInputsBuilder.neededCycles(units: units, cycles: cycles) == [Self.placeholderID, "c"])

        let inputs = ExperimentAnalysisInputsBuilder.inputs(units: units, outputs: outputs, cycles: cycles, calendar: Fixture.calendar)
        #expect(units.allSatisfy { inputs.cycleID(of: $0) == Self.placeholderID })
        #expect(inputs.dayLabels.isEmpty, "占位行没有引擎输出（或输出没有标签）：无标签，不是前一晚的 TRAVEL")
        #expect(inputs.acuteCandidateCycles.isEmpty, "无信息 ≠ 急性候选：R2 要当夜的正向证据")
        #expect(inputs.morningDeviation.isEmpty, "占位夜没有 ln rMSSD")
        #expect(inputs.nextCycleDeviation == [Self.placeholderID: 0.03], "远端「当夜」= 占位的下一行 c")
        let analysis = ExperimentAnalyzer.analyze(inputs, asOf: Fixture.at(day: 7, hour: 0))
        #expect(analysis.eligibleUnits == 3, "读满的 3 个读段合格（按前一周期会因 R2 黄与 TRAVEL 全不合格）")
        #expect(analysis.distal?.n == 1)

        // 引擎已为占位行写了输出（c 落库之后的运行）：同一条路径取它——没有观测来的标签、不黄；事后改标照样对位（R3 撤销簇覆盖到
        // 簇内没戴的一夜时，这一天带 TRANSIENT_IMMUNE，按规格 9.2 排除）。
        let placeholderOutput = Self.output(cycle: Self.placeholderID, dayIndex: 41, deviation: nil)
        let withOutput = ExperimentAnalysisInputsBuilder.inputs(
            units: units, outputs: outputs.merging([Self.placeholderID: placeholderOutput]) { $1 }, cycles: cycles, calendar: Fixture.calendar
        )
        #expect(withOutput.dayLabels == [Self.placeholderID: []] && withOutput.acuteCandidateCycles.isEmpty)
        let relabeled = ExperimentAnalysisInputsBuilder.inputs(
            units: units, outputs: outputs.merging([Self.placeholderID: placeholderOutput]) { $1 }, cycles: cycles,
            calendar: Fixture.calendar, relabels: [41: .transientImmune]
        )
        #expect(relabeled.dayLabels == [Self.placeholderID: [.transientImmune]])
        #expect(ExperimentAnalyzer.analyze(relabeled, asOf: Fixture.at(day: 7, hour: 0)).eligibleUnits == 0)
    }

    @Test("占位日之前与之后的真实周期不受影响（R4-C-3）：没戴那一夜之前的会话仍归前一周期、远端缺失（下一行是占位）；之后的会话归新周期")
    func realCyclesAroundPlaceholderAreUnaffected() throws {
        let cycles = Self.unwornNight
        let before = Self.units(start: Fixture.at(day: 0, hour: 10), cycleID: "a", session: 1)
        let after = Self.units(start: Fixture.at(day: 2, hour: 10), cycleID: "c", session: 2)
        let outputs = [
            "a": Self.output(cycle: "a", labels: [.weekend], deviation: 0.01),
            "c": Self.output(cycle: "c", labels: [.late], acute: .illnessCandidate, deviation: 0.03),
            "d": Self.output(cycle: "d", deviation: 0.04),
        ]
        #expect(ExperimentAnalysisInputsBuilder.neededCycles(units: before + after, cycles: cycles) == ["a", "c", "d"])
        let inputs = ExperimentAnalysisInputsBuilder.inputs(
            units: before + after, outputs: outputs, cycles: cycles, calendar: Fixture.calendar
        )
        #expect(before.allSatisfy { inputs.cycleID(of: $0) == "a" })
        #expect(after.allSatisfy { inputs.cycleID(of: $0) == "c" })
        #expect(inputs.dayLabels == ["a": [.weekend], "c": [.late]])
        #expect(inputs.acuteCandidateCycles == ["c"])
        #expect(inputs.morningDeviation == ["a": 0.01, "c": 0.03])
        #expect(inputs.nextCycleDeviation == ["c": 0.04], "a 的下一行是占位（那一夜没戴），没有当夜 d")

        // 行定位的公开入口与周分析同一条规则（计划时也用它）。
        #expect(ExperimentAnalysisInputsBuilder.owningRow(of: Fixture.at(day: 1, hour: 10), in: cycles)?.cycleID.rawValue == Self.placeholderID)
        #expect(ExperimentAnalysisInputsBuilder.owningRow(of: Fixture.at(day: 1, hour: 10), in: cycles)?.isPlaceholder == true)
        #expect(ExperimentAnalysisInputsBuilder.owningRow(of: Fixture.at(day: 2, hour: 10), in: cycles)?.cycleID.rawValue == "c")
    }

    // MARK: - R4-C-4：旅行途中没戴 WHOOP 的占位日

    /// 第 `startDay` 天前一晚 23:00（夹具时刻）开始、时区偏移 `hours` 小时的周期（开始时刻与偏移无关，行序只由开始定）。
    static func cycle(_ id: String, startDay: Int, hours: Double) -> CycleRecord {
        let start = Fixture.at(day: startDay - 1, hour: 23)
        return CycleRecord(
            cycleID: CycleID(id), start: start, end: start.addingTimeInterval(86_400), timezoneOffset: hours * 3_600,
            strain: 8, scoreState: .scored, updatedAt: start
        )
    }

    @Test("旅行途中没戴 WHOOP 的占位日按 TRAVEL 排除（R4-C-4）：倒计时还没走完，或空洞两端的时区偏移差足以触发 TRAVEL；倒计时已走完、1 小时的夏令时照旧合格")
    func placeholderDuringTravelIsExcluded() throws {
        let start = Fixture.at(day: 2, hour: 10)
        // 第 2 天 10:00 的会话：b 之后那一夜（第 1 天 23:00 起）没戴，会话落在占位行上。
        func verdict(_ cycles: [CycleRecord]) throws -> (labels: Set<ContextLabel>, eligible: Int) {
            let units = Self.units(start: start, cycleID: "b")
            let slot = try #require(ExperimentAnalysisInputsBuilder.owningRow(of: start, in: cycles))
            #expect(slot.isPlaceholder)
            let inputs = ExperimentAnalysisInputsBuilder.inputs(units: units, outputs: [:], cycles: cycles, calendar: Fixture.calendar)
            #expect(units.allSatisfy { inputs.cycleID(of: $0) == slot.cycleID.rawValue })
            let analysis = ExperimentAnalyzer.analyze(inputs, asOf: Fixture.at(day: 7, hour: 0))
            return (inputs.dayLabels[slot.cycleID.rawValue] ?? [], analysis.eligibleUnits)
        }

        // (a) b 那一夜刚东移 3 小时（b 起 3 行 TRAVEL），第二夜没戴：占位行是倒计时的第 2 行。
        let countdown = try verdict([
            Self.cycle("a", startDay: 0, hours: 8), Self.cycle("b", startDay: 1, hours: 11), Self.cycle("d", startDay: 3, hours: 11),
        ])
        #expect(countdown.labels == [.travel])
        #expect(countdown.eligible == 0, "读满的 3 个读段按 TRAVEL 排除")

        // 倒计时已走完：a 那一夜东移 2 小时（a、b 两行 TRAVEL），占位行不在。
        let expired = try verdict([
            Self.cycle("z", startDay: -1, hours: 8), Self.cycle("a", startDay: 0, hours: 10),
            Self.cycle("b", startDay: 1, hours: 10), Self.cycle("d", startDay: 3, hours: 10),
        ])
        #expect(expired.labels.isEmpty)
        #expect(expired.eligible == 3)

        // (b) 没戴的那一夜里飞走了：空洞之后的周期西移 9 小时——不知道哪天出发，空洞里的占位行都按 TRAVEL。
        let inGap = try verdict([
            Self.cycle("a", startDay: 0, hours: 8), Self.cycle("b", startDay: 1, hours: 8), Self.cycle("d", startDay: 3, hours: -1),
        ])
        #expect(inGap.labels == [.travel])
        #expect(inGap.eligible == 0)

        // 只差 1 小时（夏令时切换）：不是旅行，与 R4-C-3 的口径相同（合格）。
        let summerTime = try verdict([
            Self.cycle("a", startDay: 0, hours: 8), Self.cycle("b", startDay: 1, hours: 8), Self.cycle("d", startDay: 3, hours: 9),
        ])
        #expect(summerTime.labels.isEmpty)
        #expect(summerTime.eligible == 3)
    }

    // MARK: - M2

    @Test("有效标签（M2）：去掉 R1a 当夜未确认的临时 EXOGENOUS，并上快照的事后改标")
    func effectiveLabelsStripTemporaryAndAddRelabels() {
        let r1 = Self.output(cycle: "c", dayIndex: 30, labels: [.exogenous, .late], acute: .exogenousSingleNight, deviation: nil)
        #expect(ExperimentAnalysisInputsBuilder.effectiveLabels(r1, relabels: [:]) == [.late], "次夜没确认：临时掩码不算数")
        #expect(ExperimentAnalysisInputsBuilder.effectiveLabels(r1, relabels: [30: .exogenous]) == [.exogenous, .late], "次夜确认")
        #expect(ExperimentAnalysisInputsBuilder.effectiveLabels(r1, relabels: [30: .transientImmune]) == [.transientImmune, .late], "R3 覆盖")
        let calm = Self.output(cycle: "c", dayIndex: 80, labels: [.weekend], deviation: nil)
        #expect(ExperimentAnalysisInputsBuilder.effectiveLabels(calm, relabels: [80: .transientImmune]) == [.weekend, .transientImmune])
        #expect(ExperimentAnalysisInputsBuilder.effectiveLabels(calm, relabels: [81: .transientImmune]) == [.weekend], "改标按 dayIndex 对位")
    }

    // MARK: - 相邻周期

    @Test("「当夜」要求下一个周期起点相距 ≤ 36 h（与引擎插占位行同一阈值）：中间缺了一夜时远端按缺失")
    func nextCycleMustBeAdjacent() throws {
        let base = Fixture.at(day: -1, hour: 23)
        let cycles = [
            CycleRecord(cycleID: CycleID("a"), start: base, end: nil, timezoneOffset: Fixture.offset, strain: nil, scoreState: .scored, updatedAt: base),
            // a → b 相距 50 h：中间整整一夜没有记录。
            CycleRecord(cycleID: CycleID("b"), start: base.addingTimeInterval(50 * 3_600), end: nil, timezoneOffset: Fixture.offset,
                        strain: nil, scoreState: .scored, updatedAt: base),
            // b → c 恰好 36 h：算相邻。
            CycleRecord(cycleID: CycleID("c"), start: base.addingTimeInterval(86 * 3_600), end: nil, timezoneOffset: Fixture.offset,
                        strain: nil, scoreState: .scored, updatedAt: base),
        ]
        let units = Self.units(start: base.addingTimeInterval(11 * 3_600), cycleID: "a", session: 1)
            + Self.units(start: base.addingTimeInterval(61 * 3_600), cycleID: "b", session: 2)
        let outputs = ["a": Self.output(cycle: "a", deviation: 0.1), "b": Self.output(cycle: "b", deviation: 0.2), "c": Self.output(cycle: "c", deviation: 0.3)]
        #expect(ExperimentAnalysisInputsBuilder.neededCycles(units: units, cycles: cycles) == ["a", "b", "c"])
        let inputs = ExperimentAnalysisInputsBuilder.inputs(units: units, outputs: outputs, cycles: cycles, calendar: Fixture.calendar)
        #expect(inputs.nextCycleDeviation == ["b": 0.3], "a 之后缺了一夜，b 不是 a 的当夜")
        #expect(inputs.morningDeviation == ["a": 0.1, "b": 0.2])
    }

    // MARK: - 时区

    @Test("单元按计划时记下的时区归日：换时区（进程重启、app 日历变了）后历史单元的日序号不变；旧单元没有偏移时跟 app 日历")
    func dayIndexUsesRecordedTimezone() throws {
        let plus8 = Fixture.calendar
        let minus5 = Calendar.deterministic(offset: -5 * 3_600)
        // +08:00 的 day 3 07:30（= −05:00 的 day 2 18:30）开的会话，记下 +08:00。
        let recorded = Self.units(start: Fixture.at(day: 3, hour: 7.5), cycleID: "c", timezoneOffset: 8 * 3_600)
        let legacy = Self.units(start: Fixture.at(day: 3, hour: 7.5), cycleID: "c", session: 2)
        #expect(recorded.allSatisfy { $0.timezoneOffset == 8 * 3_600 } && legacy.allSatisfy { $0.timezoneOffset == nil })

        let home = ExperimentAnalysisInputsBuilder.inputs(units: recorded + legacy, outputs: [:], cycles: [], calendar: plus8)
        let away = ExperimentAnalysisInputsBuilder.inputs(units: recorded + legacy, outputs: [:], cycles: [], calendar: minus5)
        let first = try #require(recorded.first)
        let homeDay = try #require(home.unitDayIndex[first.unitID])
        // 会话的读段都在 +08:00 的 day 3 上午（−05:00 的 day 2 傍晚）。
        #expect(recorded.allSatisfy { home.unitDayIndex[$0.unitID] == homeDay })
        #expect(recorded.allSatisfy { away.unitDayIndex[$0.unitID] == homeDay }, "记下偏移的单元：日序号与 app 当前时区无关")
        // 旧单元跟 app 日历：同一时刻在 −05:00 里是前一天。
        #expect(legacy.allSatisfy { home.unitDayIndex[$0.unitID] == homeDay })
        #expect(legacy.allSatisfy { away.unitDayIndex[$0.unitID] == homeDay - 1 })
        let legacyFirst = try #require(legacy.first)

        // 归日的日历只换时区、日历体系跟 app 的（和历下日序号的差不变）。
        var japanese = Calendar(identifier: .japanese)
        japanese.timeZone = minus5.timeZone
        let imperial = ExperimentAnalysisInputsBuilder.calendar(for: legacyFirst, base: japanese)
        #expect(imperial.identifier == .japanese && imperial.timeZone == minus5.timeZone)
        let shifted = ExperimentAnalysisInputsBuilder.calendar(for: first, base: japanese)
        #expect(shifted.identifier == .japanese && shifted.timeZone.secondsFromGMT() == 8 * 3_600)
    }
}
