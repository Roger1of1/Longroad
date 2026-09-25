import Foundation
import Ingestion
import ModelEngine
import VitalsCore

/// 插桩的引擎：一次运行记「出」（导入的维护体从采纳记「进」到重放的这一步结束）。
struct ProbedEngine: EngineRunning {
    let probe: OverlapProbe
    let duration: Duration

    func run(upTo cycleID: CycleID, forceReplay: Bool) async throws -> DailyEngineOutput? {
        try? await Task.sleep(for: duration)
        probe.exit("import")
        return nil
    }
}
