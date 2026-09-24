import AppCore
import Foundation
import MetricKit
import os
import Storage

/// MetricKit 的订阅器（阶段 5 C 线，诊断包）：系统每天至多一次交来指标载荷、有崩溃 / 卡顿 / CPU / 磁盘异常时交来诊断载荷，这里只把
/// `jsonRepresentation()` 原样交给 AppCore 的 `DiagnosticsArchive`（App Group 下 `Diagnostics/`，排除 iCloud 备份、保留 30 个 / 60 天）。
/// 载荷不含健康数据；脱敏报告只取其中的计数与异常码（`MetricKitSummarizer`），不上传任何东西。
///
/// `DualVitalsApp.init` 里 `start()`：MetricKit 要求尽早订阅，积压的载荷在订阅之后才交付。无可变状态，回调在系统的任意队列上。
final class MetricKitAdapter: NSObject, MXMetricManagerSubscriber, Sendable {
    static let shared = MetricKitAdapter()

    /// App Group 容器拿不到（entitlement 缺失）时为 nil：不订阅，诊断包里 MetricKit 一节为空。
    let archive: DiagnosticsArchive?
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "metrickit")

    override private init() {
        let container = try? VitalsStoreLocation.appGroupContainerURL(identifier: VitalsSchema.appGroupIdentifier)
        archive = container.flatMap { try? DiagnosticsArchive.prepare(inContainer: $0) }
        super.init()
    }

    /// 订阅（进程内一次；重复调用 MetricKit 自己去重）。
    func start() {
        guard archive != nil else {
            logger.error("App Group 容器不可用，MetricKit 载荷不存")
            return
        }
        MXMetricManager.shared.add(self)
    }

    func didReceive(_ payloads: [MXMetricPayload]) {
        for payload in payloads { store(payload.jsonRepresentation(), kind: .metric) }
    }

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for payload in payloads { store(payload.jsonRepresentation(), kind: .diagnostic) }
    }

    private func store(_ json: Data, kind: MetricKitPayloadKind) {
        do {
            try archive?.store(json, kind: kind, receivedAt: Date())
        } catch {
            logger.error("MetricKit 载荷存档失败：\(String(describing: error), privacy: .public)")
        }
    }
}
