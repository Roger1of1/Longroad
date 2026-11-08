import Foundation
import ModelEngine
import Storage
import VitalsCore

/// 按库重建报告要的全部历史，一次读齐（`DailyReportAssembler.rebuiltInputs`；`InsightsService` 升版后重算历史报告用，一次升版读一次）。
/// 全部周期、recovery、睡眠（主睡眠索引）、Apple 日聚合、结算行、每个周期最后一条 `engineRun` 的输出，以及 WHOOP 锻炼与 journal 标签。
public struct ReportHistory: Sendable {
    /// 按开始时刻升序。
    public let cycles: [CycleRecord]
    public let recoveries: [CycleID: RecoveryRecord]
    public let mainSleeps: MainSleepIndex
    public let appleDailies: [CycleID: AppleDailyRecord]
    /// 键是周期号的原始串（结算行的 `cycleID`）。
    public let settlements: [String: DailySettlementSnapshot]
    public let outputs: [CycleID: DailyEngineOutput]
    /// 库里的 WHOOP 锻炼（按开始升序）与导入的 journal 标签：「有点不对劲」的日常原因（阶段 7 Task 21）。
    public let workouts: [WhoopWorkoutRecord]
    public let journalTags: [ExportEnvelope.JournalTag]
    /// 只戴 Apple Watch 的夜：每个 `aw-` 周期当夜的 RMSSD 样本数（车道 I T35，报告的 HRV 质量，裁定 R-P7-I25）。
    public let appleHRVSampleCounts: [CycleID: Int]

    /// 每个周期最后一条 `engineRun` 的有效标签。
    public var labels: [CycleID: Set<ContextLabel>] { outputs.mapValues(\.labels) }

    public init(
        cycles: [CycleRecord], recoveries: [CycleID: RecoveryRecord], sleeps: [SleepRecord], appleDailies: [AppleDailyRecord],
        settlements: [DailySettlementSnapshot], outputs: [CycleID: DailyEngineOutput], workouts: [WhoopWorkoutRecord] = [],
        journalTags: [ExportEnvelope.JournalTag] = [], appleHRVSampleCounts: [CycleID: Int] = [:]
    ) {
        self.cycles = FeatureRowBuilder.sortedByStart(cycles)
        self.recoveries = recoveries
        mainSleeps = MainSleepIndex(sleeps: sleeps)
        self.appleDailies = Dictionary(appleDailies.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, later in later })
        self.settlements = Dictionary(settlements.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, later in later })
        self.outputs = outputs
        self.workouts = workouts
        self.journalTags = journalTags
        self.appleHRVSampleCounts = appleHRVSampleCounts
    }

    /// 从库里读齐。
    public static func load(store: VitalsStore) async throws -> ReportHistory {
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        return ReportHistory(
            cycles: cycles,
            recoveries: try await store.recoveries(forCycles: cycles.map(\.cycleID)),
            sleeps: try await store.sleeps(from: .distantPast, to: .distantFuture),
            appleDailies: try await store.appleDailies(from: .distantPast, to: .distantFuture),
            settlements: try await store.settlements(from: .distantPast, to: .distantFuture),
            outputs: try await latestOutputs(store: store),
            workouts: try await store.whoopWorkouts(from: .distantPast, to: .distantFuture),
            journalTags: try await store.journalTags(from: .distantPast, to: .distantFuture),
            appleHRVSampleCounts: Dictionary(
                try await store.appleNights(from: .distantPast, to: .distantFuture).map { ($0.cycleID, $0.rmssdSampleCount) },
                uniquingKeysWith: { _, later in later }
            )
        )
    }

    /// Each cycle's last decodable `engineRun` output, as `DailyReportAssembler.latestOutputs` over every `engineRun` gives it, read
    /// without loading every copy (D7, 8 November 2026): the newest event of each cycle first (`latestEventPerCycle`, which
    /// reads the older copies' cycles and times only); a cycle whose newest event does not decode has all its events read, so
    /// its last decodable one is found as before.
    static func latestOutputs(store: VitalsStore) async throws -> [CycleID: DailyEngineOutput] {
        let kind = EngineService.engineRunEventKind
        let newest = try await store.latestEventPerCycle(kind: kind)
        var outputs = DailyReportAssembler.latestOutputs(in: newest)
        let undecoded = Set(newest.map(\.cycleID)).subtracting(outputs.keys.map(\.rawValue))
        guard !undecoded.isEmpty else { return outputs }
        let earlier = DailyReportAssembler.latestOutputs(in: try await store.events(kind: kind, cycleIDs: undecoded))
        outputs.merge(earlier) { newer, _ in newer }
        return outputs
    }
}
