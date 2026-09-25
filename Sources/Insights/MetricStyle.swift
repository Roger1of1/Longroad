import Foundation

/// 一个指标的统一样式（第 4.3 节表的一行；`MetricStyleCatalog.style(for:)`）。UI 只排版：数字用 `Text(n, format: .number.precision(...))`
/// 按 `displayFractionDigits`，单位制换算用 `Measurement`。
public struct MetricStyle: Sendable, Equatable, Codable {
    public let metric: MetricID
    public let source: SourceDevice
    public let unit: MetricUnit
    public let scale: AxisScale
    public let cadence: Cadence
    public let band: BandKind
    public let displayFractionDigits: Int
    /// nil = 不评价方向。
    public let higherIsBetter: Bool?
    /// VO2：只说方向（Lambe 2025 一致性界宽）。
    public let directionOnly: Bool

    public init(
        metric: MetricID, source: SourceDevice, unit: MetricUnit, scale: AxisScale, cadence: Cadence, band: BandKind,
        displayFractionDigits: Int, higherIsBetter: Bool?, directionOnly: Bool
    ) {
        self.metric = metric
        self.source = source
        self.unit = unit
        self.scale = scale
        self.cadence = cadence
        self.band = band
        self.displayFractionDigits = displayFractionDigits
        self.higherIsBetter = higherIsBetter
        self.directionOnly = directionOnly
    }
}
