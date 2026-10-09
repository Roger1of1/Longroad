import Experiment
import Foundation
import os
import Storage

/// 方法页的实验三态读取器（规格 9.3，阶段 6 裁定 R-P6-13）：库里最新一条 `experimentAnalysis` 事件（`ExperimentCodec` 解码）+ App Group 里的
/// 生命周期状态（`ExperimentLifecycleState.load`，没存过按初值）→ `ExperimentDisplayBuilder`。
///
/// - 关闭时不读库（只列生命周期里已有的结论）。
/// - 「最新」= 记录时刻最晚的一条（`VitalsStore.events(kind:)` 升序的最后一条），与周报的读口同一个事件种类。
/// - 最新一条解不开、或读库抛错 → `unavailable`（记日志，不崩），不退回更早的一条：更早的分析已经过时，拿它冒充本周会误导。
public struct ExperimentStatusReader: Sendable {
    private static let logger = Logger(subsystem: "com.longroad.app", category: "experiment")

    private let store: VitalsStore
    private let defaults: SharedDefaults

    public init(store: VitalsStore, defaults: SharedDefaults) {
        self.store = store
        self.defaults = defaults
    }

    public func read(enabled: Bool) async -> ExperimentDisplay {
        let lifecycle = ExperimentLifecycleState.load(from: defaults)
        guard enabled else {
            return ExperimentDisplayBuilder.build(analysis: nil, lifecycle: lifecycle, enabled: false)
        }
        let latest: EventLogSnapshot?
        do {
            latest = try await store.events(kind: AppCoreConstants.ExperimentData.analysisEventKind).last
        } catch {
            Self.logger.error("读周分析事件失败，方法页显示读不出来：\(String(describing: error), privacy: .public)")
            return ExperimentDisplayBuilder.unavailable(lifecycle: lifecycle)
        }
        guard let latest else {
            return ExperimentDisplayBuilder.build(analysis: nil, lifecycle: lifecycle, enabled: true)
        }
        do {
            let analysis = try ExperimentCodec.decode(ExperimentAnalysis.self, from: latest.detail)
            return ExperimentDisplayBuilder.build(analysis: analysis, lifecycle: lifecycle, enabled: true)
        } catch {
            Self.logger.error("最新一条周分析解不开，方法页显示读不出来：\(String(describing: error), privacy: .public)")
            return ExperimentDisplayBuilder.unavailable(lifecycle: lifecycle)
        }
    }
}
