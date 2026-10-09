import Foundation
import Ingestion

/// MetricKit 载荷 → 脱敏摘要（`MetricKitPayloadSummary`）。纯函数，按字段名取白名单里的整数与版本号，其余一律不看。
///
/// 字段名来自 `MXDiagnosticPayload` / `MXMetricPayload` 的 `jsonRepresentation()`：诊断载荷的 `crashDiagnostics`、`hangDiagnostics`、
/// `cpuExceptionDiagnostics`、`diskWriteExceptionDiagnostics`、`appLaunchDiagnostics` 各是数组，元素的 `diagnosticMetaData` 带
/// `appVersion`、`appBuildVersion`、`exceptionType`、`signal`；指标载荷顶层有 `appVersion`、`metaData.appBuildVersion`、
/// `applicationExitMetrics.foregroundExitData` / `backgroundExitData`（`cumulative…Count` 整数）与
/// `applicationResponsivenessMetrics.histogrammedAppHangTime.histogramValue.<序号>.bucketCount`。字段缺失或形状不对按 0 / nil。
/// 耗电的量不从 Apple 的带单位字符串里取，读 `MetricKitAdapter` 合进去的 `MetricKitEnergy.jsonKey` 一块。
public enum MetricKitSummarizer {

    public static func summarize(_ payload: StoredMetricKitPayload, calendar: Calendar) -> MetricKitPayloadSummary {
        let root = (try? JSONSerialization.jsonObject(with: payload.json)) as? [String: Any] ?? [:]
        let day = WhoopRequestBudget.dayKey(for: payload.receivedAt, calendar: calendar)
        switch payload.kind {
        case .diagnostic:
            return diagnostic(root, day: day)
        case .metric:
            return metric(root, day: day)
        }
    }

    // MARK: - 私有

    private static func diagnostic(_ root: [String: Any], day: String) -> MetricKitPayloadSummary {
        let crashes = array(root["crashDiagnostics"])
        let all = ["crashDiagnostics", "hangDiagnostics", "cpuExceptionDiagnostics", "diskWriteExceptionDiagnostics", "appLaunchDiagnostics"]
            .flatMap { array(root[$0]) }
        let meta = all.lazy.compactMap { ($0 as? [String: Any])?["diagnosticMetaData"] as? [String: Any] }.first
        var summary = MetricKitPayloadSummary(
            kind: .diagnostic, receivedOn: day,
            appVersion: version(meta?["appVersion"]), appBuild: version(meta?["appBuildVersion"])
        )
        summary.crashes = crashes.count
        summary.hangs = array(root["hangDiagnostics"]).count
        summary.cpuExceptions = array(root["cpuExceptionDiagnostics"]).count
        summary.diskWriteExceptions = array(root["diskWriteExceptionDiagnostics"]).count
        summary.launchDiagnostics = array(root["appLaunchDiagnostics"]).count
        let crashMeta = crashes.compactMap { ($0 as? [String: Any])?["diagnosticMetaData"] as? [String: Any] }
        summary.crashExceptionTypes = Array(Set(crashMeta.compactMap { integer($0["exceptionType"]) })).sorted()
        summary.crashSignals = Array(Set(crashMeta.compactMap { integer($0["signal"]) })).sorted()
        return summary
    }

    private static func metric(_ root: [String: Any], day: String) -> MetricKitPayloadSummary {
        let meta = root["metaData"] as? [String: Any]
        var summary = MetricKitPayloadSummary(
            kind: .metric, receivedOn: day, appVersion: version(root["appVersion"]), appBuild: version(meta?["appBuildVersion"])
        )
        let exits = root["applicationExitMetrics"] as? [String: Any]
        summary.foregroundExits = counts(exits?["foregroundExitData"])
        summary.backgroundExits = counts(exits?["backgroundExitData"])
        let responsiveness = root["applicationResponsivenessMetrics"] as? [String: Any]
        let histogram = (responsiveness?["histogrammedAppHangTime"] as? [String: Any])?["histogramValue"] as? [String: Any] ?? [:]
        summary.hangHistogramCount = histogram.values.compactMap { integer(($0 as? [String: Any])?["bucketCount"]) }.reduce(0, +)
        summary.energy = MetricKitEnergy(json: root[MetricKitEnergy.jsonKey])
        return summary
    }

    private static func array(_ value: Any?) -> [Any] {
        value as? [Any] ?? []
    }

    /// 字典里值为整数、键像 MetricKit 字段名（字母数字）的项。
    private static func counts(_ value: Any?) -> [String: Int] {
        guard let dictionary = value as? [String: Any] else { return [:] }
        var result: [String: Int] = [:]
        for (key, raw) in dictionary where key.count <= 64 && key.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) {
            if let count = integer(raw) { result[key] = count }
        }
        return result
    }

    /// JSON 里的整数（`NSNumber`，不接受字符串与小数）。
    private static func integer(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        let double = number.doubleValue
        guard double.isFinite, double == double.rounded(.towardZero), abs(double) < 1e12 else { return nil }
        return number.intValue
    }

    /// 版本号样的字符串（数字、字母与点，≤ 32 个字符）；别的不要。
    private static func version(_ value: Any?) -> String? {
        guard let text = value as? String, !text.isEmpty, text.count <= 32,
              text.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == ".") }) else { return nil }
        return text
    }
}
