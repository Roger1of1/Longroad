import ActionEngine
import AgeEngine
import Foundation
import HealthKitSource
import Ingestion
import ModelEngine
import os
import SceneEngine
import Storage
import VitalsCore

/// 把脱敏诊断报告要的东西从库、App Group 与各服务收拢成 `DiagnosticsInputs`（阶段 5 C 线）。只读：事件表只数 kind、只解 `degraded`
/// 的 key 与 `settlement` 的（触发, 结果）；不碰引擎输出、结算、原始观测。任何一处读失败只记日志、那一节留空——诊断报告本身不能失败。
public enum DiagnosticsCollector {
    private static let logger = Logger(subsystem: "com.longroad.app", category: "diagnostics")
    /// 诊断报告不数的降级 key：来自生殖健康区间的门控（阶段 7 Task 34，裁定 R-P7-I4「不进诊断」）。
    static let privateDegradationKeys: Set<String> = [Degradation.menstrualGatedByStatusKey]

    /// - `traffic`：WHOOP 闸的状态（`WhoopTrafficGovernor.snapshot()`）；没接为 nil。
    /// - `backfill`：首次回填进度（`BackfillService.progress()`）。
    /// - `pipeline`：代际闸计数（`PipelineGate.statistics()`）。
    /// - `archive`：MetricKit 载荷的存档；nil = 没有。
    /// - `healthSources`：HealthKit 来源诊断（`HealthKitSource.sourceReport`，实地核对 1）；nil = 没取到。
    public static func collect(
        store: VitalsStore, defaults: SharedDefaults, environment: DiagnosticsEnvironment,
        traffic: WhoopTrafficState?, backfill: BackfillProgress?, pipeline: PipelineGateStatistics?,
        archive: DiagnosticsArchive?, healthSources: [HealthSourceReportRow]? = nil, now: Date, calendar: Calendar
    ) async -> DiagnosticsInputs {
        var inputs = DiagnosticsInputs(
            environment: environment,
            generatedOn: WhoopRequestBudget.dayKey(for: now, calendar: calendar),
            versions: [
                "AppCore": AppCore.version, "ModelEngine": ModelEngine.version, "AgeEngine": AgeEngine.version,
                "SceneEngine": SceneEngine.version, "ActionEngine": ActionEngine.version,
            ],
            schemaVersion: String(describing: VitalsSchema.schema.version)
        )
        do {
            inputs.eventCounts = try await store.eventCountsByKind()
        } catch {
            logger.error("诊断：读事件计数失败：\(String(describing: error), privacy: .public)")
        }
        do {
            let decoder = JSONDecoder()
            for event in try await store.events(kind: EventLogEntry.degradedKind) {
                let detail = try? decoder.decode(DegradationDetail.self, from: event.detail)
                let key = detail?.key ?? "undecodable"
                // D10: a failed settlement's reason is its error's type name (no values).
                if key == SettlementDegradation.settlementFailed, let reason = detail?.reason {
                    inputs.settlementFailures[reason, default: 0] += 1
                }
                // 生殖健康门控不进诊断（阶段 7 Task 34，裁定 R-P7-I4）：不数它的 key，也从 `degraded` 的事件计数里扣掉，两处对得上。
                guard !privateDegradationKeys.contains(key) else {
                    if let count = inputs.eventCounts[EventLogEntry.degradedKind] {
                        inputs.eventCounts[EventLogEntry.degradedKind] = count > 1 ? count - 1 : nil
                    }
                    continue
                }
                inputs.degradationKeys[key, default: 0] += 1
            }
            for event in try await store.events(kind: SettlementCoordinator.settlementEventKind) {
                let detail = try? decoder.decode(SettlementEvent.self, from: event.detail)
                let key = SettlementOutcomeKey(trigger: detail?.trigger ?? "undecodable", outcome: detail?.outcome ?? "undecodable")
                inputs.settlementOutcomes[key, default: 0] += 1
            }
        } catch {
            logger.error("诊断：读降级与结算事件失败：\(String(describing: error), privacy: .public)")
        }
        if var budget = UserDefaultsRequestBudgetStore(defaults: defaults.defaults).load() {
            budget.rollOver(to: now, calendar: calendar)
            inputs.requestBudget = budget
        }
        inputs.traffic = traffic
        inputs.gateClosed = traffic?.gateUntil.map { $0 > now } ?? false
        inputs.backfill = backfill
        inputs.backgroundRefresh = BackgroundRefreshStats.load(from: defaults)
        inputs.observerDeliveries = ObserverDeliveryCounts.load(from: defaults)
        do {
            let records: [NotificationRecord] = try await store.events(kind: AppCoreConstants.Notification.sentEventKind)
                .compactMap { try? CanonicalJSON.decode(NotificationRecord.self, from: $0.detail) }
            inputs.notificationMonths = NotificationMonthCounts.count(records, calendar: calendar)
        } catch {
            inputs.notificationMonths = nil
            logger.error("诊断：读已送出的通知失败：\(String(describing: error), privacy: .public)")
        }
        inputs.pipeline = pipeline
        inputs.healthSources = healthSources
        if let archive {
            do {
                let payloads = try archive.payloads()
                inputs.metricKitStored = payloads.count
                inputs.metricKit = payloads.prefix(AppCoreConstants.Diagnostics.reportedPayloads)
                    .map { MetricKitSummarizer.summarize($0, calendar: calendar) }
            } catch {
                logger.error("诊断：读 MetricKit 存档失败：\(String(describing: error), privacy: .public)")
            }
        }
        return inputs
    }
}
