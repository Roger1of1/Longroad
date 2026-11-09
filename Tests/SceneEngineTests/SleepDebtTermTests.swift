import Foundation
import Testing
import TestSupport
@testable import SceneEngine

/// 慢性睡眠债项 D（阶段 7 Task 26，裁定 R-P7-32、R-P7-F1、R-P7-F2）。
@Suite("SleepDebtTerm：慢性睡眠债（临界清醒 16 h、7 天漏积、14 天窗）")
struct SleepDebtTermTests {

    private let p = ForecastParameters.initial
    private static let hoursPerTau = SceneConstants.Forecast.SleepDebt.timeConstantDays * 24

    @Test("稳态 8 h 睡眠：D = 0，算例黄金值不变")
    func steadyEightHoursHasNoDebt() {
        for nights in [1, 7, 15, 30] {
            #expect(SleepDebtTerm.debtHours(inputs: GoldenDay.inputs(nights: nights)) == 0, "\(nights) 夜")
        }
        #expect(SleepDebtTerm.resistance(inputs: GoldenDay.inputs(nights: 15), parameters: p) == 0)
        // 黄金算例六个时刻的 R（规格 10.3）照旧。
        let inputs = GoldenDay.inputs()
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: p)
        for (hour, expected) in [(10.0, 0.22), (12, 0.28), (14.5, 0.34), (16.5, 0.32), (20, 0.35), (22, 0.50)] {
            let r = TwoProcessModel.resistance(at: GoldenDay.at(day: 0, hour: hour), inputs: inputs, s0: s0, parameters: p)
            #expect(isApproximatelyEqual(r, expected, tolerance: 0.01), "\(hour):00 → \(r)")
        }
        // 醒得正好 16 h 不记债；16 h 零一秒才开始记。
        let justOver = GoldenDay.inputs(earlierNightHours: 8 - 1.0 / 3_600, nights: 3)
        #expect(SleepDebtTerm.debtHours(inputs: justOver) > 0)
    }

    @Test("连续两周每晚 6 h：κ·D ≈ 0.064（解析值；计划的「≈ 0.10」是 15.84 h、含最近一天、无限历史下的不动点，R-P7-F1 / F2）")
    func twoWeeksOfSixHours() {
        // 15 夜 01:00–07:00：14 段 18 h 的清醒，每段超出 2 h，结束在起床前 6 h + 24 j h；最近一段（j = 0）留给 S₀。
        let inputs = GoldenDay.inputs(lastNightHours: 6, earlierNightHours: 6, nights: 15)
        var expected = 0.0
        for j in 1..<14 {
            expected += 2 * exp(-(6 + 24 * Double(j)) / Self.hoursPerTau)
        }
        let debt = SleepDebtTerm.debtHours(inputs: inputs)
        #expect(isApproximatelyEqual(debt, expected, tolerance: 1e-12))
        #expect(isApproximatelyEqual(debt, 10.605, tolerance: 0.001))
        let kappaD = SleepDebtTerm.resistance(inputs: inputs, parameters: p)
        #expect(isApproximatelyEqual(kappaD, 0.0636, tolerance: 0.0001))
        #expect(kappaD > 0.06 && kappaD < 0.10)
        // 网格上限 κ = 0.012 翻倍。
        var high = p
        high.sleepDebtKappa = 0.012
        #expect(isApproximatelyEqual(SleepDebtTerm.resistance(inputs: inputs, parameters: high), 0.1273, tolerance: 0.0001))
        // 再往前多攒一周（22 夜）：14 天窗外的不算，D 不变。
        let longer = GoldenDay.inputs(lastNightHours: 6, earlierNightHours: 6, nights: 22)
        #expect(SleepDebtTerm.debtHours(inputs: longer) == debt)
        // 规格 13 的精神预报性质：连着两周睡得少，同一个 8 h 的昨夜后午后更沉、入雨不更晚。
        let rested = GoldenDay.inputs(nights: 15)
        let chronic = GoldenDay.inputs(lastNightHours: 8, earlierNightHours: 6, nights: 15)
        let restedS0 = TwoProcessModel.homeostaticAtWake(inputs: rested, parameters: p)
        let chronicS0 = TwoProcessModel.homeostaticAtWake(inputs: chronic, parameters: p)
        let afternoon = GoldenDay.at(day: 0, hour: 14.5)
        #expect(TwoProcessModel.resistance(at: afternoon, inputs: chronic, s0: chronicS0, parameters: p)
            > TwoProcessModel.resistance(at: afternoon, inputs: rested, s0: restedS0, parameters: p))
        let restedRain = GoldenDay.firstRainEntry(in: GoldenDay.timeline(rested)).map(GoldenDay.hour(of:)) ?? 24
        let chronicRain = GoldenDay.firstRainEntry(in: GoldenDay.timeline(chronic)).map(GoldenDay.hour(of:)) ?? 24
        #expect(chronicRain < restedRain, "慢性限睡入雨 \(chronicRain) 应早于 \(restedRain)")
    }

    /// 一段 20 h 的清醒（超出 4 h）结束在起床前 `hoursBeforeWake` 小时（24 h 的整数倍，或差一秒），其余清醒都 ≤ 16 h。
    private static func singleLongDay(hoursBeforeWake: Double) -> ForecastInputs {
        let wake = GoldenDay.at(day: 0, hour: 7)
        let segmentEnd = wake.addingTimeInterval(-hoursBeforeWake * 3_600)
        var episodes = [
            SleepEpisode(start: segmentEnd.addingTimeInterval(-28 * 3_600), end: segmentEnd.addingTimeInterval(-20 * 3_600)),
            SleepEpisode(start: segmentEnd, end: segmentEnd.addingTimeInterval(2 * 3_600)),
        ]
        // 之后每 24 h 一夜 8 h，最后一夜结束在起床；第一段与小睡之后的清醒都 ≤ 16 h。
        var nightEnd = wake
        while nightEnd > segmentEnd.addingTimeInterval(2 * 3_600 + 8 * 3_600) {
            episodes.append(SleepEpisode(start: nightEnd.addingTimeInterval(-8 * 3_600), end: nightEnd))
            nightEnd = nightEnd.addingTimeInterval(-24 * 3_600)
        }
        return ForecastInputs(
            episodes: episodes, wakeTime: wake, habitualWakeSecondsOfDay: 7 * 3_600, lastWorkoutEnd: nil,
            timezoneOffset: GoldenDay.offset, usesSteadyStateStart: false
        )
    }

    @Test("D 的 7 天漏积：7 天前的 4 h 超出剩 4/e，14 天前的不算")
    func debtLeaksWithSevenDayTimeConstant() {
        #expect(isApproximatelyEqual(SleepDebtTerm.debtHours(inputs: Self.singleLongDay(hoursBeforeWake: 24)), 4 * exp(-24 / Self.hoursPerTau), tolerance: 1e-12))
        #expect(isApproximatelyEqual(SleepDebtTerm.debtHours(inputs: Self.singleLongDay(hoursBeforeWake: 7 * 24)), 4 / M_E, tolerance: 1e-12))
        let almostTwoWeeks = SleepDebtTerm.debtHours(inputs: Self.singleLongDay(hoursBeforeWake: 14 * 24 - 1.0 / 3_600))
        #expect(isApproximatelyEqual(almostTwoWeeks, 4 * exp(-2), tolerance: 1e-6))
        #expect(SleepDebtTerm.debtHours(inputs: Self.singleLongDay(hoursBeforeWake: 14 * 24)) == 0, "结束在窗口起点上的不算（开区间）")
        // 越久越少：严格单调。
        let ages: [Double] = [24, 48, 72, 120, 168, 240, 312]
        let debts = ages.map { SleepDebtTerm.debtHours(inputs: Self.singleLongDay(hoursBeforeWake: $0)) }
        #expect(zip(debts, debts.dropFirst()).allSatisfy { $0 > $1 }, "\(debts)")
    }

    @Test("缺记录（空档 > 36 h）不记债；第一段睡眠之前与最后一段之后不算；usesSteadyStateStart → 0")
    func missingRecordsNeverCreateDebt() {
        // 跳过两夜：64 h 空档是缺记录，不是熬了两天半。
        let skipped = GoldenDay.inputs(nights: 10, skippingNightEndingOnDay: -3)
        #expect(SleepDebtTerm.debtHours(inputs: skipped) == 0)
        // 只睡 6 h 的 15 夜里缺掉一夜：那一个 42 h 空档不算，其余照记。
        let chronic = GoldenDay.inputs(lastNightHours: 6, earlierNightHours: 6, nights: 15)
        let chronicSkipped = GoldenDay.inputs(lastNightHours: 6, earlierNightHours: 6, nights: 15, skippingNightEndingOnDay: -5)
        #expect(SleepDebtTerm.debtHours(inputs: chronicSkipped) < SleepDebtTerm.debtHours(inputs: chronic))
        #expect(SleepDebtTerm.debtHours(inputs: chronicSkipped) > 0)
        // 昨夜没有 WHOOP 记录：S₀ 取稳态，D 同样取 0。
        let steady = GoldenDay.inputs(lastNightHours: 6, earlierNightHours: 6, nights: 15, usesSteadyStateStart: true)
        #expect(SleepDebtTerm.debtHours(inputs: steady) == 0)
        // 只有一段睡眠：没有完整的清醒段。
        #expect(SleepDebtTerm.debtHours(inputs: GoldenDay.inputs(lastNightHours: 3, nights: 1)) == 0)
        // 起床之后的段、零长与倒置的段都不参与。
        let wake = GoldenDay.at(day: 0, hour: 7)
        let noisy = ForecastInputs(
            episodes: chronic.episodes + [
                SleepEpisode(start: wake.addingTimeInterval(3_600), end: wake.addingTimeInterval(7_200)),
                SleepEpisode(start: wake.addingTimeInterval(-50 * 3_600), end: wake.addingTimeInterval(-50 * 3_600)),
                SleepEpisode(start: wake.addingTimeInterval(-40 * 3_600), end: wake.addingTimeInterval(-41 * 3_600)),
            ],
            wakeTime: wake, habitualWakeSecondsOfDay: 7 * 3_600, lastWorkoutEnd: nil, timezoneOffset: GoldenDay.offset, usesSteadyStateStart: false
        )
        #expect(SleepDebtTerm.debtHours(inputs: noisy) == SleepDebtTerm.debtHours(inputs: chronic))
    }

    @Test("只晚睡一晚不记债（最近一段留给 S₀，规格 10.3 的 5 h / 7 h / 3 h 算例不变）；连续两晚才记")
    func onlyRepeatedShortNightsCount() {
        for hours in [3.0, 5, 6, 7] {
            #expect(SleepDebtTerm.debtHours(inputs: GoldenDay.inputs(lastNightHours: hours)) == 0, "只有昨夜 \(hours) h")
        }
        // 前天也晚睡（前天醒 18 h，结束在起床前 30 h）：记 2 h × e^(−30/168)。
        let twice = GoldenDay.inputs(lastNightHours: 6, earlierNightHours: 6, nights: 3)
        #expect(isApproximatelyEqual(SleepDebtTerm.debtHours(inputs: twice), 2 * exp(-30 / Self.hoursPerTau), tolerance: 1e-12))
        #expect(SleepDebtTerm.wakeSegments(episodes: twice.episodes, before: twice.wakeTime).count == 2)
    }

    @Test("小睡把清醒段切开（与 S 过程一致）；重叠的段合并；输入顺序不影响结果（逐位）")
    func napsSplitAndOrderIsIrrelevant() {
        // 前天醒 18 h（前夜 01:00–07:00、前天 07:00 起），超出 2 h；前天 14:00 小睡 30 分钟 → 7 h + 10.5 h，不记债。
        let late = GoldenDay.inputs(lastNightHours: 8, earlierNightHours: 6, nights: 3)
        #expect(isApproximatelyEqual(SleepDebtTerm.debtHours(inputs: late), 2 * exp(-30 / Self.hoursPerTau), tolerance: 1e-12))
        let nap = SleepEpisode(start: GoldenDay.at(day: -2, hour: 14), end: GoldenDay.at(day: -2, hour: 14.5))
        #expect(SleepDebtTerm.debtHours(inputs: GoldenDay.inputs(lastNightHours: 8, earlierNightHours: 6, nights: 3, nap: nap)) == 0)
        // 重叠：主睡眠里夹着一段（WHOOP 的重复记录）不产生清醒段。
        let chronic = GoldenDay.inputs(lastNightHours: 6, earlierNightHours: 6, nights: 15)
        let covered = SleepEpisode(start: GoldenDay.at(day: -3, hour: 2), end: GoldenDay.at(day: -3, hour: 4))
        let withCovered = ForecastInputs(
            episodes: chronic.episodes + [covered], wakeTime: chronic.wakeTime, habitualWakeSecondsOfDay: chronic.habitualWakeSecondsOfDay,
            lastWorkoutEnd: nil, timezoneOffset: chronic.timezoneOffset, usesSteadyStateStart: false
        )
        let base = SleepDebtTerm.debtHours(inputs: chronic)
        #expect(SleepDebtTerm.debtHours(inputs: withCovered).bitPattern == base.bitPattern)
        let reversed = ForecastInputs(
            episodes: chronic.episodes.reversed(), wakeTime: chronic.wakeTime, habitualWakeSecondsOfDay: chronic.habitualWakeSecondsOfDay,
            lastWorkoutEnd: nil, timezoneOffset: chronic.timezoneOffset, usesSteadyStateStart: false
        )
        #expect(SleepDebtTerm.debtHours(inputs: reversed).bitPattern == base.bitPattern)
        #expect(SleepDebtTerm.wakeSegments(episodes: chronic.episodes, before: chronic.wakeTime).count == 14)
    }

    @Test("κ = 0 时 D 项恰为 0；κ 翻倍 D 项翻倍")
    func kappaScales() {
        let chronic = GoldenDay.inputs(lastNightHours: 6, earlierNightHours: 6, nights: 15)
        var off = p
        off.sleepDebtKappa = 0
        #expect(SleepDebtTerm.resistance(inputs: chronic, parameters: off) == 0)
        var doubled = p
        doubled.sleepDebtKappa = 0.012
        #expect(SleepDebtTerm.resistance(inputs: chronic, parameters: doubled) == 2 * SleepDebtTerm.resistance(inputs: chronic, parameters: p))
    }
}

/// SceneEngine 3.5.0 与 3.4.0 在改动触及不到的输入上逐位相同（计划 Global Constraints「引擎版本纪律」；T26 测试清单末条）。
///
/// 指纹 = FNV-1a 64（S₀ 与当日 05:00–30:00 每 5 分钟 R 的位模式、时刻表每个转换的时刻位模式与档位），**在 3.4.0 的代码上**
///（main `3825b19`，改动之前）逐场景算出记下。场景：无运动、每段清醒 ≤ 16 h（稳态 8 h 与更长的睡眠、晚起、小睡、缺记录、稳态起点）。
/// `napNotYetKnown` (added in 3.8.0, LP1) reuses the 3.4.0 golden hash: a same-day nap not yet available at issue time must leave the
/// golden day bitwise unchanged. No fingerprint pins a qualifying nap; `DaytimeSleepTests` checks that path structurally.
@Suite("SceneEngine 3.5.0 在无锻炼、稳态睡眠下与 3.4.0 逐位相同")
struct ForecastVersionParityTests {

    static func fingerprint(_ inputs: ForecastInputs, parameters: ForecastParameters = .initial) -> (hash: UInt64, transitions: Int) {
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: parameters)
        var bits: [UInt64] = [s0.bitPattern]
        for k in 0...(25 * 12) {
            let t = GoldenDay.at(day: 0, hour: 5).addingTimeInterval(Double(k) * 300)
            bits.append(TwoProcessModel.resistance(at: t, inputs: inputs, s0: s0, parameters: parameters).bitPattern)
        }
        let timeline = GoldenDay.timeline(inputs, fromHour: 5, toHour: 30, parameters: parameters)
        for transition in timeline {
            bits.append(transition.at.timeIntervalSince1970.bitPattern)
            bits.append(UInt64(transition.weather.rank))
        }
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for value in bits {
            for shift in stride(from: 0, to: 64, by: 8) {
                hash ^= (value >> UInt64(shift)) & 0xff
                hash &*= 0x100_0000_01b3
            }
        }
        return (hash, timeline.count)
    }

    /// 3.4.0 上记下的指纹。
    ///
    /// TS-4 (1 November 2026): each hash is the macOS value recorded on 3.4.0, which stays the authority, with the glibc value
    /// beside it (`PlatformFingerprint`): R goes through `exp`, which glibc rounds differently in the last place. The Linux value
    /// was computed on Linux from the 3.9.0 source, whose macOS values are these, and only guards the Linux check. The weather
    /// timelines these hashes feed are pinned once for both platforms (`weatherTimelinesArePlatformIndependent`).
    static let recorded: [(name: String, inputs: ForecastInputs, hash: UInt64, transitions: Int)] = [
        ("golden", GoldenDay.inputs(), PlatformFingerprint.expected(macOS: 0x7c6e_1da7_82c6_2ee3, linux: 0x0108_8d99_a86e_3940), 5),
        ("golden14", GoldenDay.inputs(nights: 14), PlatformFingerprint.expected(macOS: 0x26df_5eeb_df78_7f35, linux: 0x2fdb_1331_df9c_239e), 5),
        ("sleep9", GoldenDay.inputs(lastNightHours: 9), PlatformFingerprint.expected(macOS: 0x30ea_51c8_03c1_44d8, linux: 0xbb57_8d86_fcfa_b17f), 7),
        ("late9", GoldenDay.inputs(wakeHour: 9, habitualWakeHour: 7), PlatformFingerprint.expected(macOS: 0xc4bf_ab63_6a0a_a1f6, linux: 0x2a47_a2aa_f925_8e25), 5),
        ("nap", GoldenDay.inputs(nap: SleepEpisode(start: GoldenDay.at(day: -1, hour: 14), end: GoldenDay.at(day: -1, hour: 15))), PlatformFingerprint.expected(macOS: 0x7930_f03d_c2a0_5a03, linux: 0x0f28_1950_e2ce_6d41), 7),
        ("skip", GoldenDay.inputs(skippingNightEndingOnDay: -3), PlatformFingerprint.expected(macOS: 0x7c6e_1da7_82c6_2ee3, linux: 0x0108_8d99_a86e_3940), 5),
        ("steadyStart", GoldenDay.inputs(lastNightHours: 3, usesSteadyStateStart: true), PlatformFingerprint.expected(macOS: 0x75b1_4c10_3e4e_c49e, linux: 0x66f7_526f_81e3_4d54), 5),
        // SceneEngine 3.8.0 (LP1): a same-day nap not yet available at issue time must leave the golden day unchanged.
        ("napNotYetKnown", DaytimeSleepTests.with(GoldenDay.inputs(), ObservedDaytimeSleep(
            issuedAt: GoldenDay.at(day: 0, hour: 14.75),
            episodes: [ObservedSleepEpisode(
                start: GoldenDay.at(day: 0, hour: 14), end: GoldenDay.at(day: 0, hour: 14.5), availableAt: GoldenDay.at(day: 0, hour: 15)
            )]
        )), PlatformFingerprint.expected(macOS: 0x7c6e_1da7_82c6_2ee3, linux: 0x0108_8d99_a86e_3940), 5),
    ]

    /// The weather timeline (05:00–30:00 on the 5-minute grid) of each recorded scenario, the decision the hashes above feed:
    /// the sky the picture and the widget show. It holds no double, so one value holds on every platform (TS-4). On the Linux
    /// run the smallest distance of R from the rain thresholds θ ± h on these grids is 7.9e-7 (golden), far above a last-place
    /// difference, and moving every libm result by one ULP changed the hashes but no timeline (`docs/progress.md`, TS-4). If the
    /// two libms ever move a weather change, this fails on both platforms.
    static let weatherTimelines: [String: String] = [
        "golden": "5:00 rain, 6:45 cloudy, 6:50 clear, 11:25 cloudy, 20:00 rain",
        "golden14": "5:00 rain, 6:45 cloudy, 6:50 clear, 11:25 cloudy, 20:00 rain",
        "sleep9": "5:00 rain, 6:20 cloudy, 6:25 clear, 12:05 cloudy, 16:35 clear, 17:40 cloudy, 20:15 rain",
        "late9": "5:00 rain, 6:45 cloudy, 6:50 clear, 18:45 cloudy, 20:50 rain",
        "nap": "5:00 rain, 6:30 cloudy, 6:35 clear, 11:40 cloudy, 17:05 clear, 17:25 cloudy, 20:05 rain",
        "skip": "5:00 rain, 6:45 cloudy, 6:50 clear, 11:25 cloudy, 20:00 rain",
        "steadyStart": "5:00 rain, 6:40 cloudy, 6:45 clear, 11:25 cloudy, 20:05 rain",
        "napNotYetKnown": "5:00 rain, 6:45 cloudy, 6:50 clear, 11:25 cloudy, 20:00 rain",
    ]

    /// `h:mm weather` per transition, the clock time counted from day 0's local midnight (past 24:00 the next day continues).
    static func weatherTimeline(_ inputs: ForecastInputs) -> String {
        GoldenDay.timeline(inputs, fromHour: 5, toHour: 30).map { transition -> String in
            let minutes = Int(transition.at.timeIntervalSince(GoldenDay.day0) / 60)
            let minute = minutes % 60
            return "\(minutes / 60):\(minute < 10 ? "0" : "")\(minute) \(transition.weather.rawValue)"
        }.joined(separator: ", ")
    }

    @Test("TS-4: the eight scenarios' weather timelines equal one pinned value on every platform")
    func weatherTimelinesArePlatformIndependent() {
        #expect(Set(Self.weatherTimelines.keys) == Set(Self.recorded.map(\.name)))
        for scenario in Self.recorded {
            let timeline = Self.weatherTimeline(scenario.inputs)
            #expect(timeline == Self.weatherTimelines[scenario.name], "\(scenario.name)")
            #expect(timeline.components(separatedBy: ", ").count == scenario.transitions, "\(scenario.name)")
        }
    }

    @Test("八个场景的 R 与时刻表指纹与 3.4.0 相同；一般锻炼（E₀ 初值 0）等同没有运动")
    func matchesRecordedFingerprints() {
        #expect(
            SceneEngine.version.compare("3.5.0", options: .numeric) != .orderedAscending,
            "3.6.0 只加跨时区的相位过渡，这八个场景都没有跨时区；3.7.0 changes only which labels calibrate and score; 3.8.0 only adds known daytime sleep, none qualifies here; 3.10.0 changes only the sketch flags"
        )
        for scenario in Self.recorded {
            let now = Self.fingerprint(scenario.inputs)
            #expect(now.hash == scenario.hash, "\(scenario.name)：0x\(String(now.hash, radix: 16))")
            #expect(now.transitions == scenario.transitions, "\(scenario.name)")
            #expect(SleepDebtTerm.debtHours(inputs: scenario.inputs) == 0, "\(scenario.name) 没有超过 16 h 的清醒")
        }
        // 一般锻炼（含没有类别的旧标签）在初值下与没有运动逐位相同。
        let golden = Self.recorded[0]
        for intensity in [WorkoutIntensity.general, nil] {
            let exercised = GoldenDay.inputs(workoutEnd: GoldenDay.at(day: 0, hour: 9), workoutIntensity: intensity)
            #expect(Self.fingerprint(exercised).hash == golden.hash)
        }
    }
}
