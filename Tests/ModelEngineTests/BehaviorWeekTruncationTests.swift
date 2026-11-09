import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 行为层周分组的两处优化与原算法逐位相同：
/// - `WeekLookup` 的周区间缓存（`weeklyStatistics`）== 逐行 `isoWeekIndex(of: calendarAnchor)` 的原分组；
/// - `latestWeeklyStatistics(rows:before:t)`（往回扫定起点，只分组最近几个合格周）== 原分组 `rows[0..<t]` 后取 `suffix(windowWeeks)`。
/// 参照实现（`referenceWeekly`）是改动前 `weeklyMeans` / `sleepMidpointSDByWeek` 的逐行算法，原样抄在这里当判官。
@Suite("行为层周分组：截断版 == 全量版、区间缓存 == 逐行日历")
struct BehaviorWeekTruncationTests {

    // MARK: - 参照实现（改动前的逐行算法）

    private typealias Channel = BehaviorTrendTest.WeeklyChannel

    /// 逐行按原式取周：白天特征 `isoWeekIndex(of: sleepEnd ?? cycleStart)`，夜间特征与中点 `isoWeekIndex(of: nightAnchorDate)`。
    private static func referenceWeekIndex(row: FeatureRow, channel: Channel, calendar: Calendar) -> Int? {
        switch channel {
        case .mean(let key):
            BehaviorTrendTest.isoWeekIndex(
                of: BehaviorTrendTest.calendarAnchor(for: key, row: row, calendar: calendar), calendar: calendar
            )
        case .sleepMidpointSD:
            BehaviorTrendTest.isoWeekIndex(of: row.nightAnchorDate(calendar: calendar), calendar: calendar)
        }
    }

    /// 改动前的分组与周统计量，逐字对应原 `weeklyMeans` / `sleepMidpointSDByWeek`。`keys[i]` 是第 i 行的原式周序号。
    private static func referenceWeekly(
        rows: ArraySlice<FeatureRow>, keys: [Int?], channel: Channel
    ) -> [WeeklyMean] {
        var buckets: [Int: [Double]] = [:]
        for index in rows.indices {
            let row = rows[index]
            let sample: Double?
            switch channel {
            case .mean(let key):
                sample = FeatureFilter.observationValue(key: key, row: row).flatMap { $0.isFinite ? $0 : nil }
            case .sleepMidpointSD:
                sample = BehaviorTrendTest.foldedSleepMidpoint(row: row)
            }
            guard let value = sample, let week = keys[index] else { continue }
            buckets[week, default: []].append(value)
        }
        return buckets.keys.sorted().compactMap { index -> WeeklyMean? in
            guard let values = buckets[index] else { return nil }
            let n = values.count
            switch channel {
            case .mean:
                guard n >= EngineParameters.Behavior.minimumDaysPerWeek,
                      let mean = DeterministicStats.mean(values),
                      let sd = DeterministicStats.sampleSD(values) else { return nil }
                return WeeklyMean(weekIndex: index, value: mean, sampleCount: n, standardError: sd / Double(n).squareRoot())
            case .sleepMidpointSD:
                guard n >= EngineParameters.Behavior.minimumDaysPerWeek,
                      let sd = DeterministicStats.sampleSD(values) else { return nil }
                let standardError = sd / (2 * Double(n - 1)).squareRoot()
                return WeeklyMean(weekIndex: index, value: sd, sampleCount: n, standardError: standardError)
            }
        }
    }

    private static let channels: [Channel] = [.mean(.steps), .sleepMidpointSD, .mean(.lnRMSSD), .mean(.standHours)]

    private static func practicalThreshold(_ channel: Channel) -> (key: FeatureKey, threshold: Double) {
        switch channel {
        case .mean(let key): (key, key == .steps ? EngineParameters.Behavior.stepsPracticalThreshold : 0)
        case .sleepMidpointSD: (.sleepOnsetShift, EngineParameters.Behavior.sleepMidpointSDPracticalThreshold)
        }
    }

    /// 对每个 t ∈ 0...rows.count、每个通道，按 runner 的做法用 `rows[t]`（t == count 时用最后一行）的时区建日历，比较：
    /// 区间缓存分组 == 参照分组；截断版 == 参照分组的 suffix(windowWeeks)；两者喂 `evaluate` 结果相同。
    /// 返回 (截断发生次数, 退回全量次数)，供调用方断言两条路径都走到了。
    private func assertTruncationMatchesReference(_ rows: [FeatureRow]) -> (truncated: Int, fullScan: Int) {
        var referenceKeys: [String: [Int?]] = [:]
        // One prefix-anchor cache per channel for the whole sequence, as `EngineRunContext` keeps them for a run (E14).
        var anchors: [String: BehaviorTrendTest.PrefixAnchors] = [:]
        var truncated = 0
        var fullScan = 0
        for t in 0...rows.count {
            guard let offsetRow = rows.isEmpty ? nil : rows[min(t, rows.count - 1)] else { continue }
            let calendar = Calendar.deterministic(offset: offsetRow.timezoneOffset)
            for channel in Self.channels {
                let cacheKey = "\(offsetRow.timezoneOffset)|\(channel)"
                if referenceKeys[cacheKey] == nil {
                    referenceKeys[cacheKey] = rows.map { Self.referenceWeekIndex(row: $0, channel: channel, calendar: calendar) }
                }
                let keys = referenceKeys[cacheKey] ?? []
                let reference = Self.referenceWeekly(rows: rows[0..<t], keys: keys, channel: channel)
                let label = Comment(rawValue: "t = \(t)，通道 \(channel)")

                #expect(BehaviorTrendTest.weeklyStatistics(rows[0..<t], channel: channel, calendar: calendar) == reference, label)

                let latest = BehaviorTrendTest.latestWeeklyStatistics(rows: rows, before: t, channel: channel, calendar: calendar)
                #expect(latest == Array(reference.suffix(EngineParameters.Behavior.windowWeeks)), label)

                let (key, threshold) = Self.practicalThreshold(channel)
                #expect(
                    BehaviorTrendTest.evaluate(key: key, weekly: latest, practicalThreshold: threshold)
                        == BehaviorTrendTest.evaluate(key: key, weekly: reference, practicalThreshold: threshold),
                    label
                )

                let start = BehaviorTrendTest.truncationStart(rows: rows, before: t, channel: channel, calendar: calendar)
                var cache = anchors["\(channel)"] ?? BehaviorTrendTest.PrefixAnchors(channel: channel)
                #expect(
                    BehaviorTrendTest.truncationStart(rows: rows, before: t, channel: channel, calendar: calendar, anchors: &cache) == start,
                    label
                )
                #expect(
                    BehaviorTrendTest.latestWeeklyStatistics(rows: rows, before: t, channel: channel, calendar: calendar, anchors: &cache)
                        == latest,
                    label
                )
                anchors["\(channel)"] = cache
                if start > 0 {
                    truncated += 1
                } else if reference.count > EngineParameters.Behavior.windowWeeks {
                    fullScan += 1
                }
            }
        }
        return (truncated, fullScan)
    }

    // MARK: - 夹具：不规则序列

    /// 不规则的一年多：跨 2026→2027 的 ISO 跨年周，时区每 9–40 天换一次（含 ±半小时、−9.5 h、+13 h），
    /// 入睡在当地 22:00–01:30（偶尔恰在当地正午 ±1 ms，让夜间锚点落在周界上），起床偶尔恰在当地零点 ±1 ms，
    /// 有整段缺失周（占位行）、稀疏周（只有 2–3 天有步数）、无主睡眠的夜（白天锚点退回 cycleStart）与亚秒时刻。
    private static func irregularRows(seed: UInt64, days: Int = 400) -> [FeatureRow] {
        var generator = SeededGenerator(seed: seed)
        let offsets: [TimeInterval] = [8 * 3600, -5 * 3600, 5.5 * 3600, -9.5 * 3600, 13 * 3600, 0, 9 * 3600, -3.5 * 3600]
        // 2026-10-01 00:00 UTC：往后 400 天跨过 ISO 2026-W53 / 2027-W01。
        let firstDayUTC: TimeInterval = 1_790_812_800
        var offset = offsets[0]
        var nextOffsetChange = 0
        var gapRemaining = 0
        var sparseRemaining = 0
        var rows: [FeatureRow] = []
        rows.reserveCapacity(days)
        for day in 0..<days {
            if day == nextOffsetChange {
                offset = offsets[Int(generator.nextUnitOpen() * Double(offsets.count))]
                nextOffsetChange = day + 9 + Int(generator.nextUnitOpen() * 32)
            }
            let localMidnight = firstDayUTC + TimeInterval(day) * 86_400 - offset
            let onsetShape = generator.nextUnitOpen()
            let onsetOffset: TimeInterval
            if onsetShape < 0.03 {
                onsetOffset = 12 * 3600                    // 夜间锚点恰为当地零点
            } else if onsetShape < 0.06 {
                onsetOffset = 12 * 3600 - 0.001            // 差 1 ms 落到前一天
            } else {
                onsetOffset = -2 * 3600 + generator.nextUnitOpen() * 3.5 * 3600 + 0.25
            }
            let cycleStart = Date(timeIntervalSince1970: localMidnight + onsetOffset)
            let id = CycleID("irregular-\(seed)-\(day)")

            if gapRemaining == 0, generator.nextUnitOpen() < 0.012 {
                gapRemaining = 7 + Int(generator.nextUnitOpen() * 9)
            }
            if gapRemaining > 0 {
                gapRemaining -= 1
                rows.append(FeatureRow.missing(cycleID: id, cycleStart: cycleStart, timezoneOffset: offset))
                continue
            }
            if sparseRemaining == 0, generator.nextUnitOpen() < 0.02 {
                sparseRemaining = 7
            }
            let sparse = sparseRemaining > 0
            if sparse { sparseRemaining -= 1 }

            let wakeShape = generator.nextUnitOpen()
            let sleepEnd: Date?
            if wakeShape < 0.05 {
                sleepEnd = nil
            } else if wakeShape < 0.08 {
                sleepEnd = Date(timeIntervalSince1970: localMidnight + 86_400)          // 恰为次日当地零点
            } else if wakeShape < 0.11 {
                sleepEnd = Date(timeIntervalSince1970: localMidnight + 86_400 - 0.001)
            } else {
                sleepEnd = cycleStart.addingTimeInterval(6 * 3600 + generator.nextUnitOpen() * 3 * 3600)
            }
            let stepsPresent = sparse ? generator.nextUnitOpen() < 0.35 : generator.nextUnitOpen() < 0.9
            let steps = stepsPresent ? 6000 + generator.nextUnitOpen() * 5000 - Double(day) * 2 : nil
            let lnRMSSD: Double? = generator.nextUnitOpen() < 0.85 ? 3.6 + generator.nextUnitOpen() * 0.8 : nil
            let standHours: Double? = generator.nextUnitOpen() < 0.8 ? 8 + generator.nextUnitOpen() * 6 : nil
            rows.append(FeatureRow(
                cycleID: id, cycleStart: cycleStart, timezoneOffset: offset, labels: [],
                lnRMSSD: lnRMSSD, sleepRHR: 52, spo2: 96, skinTemp: 33.2, isCalibrating: false, isScored: true,
                totalSleepTime: 7 * 3600, remTime: 90 * 60, slowWaveTime: 80 * 60, respiratoryRate: 14.5,
                sleepOnset: sleepEnd == nil ? nil : cycleStart, sleepEnd: sleepEnd, strain: 10,
                steps: steps, walkingSpeed: 1.25, vo2Max: nil, standHours: standHours
            ))
        }
        return rows
    }

    // MARK: - 性质测试

    @Test("多种子不规则序列（时区变化、缺失周、稀疏周、跨年、周界 ±1 ms）：每个 t、四个通道，截断版 == 全量版，区间缓存 == 逐行日历")
    func truncatedEqualsFullOnIrregularSeries() {
        var truncatedTotal = 0
        for seed: UInt64 in [3, 17, 2_026] {
            let (truncated, _) = assertTruncationMatchesReference(Self.irregularRows(seed: seed))
            truncatedTotal += truncated
        }
        // 截断路径确实走到了（否则这条测试什么也没钉住）
        #expect(truncatedTotal > 1_000)
    }

    @Test("行锚点不按时间排时退回全量：早期一行起床时刻落在很晚的合格周（前缀校验拦下）、近期几行起床时刻挪后让一个缺天的周凑够天数（往回扫的单调校验拦下），结果仍 == 全量版")
    func nonMonotoneAnchorsFallBackToFullScan() throws {
        var rows = Self.irregularRows(seed: 41, days: 300)
        // 前缀校验：第 20 行的起床时刻挪到第 263 行之后第一段连续 7 天有起床时刻与步数的中间那天——它的白天锚点落进很晚的
        // 一个合格周（该周至少 4 天有步数），只分组最近几周的行会漏掉它（步数取 50 000，漏掉必然改周均值）。
        let late = try #require((263..<290).first { center in
            (center - 3...center + 3).allSatisfy { rows[$0].steps != nil && rows[$0].sleepEnd != nil }
        })
        let lateWake = try #require(rows[late].sleepEnd)
        rows = rows.editing(20) { row in
            row.sleepEnd = lateWake
            row.sleepOnset = row.cycleStart
            row.steps = 50_000
        }
        let farFuture = assertTruncationMatchesReference(rows)
        #expect(farFuture.fullScan > 0)

        // 单调校验：规则 120 天序列（起床日周一切周，第 7k…7k+6 行一周）。第 10 周（第 63…69 行）只留第 69 行有步数，
        // 再把第 60…62 行（第 9 周）的起床时刻挪后 21 天（落进第 12 周）。往回扫时第 10 周那一段后面紧跟着这三行：
        // 不校验单调就会把它们算进第 10 周、凑够 4 天当成合格周，截断版比全量少一个合格周；校验在第 62 行处退回全量。
        var absorbed = makeSyntheticRows(days: 120, seed: 7)
        for index in 63...68 {
            absorbed = absorbed.editing(index) { $0.steps = nil }
        }
        for index in 60...62 {
            absorbed = absorbed.editing(index) { $0.sleepEnd = $0.sleepEnd?.addingTimeInterval(21 * 86_400) }
        }
        let monotone = assertTruncationMatchesReference(absorbed)
        #expect(monotone.fullScan > 0)
    }

    @Test("Prefix anchors (E14): the same Bool as walking the prefix, for every end and boundary, with NaN anchors and boundaries")
    func prefixAnchorsMatchTheWalk() {
        var rows = Self.irregularRows(seed: 5, days: 160)
        // A NaN anchor (a NaN cycle start, and so a NaN night anchor) at row 90, and rows without a sample.
        rows = rows.editing(90) { $0.cycleStart = Date(timeIntervalSinceReferenceDate: .nan) }
        let boundaries = rows.map(\.cycleStart) + [
            Date(timeIntervalSinceReferenceDate: .nan), Date.distantPast, Date.distantFuture,
            rows[40].cycleStart.addingTimeInterval(1), rows[40].cycleStart.addingTimeInterval(-1),
        ]
        var checked = 0
        for channel in Self.channels {
            var anchors = BehaviorTrendTest.PrefixAnchors(channel: channel)
            // Ends in a scrambled order: the cache extends only forward and must answer earlier ends too.
            let ends = Array(0...rows.count).sorted { ($0 * 37) % 161 < ($1 * 37) % 161 }
            for end in ends {
                for boundary in stride(from: 0, to: boundaries.count, by: 7).map({ boundaries[$0] }) + boundaries.suffix(5) {
                    let walk = BehaviorTrendTest.prefixPrecedes(boundary, rows: rows, before: end, channel: channel)
                    #expect(anchors.precede(boundary, rows: rows, before: end) == walk, "\(channel) end \(end)")
                    checked += 1
                }
            }
        }
        #expect(checked > 10_000)
    }

    @Test("规则序列上截断起点就是最近 8 个合格周的第一行：合成 120 天（周一切周）t = 119 的步数通道起点 = 63")
    func truncationStartOnRegularSeries() {
        let rows = makeSyntheticRows(days: 120, seed: 7)
        let calendar = Calendar.deterministic(offset: rows[119].timezoneOffset)
        // 起床日第 0 行是周一，d % 7 == 0 的行切周；rows[0..<119] 最后一个整周是第 112…118 行，连它共 8 周是第 63…118 行。
        #expect(BehaviorTrendTest.truncationStart(rows: rows, before: 119, channel: .mean(.steps), calendar: calendar) == 63)
        // 凑不满 8 个合格周：不截断
        #expect(BehaviorTrendTest.truncationStart(rows: rows, before: 50, channel: .mean(.steps), calendar: calendar) == 0)
    }
}
