import Foundation
import ModelEngine

/// HRV 读的是哪种量（阶段 7 车道 I T38 第二部分，ModelEngine 2.16.0）：只有 SDNN 的 Apple Watch 的夜，坡度（SWC 带）与图表读 ln SDNN
///（`FeatureRow.lnSDNN`），详情层据此把 HRV 标成 SDNN（车道 I 计划 T38「详情层把 HRV 标成 SDNN」）。只有 `.sdnn` 一个值：
/// nil = ln rMSSD（WHOOP 与写 RMSSD 的表）或不是 HRV——编码缺键，旧的序列逐字节不变。
public enum HRVMeasure: String, Sendable, Codable, Equatable {
    case sdnn

    /// 这一行坡度读的 HRV 是 SDNN 时为 `.sdnn`，否则 nil。
    public static func of(_ row: FeatureRow) -> HRVMeasure? {
        row.swcHRVIsSDNN ? .sdnn : nil
    }
}
