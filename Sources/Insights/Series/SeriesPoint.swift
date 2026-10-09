import Foundation

/// 序列上的一个点（存储单位；HRV 另有 `lnValue`）。离群只标不删；每个点带来源设备与设备代次（R-P7-39）。
public struct SeriesPoint: Sendable, Equatable, Codable {
    public let day: LocalDay
    public let value: Double?
    public let rolling7: Double?
    /// HRV（对数刻度）：ln(value)。其余指标 nil。
    public let lnValue: Double?
    public let band: ClosedRange<Double>?
    public let uncertainty: ClosedRange<Double>?
    public let outlier: OutlierReason?
    public let excludedFromBaseline: Bool
    public let source: SourceDevice?
    /// 换设备次数（WHOOP 更换登记、Apple 来源 bundle 变化）。
    public let deviceEpoch: Int
    public let annotationIDs: [String]
    /// HRV 的点读的是只有 SDNN 的表的 SDNN 时为 `.sdnn`（车道 I T38 第二部分，详情层据此标成 SDNN）；ln rMSSD 与其余指标 nil（编码缺键）。
    public let hrvMeasure: HRVMeasure?

    public init(
        day: LocalDay, value: Double?, rolling7: Double?, lnValue: Double?, band: ClosedRange<Double>?,
        uncertainty: ClosedRange<Double>?, outlier: OutlierReason?, excludedFromBaseline: Bool, source: SourceDevice?,
        deviceEpoch: Int, annotationIDs: [String], hrvMeasure: HRVMeasure? = nil
    ) {
        self.day = day
        self.value = value
        self.rolling7 = rolling7
        self.lnValue = lnValue
        self.band = band
        self.uncertainty = uncertainty
        self.outlier = outlier
        self.excludedFromBaseline = excludedFromBaseline
        self.source = source
        self.deviceEpoch = deviceEpoch
        self.annotationIDs = annotationIDs
        self.hrvMeasure = hrvMeasure
    }

    /// 对数刻度指标（HRV）的点：`lnValue` 由 `value` 算（ln ms）；值缺失时两者都 nil。
    public static func logarithmic(
        day: LocalDay, value: Double?, rolling7: Double?, band: ClosedRange<Double>?, uncertainty: ClosedRange<Double>?,
        outlier: OutlierReason?, excludedFromBaseline: Bool, source: SourceDevice?, deviceEpoch: Int, annotationIDs: [String],
        hrvMeasure: HRVMeasure? = nil
    ) -> SeriesPoint {
        SeriesPoint(
            day: day, value: value, rolling7: rolling7, lnValue: value.flatMap { $0 > 0 ? log($0) : nil }, band: band,
            uncertainty: uncertainty, outlier: outlier, excludedFromBaseline: excludedFromBaseline, source: source,
            deviceEpoch: deviceEpoch, annotationIDs: annotationIDs, hrvMeasure: value == nil ? nil : hrvMeasure
        )
    }

    /// `lnValue` 与 `value` 一致：都没有，或 lnValue = ln(value)（容差 1e-12）。
    public var lnValueMatchesValue: Bool {
        switch (value, lnValue) {
        case (nil, nil): true
        case (let value?, let ln?): value > 0 && abs(log(value) - ln) <= 1e-12
        default: false
        }
    }
}
