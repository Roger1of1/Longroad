import MetricKit
import os

/// 重活计时（MetricKit signpost，阶段 6 收口，owner 2026-10-08「崩溃和耗电」）：回前台结算、后台刷新、HealthKit 观察者唤醒、首次回填各打
/// 一段。经 `MXMetricManager.makeLogHandle` 打的区间会进每天的指标载荷（`signpostMetrics`：次数、CPU 时间、内存、写盘），`MetricKitAdapter`
/// 取出合进诊断报告——在真实使用里看出哪段最费电，不用插线跑 Instruments。
///
/// 用法：`let signpost = WorkSignpost.begin("backgroundRefresh")`，活干完 `signpost.end()`。同名的区间可以重叠（各自一个 `OSSignpostID`）。
/// 名字只用代码里的标识（报告按标识白名单取）。
struct WorkSignpost {
    /// MetricKit 交来的载荷里按这个类别认出本 app 的区间。
    static let category = "LongroadWork"

    private let log: OSLog
    private let name: StaticString
    private let id: OSSignpostID

    static func begin(_ name: StaticString) -> WorkSignpost {
        let log = MXMetricManager.makeLogHandle(category: category)
        let id = OSSignpostID(log: log)
        mxSignpost(.begin, log: log, name: name, signpostID: id)
        return WorkSignpost(log: log, name: name, id: id)
    }

    func end() {
        mxSignpost(.end, log: log, name: name, signpostID: id)
    }
}
