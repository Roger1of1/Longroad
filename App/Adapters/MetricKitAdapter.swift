import AppCore
import Foundation
import MetricKit
import os
import Storage

/// MetricKit 的订阅器（阶段 5 C 线，诊断包）：系统每天至多一次交来指标载荷、有崩溃 / 卡顿 / CPU / 磁盘异常时交来诊断载荷，这里把
/// `jsonRepresentation()` 交给 AppCore 的 `DiagnosticsArchive`（App Group 下 `Diagnostics/`，排除 iCloud 备份、保留 30 个 / 60 天）；
/// 指标载荷另合进耗电的量（`annotated`，阶段 6 收口）。载荷不含健康数据；脱敏报告只取其中的计数、异常码与耗电量（`MetricKitSummarizer`），
/// 不上传任何东西。
///
/// `LongroadApp.init` 里 `start()`：MetricKit 要求尽早订阅，积压的载荷在订阅之后才交付。无可变状态，回调在系统的任意队列上。
final class MetricKitAdapter: NSObject, MXMetricManagerSubscriber, Sendable {
    static let shared = MetricKitAdapter()

    /// App Group 容器拿不到（entitlement 缺失）时为 nil：不订阅，诊断包里 MetricKit 一节为空。
    let archive: DiagnosticsArchive?
    private let logger = Logger(subsystem: "com.longroad.app", category: "metrickit")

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
        for payload in payloads { store(Self.annotated(payload), kind: .metric) }
    }

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for payload in payloads { store(payload.jsonRepresentation(), kind: .diagnostic) }
    }

    /// 指标载荷的 JSON 合进耗电的量（`MetricKitEnergy.jsonKey` 一块，阶段 6 收口）：从类型化的属性取值、换成秒与 MB——Apple 的
    /// `jsonRepresentation()` 里它们是带单位的字符串，`MetricKitSummarizer` 不解析那些。JSON 解不开就原样存。
    static func annotated(_ payload: MXMetricPayload) -> Data {
        let json = payload.jsonRepresentation()
        guard var root = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else { return json }
        root[MetricKitEnergy.jsonKey] = energyFacts(payload)
        return (try? JSONSerialization.data(withJSONObject: root)) ?? json
    }

    /// 耗电的量：CPU 与 GPU 时间、前后台时长（秒），峰值内存与写盘（MB），本 app 的重活计时（`WorkSignpost` 那一类）的次数与 CPU 秒。
    private static func energyFacts(_ payload: MXMetricPayload) -> [String: Any] {
        var facts: [String: Any] = [:]
        if let cpu = payload.cpuMetrics {
            facts["cpuSeconds"] = cpu.cumulativeCPUTime.converted(to: .seconds).value
        }
        if let gpu = payload.gpuMetrics {
            facts["gpuSeconds"] = gpu.cumulativeGPUTime.converted(to: .seconds).value
        }
        if let time = payload.applicationTimeMetrics {
            facts["foregroundSeconds"] = time.cumulativeForegroundTime.converted(to: .seconds).value
            facts["backgroundSeconds"] = time.cumulativeBackgroundTime.converted(to: .seconds).value
        }
        if let memory = payload.memoryMetrics {
            facts["peakMemoryMegabytes"] = memory.peakMemoryUsage.converted(to: .megabytes).value
        }
        if let disk = payload.diskIOMetrics {
            facts["logicalWritesMegabytes"] = disk.cumulativeLogicalWrites.converted(to: .megabytes).value
        }
        let signposts = (payload.signpostMetrics ?? []).filter { $0.signpostCategory == WorkSignpost.category }
        facts["signposts"] = signposts.map { metric -> [String: Any] in
            var entry: [String: Any] = ["name": metric.signpostName, "count": metric.totalCount]
            if let cpu = metric.signpostIntervalData?.cumulativeCPUTime {
                entry["cpuSeconds"] = cpu.converted(to: .seconds).value
            }
            return entry
        }
        return facts
    }

    private func store(_ json: Data, kind: MetricKitPayloadKind) {
        do {
            try archive?.store(json, kind: kind, receivedAt: Date())
        } catch {
            logger.error("MetricKit 载荷存档失败：\(String(describing: error), privacy: .public)")
        }
    }
}
