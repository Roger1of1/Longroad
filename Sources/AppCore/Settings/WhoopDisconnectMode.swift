import Foundation

/// 断开 WHOOP 的两种方式（阶段 5 B 线，裁定 R-P5-B9、B10）。两种都撤销授权并删凭据。
public enum WhoopDisconnectMode: String, Sendable, CaseIterable {
    /// 已同步到本机的 WHOOP 历史保留（设置页原来的「断开」）。
    case keepHistory
    /// 同时删除 WHOOP 来源的记录与由它算出的一切（范围见 `VitalsStore.purgeWhoopData`）。
    case deleteWhoopData

    public var request: ErasureRequest {
        switch self {
        case .keepHistory: .disconnectWhoopKeepingHistory
        case .deleteWhoopData: .disconnectWhoopDeletingData
        }
    }
}
