import Foundation
import VitalsCore

/// 月经周期模型（阶段 7 Task 12，规格 5.1 / 7.1；审计第 3 项；缺陷 6、12；裁定 R-P7-17、R-P7-18、R-P7-M1…M4）。锚定相位规则
///（`MenstrualTuning.PhaseRule.anchoredCycle`）用它取代 `MenstrualAnchor` 按周期长取模、黄体 = 周期后半的旧口径；该规则两次预注册都未采纳
///（裁定 R-P7-M12），生产仍走 `.legacyModulo`（引擎读 `snapshot.anchor`）。
///
/// 输入只有三样（进 `EngineSnapshot.cycleModel`，`Codable` 只编码它们）：经期起点（当地日零点，`HealthKitSource.menstrualPeriodStarts`
/// 的合并口径）、档案周期长（`UserProfile.menstrualCycleLengthDays`，已登记周期不足时的后备）、生殖健康区间读没读到（`ReproductiveStatusCoverage`）。
///
/// # 相位（R-P7-17）
///
/// 一夜 n 的相位**只看不晚于 n 的起点**（as-of，裁定 R-P7-M1）：最近一次开始 s_k ≤ n，d = n − s_k（整天）；周期长 L 取起点 s_0…s_k 之间最近
/// 6 个已登记周期（相邻间隔落在 20–45 天）的中位（≥ 3 个；否则档案周期长，或按门控规则判为未知）；预测下次 P = s_k + round(L)。
/// - d > 60 → `unknown(.stale)`；
/// - d < round(L) − 13 → `follicular(day: d)`；
/// - round(L) − 13 ≤ d < round(L) + 7 → `luteal(daysToNext: round(L) − d)`（黄体窗 13 夜 + 超期第 1–7 天，**不取模**，缺陷 6）；
/// - 之后 → `unknown(.overdue)`。
/// as-of 让晚登记只改动登记的那次开始及以后的夜——`EngineService` 从它之前的检查点续跑即可（R-P7-21），也让实时判定的黄体夜与事后
/// 全量重放的一致（不用事后才知道的下次开始改写过去的实时相位；事后知道的只用在相位偏移的估计里，见 `PhaseOffsets`）。
///
/// # 门控（R-P7-18；Q2 未获批时见 R-P7-G1、R-P7-M3）
///
/// `available`：妊娠 / 哺乳区间内及结束后 84 天、激素避孕区间内 → `suppressed`；宫内节育器区间内而已登记周期 < 3 或 CV ≥ 20% → `suppressed(.irregularIntrauterine)`。
/// `unavailable`（现在的生产值）：宫内节育器规则对所有人——已登记周期 < 3 → `unknown(.fewLoggedCycles)`、CV ≥ 20% → `unknown(.irregularCycles)`。
///
/// # 日与时区
///
/// 起点与夜锚点都是当地日零点（各自当时的时区），两个日子相隔的天数取 `(a − b) / 86400` 四舍五入（跨时区与夏令时差几小时不影响整天数）。
/// 一行的夜锚点由 `nightDate(of:)` 按行自己的固定时区偏移算，与 `FeatureRow.nightAnchorDate(calendar: .deterministic(offset:))` 逐位相同
///（`CycleModelTests` 钉住），但不建 `Calendar`（每夜都要算，回放里一天几千次）。
public struct CycleModel: Sendable, Codable {
    /// 经期起点（当地日零点），升序、去重。
    public let periodStarts: [Date]
    /// 档案周期长（天）：已读到生殖区间且已登记周期 < 3 个时的周期长；nil = 档案没有。
    public let fallbackCycleLengthDays: Double?
    public let reproductiveStatus: ReproductiveStatusCoverage

    /// 第 k 个起点处的 as-of 统计：起点 0…k 之间最近 6 个已登记周期（派生，不编码）。
    private let statistics: [CycleStatistics]

    private typealias M = EngineParameters.Menstrual
    private static let secondsPerDay: TimeInterval = 86_400

    public init(
        periodStarts: [Date], fallbackCycleLengthDays: Double?, reproductiveStatus: ReproductiveStatusCoverage = .unavailable
    ) {
        let sorted = Array(Set(periodStarts)).sorted()
        self.periodStarts = sorted
        self.fallbackCycleLengthDays = fallbackCycleLengthDays
        self.reproductiveStatus = reproductiveStatus
        self.statistics = Self.statistics(for: sorted)
    }

    /// 旧锚点的输入（起点 + 档案周期长）按新规则解读；生殖区间视为没读到。
    public init(legacy anchor: MenstrualAnchor) {
        self.init(
            periodStarts: anchor.periodStarts,
            fallbackCycleLengthDays: anchor.cycleLengthDays.isFinite && anchor.cycleLengthDays > 0 ? anchor.cycleLengthDays : nil
        )
    }

    /// 同一组输入按 ModelEngine 2.12.0 的旧口径（`MenstrualAnchor`：取模、周期后半为黄体）。档案周期长缺失时锚点的相位恒为 nil。
    public var legacyAnchor: MenstrualAnchor {
        MenstrualAnchor(periodStarts: periodStarts, cycleLengthDays: fallbackCycleLengthDays ?? 0)
    }

    /// 读到的生殖健康区间（R-P7-18 的门控表；`unavailable` 为空）。
    public var gates: [ReproductiveStatusInterval] { reproductiveStatus.intervals }

    /// 全部已登记周期的长度（相邻起点间隔落在 20–45 天的），天，按时间顺序。
    public var loggedCycleLengths: [Double] {
        zip(periodStarts, periodStarts.dropFirst()).compactMap { previous, next in
            let length = Self.days(from: previous, to: next)
            return M.loggedCycleLengthRange.contains(length) ? Double(length) : nil
        }
    }

    /// 全部已登记周期长的中位（≥ 3 个才有）；只作展示与 `UserProfileBuilder` 对照，相位用 as-of 的最近 6 个（R-P7-M2）。
    public var medianCycleLength: Double? {
        let lengths = loggedCycleLengths
        guard lengths.count >= M.minimumLoggedCycles else { return nil }
        return DeterministicStats.median(lengths)
    }

    // MARK: - 相位

    /// 一行的相位（夜锚点 = `nightDate(of:)`）。
    public func phase(atNight row: FeatureRow) -> MenstrualPhase {
        resolve(at: Self.nightDate(of: row)).phase
    }

    /// 当地日零点 `night` 那一夜的相位。
    public func phase(at night: Date) -> MenstrualPhase {
        resolve(at: night).phase
    }

    /// 回归 Fourier 的相位角（R-P7-20）：卵泡与黄体夜为 2π · min(d, round(L) − 1) / round(L)（超期的夜停在最后一个黄体夜的角度），
    /// 未知与门控为 nil（该夜 Fourier 块 F = 0）。
    public func phaseAngle(at night: Date) -> Double? {
        resolve(at: night).angle
    }

    public func phaseAngle(atNight row: FeatureRow) -> Double? {
        resolve(at: Self.nightDate(of: row)).angle
    }

    /// 引擎从这一夜读到的全部东西（相位与角度）。两个模型对某一夜给出相同的 `nightState`，引擎在这一夜的输入就相同
    ///（`EngineService` 的最早受影响夜按它比，R-P7-21）。
    public func nightState(at night: Date) -> CycleNightState {
        let resolved = resolve(at: night)
        return CycleNightState(phase: resolved.phase, angle: resolved.angle)
    }

    public func nightState(atNight row: FeatureRow) -> CycleNightState {
        nightState(at: Self.nightDate(of: row))
    }

    /// 这一夜落在妊娠 / 哺乳 / 产后的门控里：睡眠 RHR 与 ln rMSSD 的长期层不评估（R-P7-18）；身体年龄 RHR 项标灰的读取方也用它。
    public func isPregnancyRelatedGate(at night: Date) -> Bool {
        if case .suppressed(let gate) = resolve(at: night).phase { return gate.isPregnancyRelated }
        return false
    }

    // MARK: - 已完成周期（相位偏移用）

    /// 一个已完成的周期：起点与下次起点（当地日零点），长度落在 20–45 天。
    public struct CompletedCycle: Sendable, Equatable {
        public let start: Date
        public let nextStart: Date
    }

    /// 下次起点不晚于 `latest`（当地日零点）的已完成周期，按时间顺序；长度越界（漏登 / 误登）与起点落在门控里的周期不算。
    public func completedCycles(nextStartOnOrBefore latest: Date) -> [CompletedCycle] {
        var cycles: [CompletedCycle] = []
        for (index, start) in periodStarts.enumerated() where index + 1 < periodStarts.count {
            let next = periodStarts[index + 1]
            guard Self.days(from: next, to: latest) >= 0 else { break }
            let length = Self.days(from: start, to: next)
            guard M.loggedCycleLengthRange.contains(length) else { continue }
            if case .suppressed = phase(at: start) { continue }
            cycles.append(CompletedCycle(start: start, nextStart: next))
        }
        return cycles
    }

    // MARK: - 日

    /// 一行的夜锚点：`cycleStart − 12 h` 在行自己的固定时区偏移下所在当地日的零点——与
    /// `row.nightAnchorDate(calendar: .deterministic(offset: row.timezoneOffset))` 逐位相同（固定偏移没有夏令时，每个当地日恰好 86400 秒）。
    public static func nightDate(of row: FeatureRow) -> Date {
        // 12 小时 = `FeatureRow.nightAnchorInstant` 的「cycleStart − 12 h」（R-1-13 规则 4）。
        let local = row.cycleStart.timeIntervalSince1970 - 12 * 3600 + row.timezoneOffset
        let day = (local / secondsPerDay).rounded(.down)
        return Date(timeIntervalSince1970: day * secondsPerDay - row.timezoneOffset)
    }

    /// 两个当地日零点相隔的整天数（b − a），四舍五入吸收时区与夏令时的几小时差。
    public static func days(from a: Date, to b: Date) -> Int {
        Int((b.timeIntervalSince(a) / secondsPerDay).rounded())
    }

    // MARK: - 私有

    private struct CycleStatistics: Sendable {
        /// 起点 0…k 之间最近 6 个已登记周期的个数（≤ 6）。
        let count: Int
        let median: Double?
        /// 样本 SD / 均值；个数 < 2 为 nil。
        let coefficientOfVariation: Double?
    }

    private struct Resolved {
        let phase: MenstrualPhase
        let angle: Double?
    }

    private static func statistics(for starts: [Date]) -> [CycleStatistics] {
        var lengths: [Double] = []
        var result: [CycleStatistics] = []
        result.reserveCapacity(starts.count)
        for (index, start) in starts.enumerated() {
            if index > 0 {
                let length = days(from: starts[index - 1], to: start)
                if M.loggedCycleLengthRange.contains(length) {
                    lengths.append(Double(length))
                }
            }
            let recent = Array(lengths.suffix(M.recentCyclesForStatistics))
            let median = DeterministicStats.median(recent)
            var cv: Double?
            if recent.count >= 2, let mean = DeterministicStats.mean(recent), mean > 0,
               let sd = DeterministicStats.sampleSD(recent, mean: mean) {
                cv = sd / mean
            }
            result.append(CycleStatistics(count: recent.count, median: median, coefficientOfVariation: cv))
        }
        return result
    }

    /// 最后一个不晚于 `night` 的起点下标（相隔天数 ≥ 0，即起点 ≤ night + 12 h）；没有为 nil。
    private func latestStartIndex(onOrBefore night: Date) -> Int? {
        let limit = night.addingTimeInterval(Self.secondsPerDay / 2)
        var low = 0
        var high = periodStarts.count
        while low < high {
            let middle = (low + high) / 2
            if periodStarts[middle] <= limit {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low > 0 ? low - 1 : nil
    }

    private func resolve(at night: Date) -> Resolved {
        let intervals = reproductiveStatus.intervals
        // 门控（R-P7-18）：妊娠 > 哺乳 > 产后 > 激素避孕；宫内节育器要看规律性，放到有了统计量之后。
        if let gate = Self.statusGate(at: night, intervals: intervals) {
            return Resolved(phase: .suppressed(gate), angle: nil)
        }
        guard let k = latestStartIndex(onOrBefore: night) else {
            return Resolved(phase: .unknown(.noPeriodStart), angle: nil)
        }
        let day = Self.days(from: periodStarts[k], to: night)
        guard day <= M.staleAnchorDays else {
            return Resolved(phase: .unknown(.stale), angle: nil)
        }
        let stats = statistics[k]
        let isRegular = stats.count >= M.minimumLoggedCycles
            && (stats.coefficientOfVariation.map { $0 < M.regularCycleMaximumCV } ?? false)
        let length: Double
        switch reproductiveStatus {
        case .unavailable:
            // Q2 未获批：宫内节育器规则对所有人（R-P7-G1、R-P7-M3）。
            guard stats.count >= M.minimumLoggedCycles else { return Resolved(phase: .unknown(.fewLoggedCycles), angle: nil) }
            guard isRegular, let median = stats.median else { return Resolved(phase: .unknown(.irregularCycles), angle: nil) }
            length = median
        case .available:
            let onIntrauterine = intervals.contains { $0.kind == .contraceptionIntrauterine && $0.contains(night) }
            if onIntrauterine && !isRegular {
                return Resolved(phase: .suppressed(.irregularIntrauterine), angle: nil)
            }
            if stats.count >= M.minimumLoggedCycles, let median = stats.median {
                length = median
            } else if let fallback = fallbackCycleLengthDays, fallback.isFinite, fallback > 0 {
                length = fallback
            } else {
                return Resolved(phase: .unknown(.noCycleLength), angle: nil)
            }
        }
        let predicted = Int(length.rounded())
        guard predicted > M.lutealWindowNights else { return Resolved(phase: .unknown(.noCycleLength), angle: nil) }
        let phase: MenstrualPhase
        if day < predicted - M.lutealWindowNights {
            phase = .follicular(day: day)
        } else if day < predicted + M.overdueLutealNights {
            phase = .luteal(daysToNext: predicted - day)
        } else {
            return Resolved(phase: .unknown(.overdue), angle: nil)
        }
        let position = Double(min(day, predicted - 1)) / Double(predicted)
        return Resolved(phase: phase, angle: 2 * Double.pi * position)
    }

    /// 区间门控（不含宫内节育器的规律性，那要看统计量）。同一夜落在几个区间里时按妊娠、哺乳、产后、激素避孕的次序取第一个。
    private static func statusGate(at night: Date, intervals: [ReproductiveStatusInterval]) -> ReproductiveGate? {
        guard !intervals.isEmpty else { return nil }
        if intervals.contains(where: { $0.kind == .pregnancy && $0.contains(night) }) { return .pregnancy }
        if intervals.contains(where: { $0.kind == .lactation && $0.contains(night) }) { return .lactation }
        let postpartum = intervals.contains { interval in
            guard interval.kind == .pregnancy || interval.kind == .lactation, let end = interval.end, night >= end else { return false }
            return days(from: end, to: night) < M.postpartumDays
        }
        if postpartum { return .postpartum }
        if intervals.contains(where: { $0.kind.isHormonalContraception && $0.contains(night) }) { return .hormonalContraception }
        return nil
    }
}

// MARK: - 相等与编码：只看三样输入（统计量由它们派生）

extension CycleModel: Hashable {
    public static func == (lhs: CycleModel, rhs: CycleModel) -> Bool {
        lhs.periodStarts == rhs.periodStarts
            && lhs.fallbackCycleLengthDays == rhs.fallbackCycleLengthDays
            && lhs.reproductiveStatus == rhs.reproductiveStatus
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(periodStarts)
        hasher.combine(fallbackCycleLengthDays)
        hasher.combine(reproductiveStatus)
    }
}

extension CycleModel {
    private enum CodingKeys: String, CodingKey {
        case periodStarts, fallbackCycleLengthDays, reproductiveStatus
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            periodStarts: try container.decode([Date].self, forKey: .periodStarts),
            fallbackCycleLengthDays: try container.decodeIfPresent(Double.self, forKey: .fallbackCycleLengthDays),
            reproductiveStatus: try container.decode(ReproductiveStatusCoverage.self, forKey: .reproductiveStatus)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(periodStarts, forKey: .periodStarts)
        try container.encodeIfPresent(fallbackCycleLengthDays, forKey: .fallbackCycleLengthDays)
        try container.encode(reproductiveStatus, forKey: .reproductiveStatus)
    }
}
