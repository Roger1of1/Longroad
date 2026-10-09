import Foundation

/// 一个 MetricKit 载荷在脱敏报告里的样子（`MetricKitSummarizer`）：只有计数、异常码与载荷自带的版本号——不含调用栈、终止原因文本、
/// 内存区域信息（可能带路径与地址），时刻只到「日」。
public struct MetricKitPayloadSummary: Sendable, Equatable {
    public let kind: MetricKitPayloadKind
    /// 收到的当地日（`yyyy-MM-dd`）。
    public let receivedOn: String
    /// 载荷自带的 app 版本与 build（`metaData` 或诊断的 `diagnosticMetaData`）；没有为 nil。
    public let appVersion: String?
    public let appBuild: String?

    // MARK: 诊断载荷

    public var crashes = 0
    public var hangs = 0
    public var cpuExceptions = 0
    public var diskWriteExceptions = 0
    public var launchDiagnostics = 0
    /// 崩溃的 `exceptionType` 与 `signal`（整数，去重升序）。
    public var crashExceptionTypes: [Int] = []
    public var crashSignals: [Int] = []

    // MARK: 指标载荷

    /// `applicationExitMetrics` 前台 / 后台各退出原因的累计次数（键 = MetricKit 的字段名，如 `cumulativeMemoryResourceLimitExitCount`）。
    public var foregroundExits: [String: Int] = [:]
    public var backgroundExits: [String: Int] = [:]
    /// `applicationResponsivenessMetrics.histogrammedAppHangTime` 各桶次数之和。
    public var hangHistogramCount = 0
    /// 耗电相关的量（`MetricKitEnergy`；指标载荷才有，旧载荷与诊断载荷为 nil）。
    public var energy: MetricKitEnergy?

    public init(kind: MetricKitPayloadKind, receivedOn: String, appVersion: String?, appBuild: String?) {
        self.kind = kind
        self.receivedOn = receivedOn
        self.appVersion = appVersion
        self.appBuild = appBuild
    }
}
