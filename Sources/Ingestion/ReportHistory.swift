import Foundation
import ModelEngine
import Storage
import VitalsCore

/// 按库重建报告要的全部历史，一次读齐（`DailyReportAssembler.rebuiltInputs`；`InsightsService` 升版后重算历史报告用，一次升版读一次）。
/// 全部周期、recovery、睡眠（主睡眠索引）、Apple 日聚合、结算行，以及每个周期最后一条 `engineRun` 的输出。
public struct ReportHistory: Sendable {
    /// 按开始时刻升序。
    public let cycles: [CycleRecord]
    public let recoveries: [CycleID: RecoveryRecord]
    public let mainSleeps: MainSleepIndex
    public let appleDailies: [CycleID: AppleDailyRecord]
    /// 键是周期号的原始串（结算行的 `cycleID`）。
    public let settlements: [String: DailySettlementSnapshot]
    public let outputs: [CycleID: DailyEngineOutput]

    /// 每个周期最后一条 `engineRun` 的有效标签。
    public var labels: [CycleID: Set<ContextLabel>] { outputs.mapValues(\.labels) }

    public init(
        cycles: [CycleRecord], recoveries: [CycleID: RecoveryRecord], sleeps: [SleepRecord], appleDailies: [AppleDailyRecord],
        settlements: [DailySettlementSnapshot], outputs: [CycleID: DailyEngineOutput]
    ) {
        self.cycles = FeatureRowBuilder.sortedByStart(cycles)
        self.recoveries = recoveries
        mainSleeps = MainSleepIndex(sleeps: sleeps)
        self.appleDailies = Dictionary(appleDailies.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, later in later })
        self.settlements = Dictionary(settlements.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, later in later })
        self.outputs = outputs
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
            outputs: DailyReportAssembler.latestOutputs(in: try await store.events(kind: EngineService.engineRunEventKind))
        )
    }
}
