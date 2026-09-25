import Foundation
import Ingestion
import Storage
import VitalsCore
@testable import AppCore

/// 插桩的编排器：进出记在探针上，进出各读一次库的总行数（结算期间有没有别人写库）。
actor ProbedSettlement: SettlementPerforming {
    let probe: OverlapProbe
    let store: VitalsStore
    let duration: Duration
    private(set) var calls = 0
    private(set) var rowCountsSeen: [Int] = []

    init(probe: OverlapProbe, store: VitalsStore, duration: Duration) {
        self.probe = probe
        self.store = store
        self.duration = duration
    }

    func settle(trigger: SettlementTrigger) async -> SettlementResult {
        calls += 1
        probe.enter("settle")
        rowCountsSeen.append((try? await store.rowCounts().values.reduce(0, +)) ?? -1)
        try? await Task.sleep(for: duration)
        rowCountsSeen.append((try? await store.rowCounts().values.reduce(0, +)) ?? -1)
        probe.exit("settle")
        return .alreadySettled(CycleID("cycle-0"))
    }
}
