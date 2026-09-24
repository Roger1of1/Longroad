import Foundation

/// 注入的急性簇：感染或疫苗反应（规格 7.1 的两类「真」事件）。
///
/// 第 j 夜（簇首夜 j = 0）的偏移 = 峰值 × `shape(j)`，四通道同向：RHR↑、呼吸率↑、皮温↑、ln rMSSD↓。
/// - 感染：1–2 夜爬升、平台、最后两夜回落；长 4–9 夜（规格 7.1：感染簇平均 6.2 天）。
/// - 疫苗：首夜最高、次夜 0.75、第 3 夜 0.3、第 4 夜起归零（规格 7.1 R3：疫苗反应 4 夜内回基线）。
public struct AcuteCluster: Sendable, Equatable {

    public enum Kind: String, Sendable, CaseIterable {
        case infection
        case vaccine
    }

    public let kind: Kind
    /// 簇首夜（`NightPlan` 下标）。
    public let startNight: Int
    /// 有偏移的夜数。
    public let nights: Int
    public let peakRHR: Double
    public let peakRespiratoryRate: Double
    public let peakSkinTemp: Double
    /// ln rMSSD 的峰值下降（正数）。
    public let peakLnRMSSDDrop: Double

    public init(
        kind: Kind, startNight: Int, nights: Int,
        peakRHR: Double, peakRespiratoryRate: Double, peakSkinTemp: Double, peakLnRMSSDDrop: Double
    ) {
        self.kind = kind
        self.startNight = startNight
        self.nights = nights
        self.peakRHR = peakRHR
        self.peakRespiratoryRate = peakRespiratoryRate
        self.peakSkinTemp = peakSkinTemp
        self.peakLnRMSSDDrop = peakLnRMSSDDrop
    }

    /// 最后一个有偏移的夜。
    public var lastNight: Int { startNight + nights - 1 }

    /// 第 `night` 夜的强度 0…1；簇外为 0。
    public func shape(atNight night: Int) -> Double {
        let j = night - startNight
        guard j >= 0, j < nights else { return 0 }
        switch kind {
        case .vaccine:
            let profile = [1.0, 0.75, 0.3]
            return j < profile.count ? profile[j] : 0
        case .infection:
            if j == 0 { return 0.6 }
            if j == nights - 1 { return 0.3 }
            if j == nights - 2 { return 0.6 }
            return 1
        }
    }
}
