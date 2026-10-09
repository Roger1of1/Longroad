import Foundation

/// 只戴 Apple Watch 的合成用户的手表档（阶段 7 车道 I Task 29）。决定哪些夜间量存在（2026-09-26 外部调研，`docs/research/2026-09-26-apple-watch-only.md`）。
public enum AppleDeviceClass: String, Sendable, CaseIterable, Comparable {
    /// Series 12 / Ultra 4：写 `heartRateVariabilityRMSSD`（Recovery HRV）、心率每 5 秒、有腕温与 SpO2。
    case series12
    /// Series 8–11 / Ultra 1–3：只有 SDNN（每夜几条），有腕温与 SpO2。
    case series8to11
    /// SE：只有 SDNN，没有腕温与 SpO2。
    case se

    public static func < (lhs: AppleDeviceClass, rhs: AppleDeviceClass) -> Bool {
        (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
    }

    public var hasRMSSD: Bool { self == .series12 }
    public var hasWristTemperature: Bool { self != .se }
    public var hasSpO2: Bool { self != .se }

    /// `HKSourceRevision.productType` 的代表值（换表检测只看变没变，具体值不重要）。
    public var productType: String {
        switch self {
        case .series12: "Watch8,5"
        case .series8to11: "Watch7,1"
        case .se: "Watch7,13"
        }
    }

    public var title: String {
        switch self {
        case .series12: "Series 12 / Ultra 4（RMSSD）"
        case .series8to11: "Series 8–11 / Ultra 1–3（只有 SDNN）"
        case .se: "SE（只有 SDNN，无腕温、SpO2）"
        }
    }
}
